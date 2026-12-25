import CoreBluetooth
import Foundation

/// Direct Apple Watch -> ESP32 CoreBluetooth fallback for OP-COURT POCKET.
///
/// Used when the player docks a *spare* phone on the robot (not paired to their Watch).
/// Implements the canonical `ballboy/protocol/ballboy_spec.json` binary wire format:
/// - Service UUID:     4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01
/// - LAUNCH_CMD UUID:  4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01 (4 bytes, XOR 0xA5 checksum)
/// - LAUNCH_TELEM UUID:4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01 (6 bytes notify)
final class WatchBleFallback: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
  static let serviceUUID = CBUUID(string: "4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let launchCmdUUID = CBUUID(string: "4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let launchTelemUUID = CBUUID(string: "4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01")

  private static let watchdogMs: Int = 250
  private static let minArmMs: Int = 700
  private static let checksumXor: UInt8 = 0xA5
  private static let rpmWireScale: Int = 50

  // 10 Hz keepalive (< 250 ms firmware watchdog) so armed shots survive 700 ms min_arm_ms + spinup + exit confirm
  private static let keepaliveIntervalSec: TimeInterval = 0.10
  private static let armedKeepaliveDurationSec: TimeInterval = 2.8
  private static let intakeKeepaliveDurationSec: TimeInterval = 12.0

  // Launch mode flags from ballboy_spec.json
  private static let flagArm: UInt8 = 1
  private static let flagTiltUp: UInt8 = 2
  private static let flagRollMode: UInt8 = 4
  private static let flagFanOn: UInt8 = 8
  private static let flagIntakePull: UInt8 = 16

  // Launch status flags from ballboy_spec.json
  private static let statusArmed: UInt8 = 1
  private static let statusTiltedUp: UInt8 = 2
  private static let statusExitOk: UInt8 = 4
  private static let statusJam: UInt8 = 8
  private static let statusLimp11v1: UInt8 = 16
  private static let statusDriveMutex: UInt8 = 32

  private enum KeepaliveKind: Equatable {
    case armed(feedSeq: UInt8)
    case intakePull
  }

  @Published private(set) var connected: Bool = false
  @Published private(set) var scanning: Bool = false
  @Published private(set) var ballCount: Int = 0
  @Published private(set) var jamLatched: Bool = false
  @Published private(set) var limp11v1: Bool = false

  var onTelemetry: ((Int, Bool, Bool) -> Void)?

  private var central: CBCentralManager?
  private var peripheral: CBPeripheral?
  private var launchCmdChar: CBCharacteristic?
  private var feedSeq: UInt8 = 0
  private var wantConnected: Bool = false

  private var keepaliveTimer: Timer?
  private var activeKeepaliveData: Data?
  private var activeKeepaliveKind: KeepaliveKind?
  private var keepaliveDeadline: Date?

  deinit {
    stopKeepalive()
  }

  func start() {
    wantConnected = true
    if central == nil {
      central = CBCentralManager(delegate: self, queue: .main)
    } else if central?.state == .poweredOn {
      beginScan()
    }
  }

  func stop() {
    stopKeepalive()
    wantConnected = false
    scanning = false
    central?.stopScan()
    if let p = peripheral {
      central?.cancelPeripheralConnection(p)
    }
    peripheral = nil
    launchCmdChar = nil
    connected = false
  }

  private func beginScan() {
    guard wantConnected, let c = central, c.state == .poweredOn else { return }
    scanning = true
    c.scanForPeripherals(withServices: [Self.serviceUUID], options: [
      CBCentralManagerScanOptionAllowDuplicatesKey: false,
    ])
  }

  private func startKeepalive(data: Data, kind: KeepaliveKind, durationSec: TimeInterval) {
    stopKeepalive()
    activeKeepaliveData = data
    activeKeepaliveKind = kind
    keepaliveDeadline = Date().addingTimeInterval(durationSec)
    let timer = Timer(timeInterval: Self.keepaliveIntervalSec, repeats: true) { [weak self] _ in
      self?.onKeepaliveTick()
    }
    RunLoop.main.add(timer, forMode: .common)
    keepaliveTimer = timer
  }

  private func stopKeepalive() {
    keepaliveTimer?.invalidate()
    keepaliveTimer = nil
    activeKeepaliveData = nil
    activeKeepaliveKind = nil
    keepaliveDeadline = nil
  }

  private func onKeepaliveTick() {
    guard connected,
          let p = peripheral,
          let char = launchCmdChar,
          let data = activeKeepaliveData,
          let deadline = keepaliveDeadline
    else {
      stopKeepalive()
      return
    }
    if Date() >= deadline {
      stopKeepalive()
      let disarm = Self.encodeLaunchCmd(targetRpm: 0, feedSeq: feedSeq, modeFlags: 0)
      if p.canSendWriteWithoutResponse {
        p.writeValue(disarm, for: char, type: .withoutResponse)
      }
      return
    }
    if p.canSendWriteWithoutResponse {
      p.writeValue(data, for: char, type: .withoutResponse)
    }
  }

  /// Encodes a 4-byte `LAUNCH_CMD` packet matching `ballboy_spec.json` (`[rpm_wire, feed_seq, mode_flags, checksum]`).
  static func encodeLaunchCmd(targetRpm: Int, feedSeq: UInt8, modeFlags: UInt8) -> Data {
    let clamped = max(0, min(7800, targetRpm))
    let scaled = min(255, (clamped + (rpmWireScale / 2)) / rpmWireScale)
    let b0 = UInt8(scaled & 0xFF)
    let chk = b0 ^ feedSeq ^ modeFlags ^ checksumXor
    return Data([b0, feedSeq, modeFlags, chk])
  }

  func sendBall(closeRoll: Bool = false) -> Bool {
    guard connected, let char = launchCmdChar, let p = peripheral else { return false }
    if jamLatched { return false }
    if ballCount == 0 {
      return sendIntakeDart()
    }
    if limp11v1 { return false }
    feedSeq = feedSeq &+ 1
    let rpm = closeRoll ? 1800 : 6500
    let flags: UInt8 = Self.flagArm | (closeRoll ? Self.flagRollMode : Self.flagTiltUp) | Self.flagFanOn
    let data = Self.encodeLaunchCmd(targetRpm: rpm, feedSeq: feedSeq, modeFlags: flags)
    p.writeValue(data, for: char, type: .withoutResponse)
    startKeepalive(
      data: data,
      kind: .armed(feedSeq: feedSeq),
      durationSec: Self.armedKeepaliveDurationSec
    )
    return true
  }

  func sendIntakeDart() -> Bool {
    guard connected, let char = launchCmdChar, let p = peripheral else { return false }
    if jamLatched || limp11v1 || ballCount >= 3 { return false }
    let flags: UInt8 = Self.flagIntakePull | Self.flagFanOn
    let data = Self.encodeLaunchCmd(targetRpm: 1150, feedSeq: feedSeq, modeFlags: flags)
    p.writeValue(data, for: char, type: .withoutResponse)
    startKeepalive(
      data: data,
      kind: .intakePull,
      durationSec: Self.intakeKeepaliveDurationSec
    )
    return true
  }

  func sendFreezeStop() -> Bool {
    stopKeepalive()
    guard connected, let char = launchCmdChar, let p = peripheral else { return false }
    let data = Self.encodeLaunchCmd(targetRpm: 0, feedSeq: feedSeq, modeFlags: 0)
    p.writeValue(data, for: char, type: .withoutResponse)
    return true
  }

  // MARK: - CBCentralManagerDelegate

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    if central.state == .poweredOn && wantConnected {
      beginScan()
    } else {
      stopKeepalive()
      connected = false
      scanning = false
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    self.peripheral = peripheral
    peripheral.delegate = self
    scanning = false
    central.stopScan()
    central.connect(peripheral, options: nil)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.discoverServices([Self.serviceUUID])
  }

  func centralManager(
    _ central: CBCentralManager,
    didDisconnectPeripheral peripheral: CBPeripheral,
    error: Error?
  ) {
    stopKeepalive()
    connected = false
    launchCmdChar = nil
    if wantConnected {
      beginScan()
    }
  }

  // MARK: - CBPeripheralDelegate

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let services = peripheral.services else { return }
    for svc in services where svc.uuid == Self.serviceUUID {
      peripheral.discoverCharacteristics([Self.launchCmdUUID, Self.launchTelemUUID], for: svc)
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard let chars = service.characteristics else { return }
    for c in chars {
      if c.uuid == Self.launchCmdUUID {
        launchCmdChar = c
        connected = true
      } else if c.uuid == Self.launchTelemUUID {
        peripheral.setNotifyValue(true, for: c)
      }
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard characteristic.uuid == Self.launchTelemUUID,
          let data = characteristic.value,
          data.count >= 6
    else { return }
    // Layout: [rpm_lo, rpm_hi, ball_count, last_feed_seq_ack, status_flags, seq]
    let count = min(3, max(0, Int(data[2])))
    let lastFeedSeqAck = data[3]
    let flags = data[4]
    let exitOk = (flags & Self.statusExitOk) != 0
    let jam = (flags & Self.statusJam) != 0
    let limp = (flags & Self.statusLimp11v1) != 0
    ballCount = count
    jamLatched = jam
    limp11v1 = limp

    if jam || limp {
      stopKeepalive()
    } else if let kind = activeKeepaliveKind {
      switch kind {
      case .armed(let seq):
        if exitOk && lastFeedSeqAck == seq {
          stopKeepalive()
        }
      case .intakePull:
        if count >= 3 {
          stopKeepalive()
        }
      }
    }

    onTelemetry?(count, jam, limp)
  }
}
