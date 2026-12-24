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

  private static let checksumXor: UInt8 = 0xA5
  private static let rpmWireScale: Int = 50

  // Launch mode flags from ballboy_spec.json
  private static let flagArm: UInt8 = 1
  private static let flagTiltUp: UInt8 = 2
  private static let flagRollMode: UInt8 = 4
  private static let flagFanOn: UInt8 = 8
  private static let flagIntakePull: UInt8 = 16

  // Launch status flags from ballboy_spec.json
  private static let statusJam: UInt8 = 8
  private static let statusLimp11v1: UInt8 = 16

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

  func start() {
    wantConnected = true
    if central == nil {
      central = CBCentralManager(delegate: self, queue: .main)
    } else if central?.state == .poweredOn {
      beginScan()
    }
  }

  func stop() {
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

  /// Encodes a 4-byte `LAUNCH_CMD` packet matching `ballboy_spec.json` (`[rpm_div50_u8, feed_seq, mode_flags, xor_chk]`).
  static func encodeLaunchCmd(targetRpm: Int, feedSeq: UInt8, modeFlags: UInt8) -> Data {
    let clamped = max(0, min(7800, targetRpm))
    let scaled = min(255, (clamped + (rpmWireScale / 2)) / rpmWireScale)
    let b0 = UInt8(scaled & 0xFF)
    let chk = b0 ^ feedSeq ^ modeFlags ^ checksumXor
    return Data([b0, feedSeq, modeFlags, chk])
  }

  func sendBall(closeRoll: Bool = false) -> Bool {
    guard connected, let char = launchCmdChar, let p = peripheral else { return false }
    if ballCount == 0 {
      return sendIntakeDart()
    }
    feedSeq = feedSeq &+ 1
    let rpm = closeRoll ? 1800 : 6500
    let flags: UInt8 = Self.flagArm | (closeRoll ? Self.flagRollMode : Self.flagTiltUp) | Self.flagFanOn
    let data = Self.encodeLaunchCmd(targetRpm: rpm, feedSeq: feedSeq, modeFlags: flags)
    p.writeValue(data, for: char, type: .withoutResponse)
    return true
  }

  func sendIntakeDart() -> Bool {
    guard connected, let char = launchCmdChar, let p = peripheral else { return false }
    let flags: UInt8 = Self.flagIntakePull | Self.flagFanOn
    let data = Self.encodeLaunchCmd(targetRpm: 1150, feedSeq: feedSeq, modeFlags: flags)
    p.writeValue(data, for: char, type: .withoutResponse)
    return true
  }

  func sendFreezeStop() -> Bool {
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
    let flags = data[4]
    let jam = (flags & Self.statusJam) != 0
    let limp = (flags & Self.statusLimp11v1) != 0
    ballCount = count
    jamLatched = jam
    limp11v1 = limp
    onTelemetry?(count, jam, limp)
  }
}
