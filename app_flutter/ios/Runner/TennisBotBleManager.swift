import CoreBluetooth
import Flutter
import Foundation

/// Native iOS CoreBluetooth transport for TennisBot.
/// Mirrors protocol/tennisbot_spec.json (protocol_version = 1).
final class TennisBotBleManager: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate, FlutterStreamHandler {
  static let serviceUuid = CBUUID(string: "4f540001-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let cmdUuid = CBUUID(string: "4f540002-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let telemUuid = CBUUID(string: "4f540003-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let protoVerUuid = CBUUID(string: "4f540004-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let launchCmdUuid = CBUUID(string: "4f540005-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let launchTelemUuid = CBUUID(string: "4f540006-9c2d-4a12-8b3e-1f6c7d8e9a01")
  static let deviceName = "TennisBot"
  static let esp32WatchdogMs = 250

  // Backwards-compatible 6-byte TELEM bitmasks (protocol_version = 1)
  static let swBasketOrStandOpen: UInt8 = 8
  static let swRadarClose: UInt8 = 16
  static let swCurrentBump: UInt8 = 32
  static let statusIrFouled: UInt8 = 64
  static let statusSwQuarantined: UInt8 = 128

  private let queue = DispatchQueue(label: "com.tennisbot.ble", qos: .userInteractive)
  private var central: CBCentralManager?
  private var peripheral: CBPeripheral?
  private var cmdChar: CBCharacteristic?
  private var telemChar: CBCharacteristic?
  private var protoVerChar: CBCharacteristic?
  private var launchCmdChar: CBCharacteristic?
  private var launchTelemChar: CBCharacteristic?

  private var eventSink: FlutterEventSink?
  private var pendingConnectResult: FlutterResult?
  private var scanTimeoutWorkItem: DispatchWorkItem?
  private var userDisconnected = false
  private var negotiatedProtoVer: Int?

  // 1-slot latest-wins conflation buffers (drive CMD + BallBoy LAUNCH_CMD)
  private var latestCmdData: Data?
  private var latestLaunchCmdData: Data?
  private var writeInFlight = false

  func register(with messenger: FlutterBinaryMessenger) {
    let method = FlutterMethodChannel(name: "com.tennisbot/ble", binaryMessenger: messenger)
    method.setMethodCallHandler { [weak self] call, result in
      self?.handleCall(call, result: result)
    }
    let events = FlutterEventChannel(name: "com.tennisbot/ble/events", binaryMessenger: messenger)
    events.setStreamHandler(self)
  }

  private func handleCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "connect":
      queue.async { [weak self] in
        guard let self = self else { return }
        self.userDisconnected = false
        self.pendingConnectResult = result
        if self.central == nil {
          self.central = CBCentralManager(delegate: self, queue: self.queue)
        } else if self.central?.state == .poweredOn {
          self.startScan()
        }
      }
    case "disconnect":
      queue.async { [weak self] in
        guard let self = self else { return }
        self.userDisconnected = true
        self.cancelScanTimeout()
        self.central?.stopScan()
        if let p = self.peripheral {
          self.central?.cancelPeripheralConnection(p)
        }
        self.cleanupPeripheral()
        DispatchQueue.main.async { result(true) }
      }
    case "sendCmd":
      guard let typed = call.arguments as? FlutterStandardTypedData else {
        result(FlutterError(code: "BAD_ARGS", message: "Expected Uint8List(4)", details: nil))
        return
      }
      let data = typed.data
      queue.async { [weak self] in
        self?.enqueueLatestWrite(data)
      }
      result(nil)
    case "sendLaunchCmd":
      guard let typed = call.arguments as? FlutterStandardTypedData, typed.data.count == 4 else {
        result(FlutterError(code: "BAD_ARGS", message: "Expected Uint8List(4)", details: nil))
        return
      }
      let data = typed.data
      queue.async { [weak self] in
        self?.enqueueLatestLaunchWrite(data)
      }
      result(nil)
    case "status":
      queue.async { [weak self] in
        guard let self = self else { return }
        let connected = (self.peripheral?.state == .connected && self.cmdChar != nil)
        let payload: [String: Any?] = [
          "connected": connected,
          "protocolVersion": self.negotiatedProtoVer,
          "name": self.peripheral?.name,
          "hasLauncher": self.launchCmdChar != nil,
        ]
        DispatchQueue.main.async { result(payload) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func cancelScanTimeout() {
    scanTimeoutWorkItem?.cancel()
    scanTimeoutWorkItem = nil
  }

  private func startScan() {
    cancelScanTimeout()
    central?.scanForPeripherals(
      withServices: [Self.serviceUuid],
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
    )
    let work = DispatchWorkItem { [weak self] in
      guard let self = self, self.peripheral == nil else { return }
      self.central?.stopScan()
      self.emitEvent(["type": "state", "connected": false, "reason": "scan_timeout"])
      if let cb = self.pendingConnectResult {
        self.pendingConnectResult = nil
        DispatchQueue.main.async {
          cb(FlutterError(code: "SCAN_TIMEOUT", message: "TennisBot not found within 10 s — check robot power switch", details: nil))
        }
      }
    }
    scanTimeoutWorkItem = work
    queue.asyncAfter(deadline: .now() + 10.0, execute: work)
  }

  private func enqueueLatestWrite(_ data: Data) {
    latestCmdData = data
    flushLatestWriteIfReady()
  }

  private func enqueueLatestLaunchWrite(_ data: Data) {
    guard launchCmdChar != nil else { return }
    latestLaunchCmdData = data
    flushLatestWriteIfReady()
  }

  private func flushLatestWriteIfReady() {
    guard let p = peripheral, p.state == .connected else { return }
    var pending = false
    if let ch = cmdChar, let data = latestCmdData {
      if p.canSendWriteWithoutResponse {
        latestCmdData = nil
        p.writeValue(data, for: ch, type: .withoutResponse)
      } else {
        pending = true
      }
    }
    if let ch = launchCmdChar, let data = latestLaunchCmdData {
      if p.canSendWriteWithoutResponse {
        latestLaunchCmdData = nil
        p.writeValue(data, for: ch, type: .withoutResponse)
      } else {
        pending = true
      }
    }
    writeInFlight = pending
  }

  private func cleanupPeripheral() {
    peripheral = nil
    cmdChar = nil
    telemChar = nil
    protoVerChar = nil
    launchCmdChar = nil
    launchTelemChar = nil
    negotiatedProtoVer = nil
    latestCmdData = nil
    latestLaunchCmdData = nil
    writeInFlight = false
  }

  private func emitEvent(_ payload: [String: Any]) {
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?(payload)
    }
  }

  // MARK: - CBCentralManagerDelegate

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    if central.state == .poweredOn, pendingConnectResult != nil {
      startScan()
    } else if central.state != .poweredOn {
      emitEvent(["type": "state", "connected": false, "reason": "bt_\(central.state.rawValue)"])
      if let cb = pendingConnectResult {
        pendingConnectResult = nil
        DispatchQueue.main.async {
          cb(FlutterError(code: "BT_OFF", message: "Bluetooth unavailable", details: nil))
        }
      }
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    cancelScanTimeout()
    central.stopScan()
    self.peripheral = peripheral
    peripheral.delegate = self
    central.connect(peripheral, options: nil)
  }

  func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    peripheral.discoverServices([Self.serviceUuid])
  }

  func centralManager(
    _ central: CBCentralManager,
    didFailToConnect peripheral: CBPeripheral,
    error: Error?
  ) {
    cancelScanTimeout()
    cleanupPeripheral()
    emitEvent(["type": "state", "connected": false])
    if let cb = pendingConnectResult {
      pendingConnectResult = nil
      DispatchQueue.main.async {
        cb(FlutterError(code: "CONNECT_FAIL", message: error?.localizedDescription, details: nil))
      }
    }
  }

  func centralManager(
    _ central: CBCentralManager,
    didDisconnectPeripheral peripheral: CBPeripheral,
    error: Error?
  ) {
    cleanupPeripheral()
    emitEvent(["type": "state", "connected": false])
    if !userDisconnected && central.state == .poweredOn {
      queue.asyncAfter(deadline: .now() + 1.5) { [weak self] in
        guard let self = self, !self.userDisconnected, self.peripheral == nil,
              self.central?.state == .poweredOn else { return }
        self.startScan()
      }
    }
  }

  // MARK: - CBPeripheralDelegate

  func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    guard let services = peripheral.services else { return }
    for svc in services where svc.uuid == Self.serviceUuid {
      peripheral.discoverCharacteristics(
        [Self.cmdUuid, Self.telemUuid, Self.protoVerUuid, Self.launchCmdUuid, Self.launchTelemUuid],
        for: svc
      )
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didDiscoverCharacteristicsFor service: CBService,
    error: Error?
  ) {
    guard let chars = service.characteristics else { return }
    for ch in chars {
      if ch.uuid == Self.cmdUuid { cmdChar = ch }
      if ch.uuid == Self.telemUuid {
        telemChar = ch
        peripheral.setNotifyValue(true, for: ch)
      }
      if ch.uuid == Self.protoVerUuid {
        protoVerChar = ch
        peripheral.readValue(for: ch)
      }
      if ch.uuid == Self.launchCmdUuid { launchCmdChar = ch }
      if ch.uuid == Self.launchTelemUuid {
        launchTelemChar = ch
        peripheral.setNotifyValue(true, for: ch)
      }
    }

    if cmdChar != nil && telemChar != nil {
      emitEvent(["type": "state", "connected": true, "protocolVersion": negotiatedProtoVer ?? 1])
      if let cb = pendingConnectResult {
        pendingConnectResult = nil
        DispatchQueue.main.async { cb(true) }
      }
    }
  }

  func peripheral(
    _ peripheral: CBPeripheral,
    didUpdateValueFor characteristic: CBCharacteristic,
    error: Error?
  ) {
    guard error == nil, let value = characteristic.value else { return }
    if characteristic.uuid == Self.protoVerUuid, let first = value.first {
      negotiatedProtoVer = Int(first)
      emitEvent(["type": "proto", "protocolVersion": Int(first)])
    } else if characteristic.uuid == Self.telemUuid, value.count >= 6 {
      emitEvent([
        "type": "telem",
        "bytes": FlutterStandardTypedData(bytes: value),
      ])
    } else if characteristic.uuid == Self.launchTelemUuid, value.count >= 6 {
      emitEvent([
        "type": "launch_telem",
        "bytes": FlutterStandardTypedData(bytes: value),
      ])
    }
  }

  func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
    if writeInFlight {
      flushLatestWriteIfReady()
    }
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    return nil
  }
}
