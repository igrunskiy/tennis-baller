import Flutter
import Foundation
import WatchConnectivity

/// Native iOS WatchConnectivity bridge for OP-COURT POCKET Apple Watch control.
///
/// Channels:
/// - MethodChannel `com.tennisbot/watch`:
///   - `pushState(Map)` -> sends live BallBoy state + haptic event to the paired Apple Watch
///     via immediate `sendMessage` (when reachable) and persistent `updateApplicationContext`.
///   - `getStatus()` -> returns `{supported, paired, watchAppInstalled, reachable}`.
/// - EventChannel `com.tennisbot/watch/events`:
///   - `{type: "cmd", cmd: "ball" | "clear_or_cancel" | "freeze_toggle", tsMs: Int}`
///   - `{type: "status", supported: Bool, paired: Bool, watchAppInstalled: Bool, reachable: Bool}`
final class TennisBotWatchManager: NSObject, FlutterStreamHandler, WCSessionDelegate {
  private var eventSink: FlutterEventSink?
  private var lastStatePayload: [String: Any] = [:]

  func register(with messenger: FlutterBinaryMessenger) {
    let methodChannel = FlutterMethodChannel(
      name: "com.tennisbot/watch",
      binaryMessenger: messenger
    )
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }

    let eventChannel = FlutterEventChannel(
      name: "com.tennisbot/watch/events",
      binaryMessenger: messenger
    )
    eventChannel.setStreamHandler(self)

    if WCSession.isSupported() {
      let session = WCSession.default
      session.delegate = self
      session.activate()
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getStatus":
      result(currentStatusPayload())
    case "pushState":
      guard let raw = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      lastStatePayload = raw
      pushToWatch(raw)
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func currentStatusPayload() -> [String: Any] {
    guard WCSession.isSupported() else {
      return [
        "type": "status",
        "supported": false,
        "paired": false,
        "watchAppInstalled": false,
        "reachable": false,
      ]
    }
    let s = WCSession.default
    return [
      "type": "status",
      "supported": true,
      "paired": s.isPaired,
      "watchAppInstalled": s.isWatchAppInstalled,
      "reachable": s.isReachable,
    ]
  }

  private func emitStatus() {
    let payload = currentStatusPayload()
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?(payload)
    }
  }

  private func emitCommand(_ cmd: String) {
    let tsMs = Int(Date().timeIntervalSince1970 * 1000.0)
    let payload: [String: Any] = [
      "type": "cmd",
      "cmd": cmd,
      "tsMs": tsMs,
    ]
    DispatchQueue.main.async { [weak self] in
      self?.eventSink?(payload)
    }
  }

  private func pushToWatch(_ payload: [String: Any]) {
    guard WCSession.isSupported() else { return }
    let s = WCSession.default
    guard s.activationState == .activated, s.isPaired, s.isWatchAppInstalled else { return }

    // Persist latest state so the Watch always shows fresh ball count / battery on wake.
    do {
      try s.updateApplicationContext(payload)
    } catch {
      // Non-fatal: Watch app may not be installed yet or busy.
    }

    // Immediate live push when Watch screen is active for <80 ms haptic feedback.
    if s.isReachable {
      s.sendMessage(payload, replyHandler: nil, errorHandler: nil)
    }
  }

  // MARK: - FlutterStreamHandler

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    emitStatus()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  // MARK: - WCSessionDelegate

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    emitStatus()
    if activationState == .activated && !lastStatePayload.isEmpty {
      pushToWatch(lastStatePayload)
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {
    emitStatus()
  }

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
    emitStatus()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    emitStatus()
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    emitStatus()
    if session.isReachable && !lastStatePayload.isEmpty {
      pushToWatch(lastStatePayload)
    }
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    handleIncomingWatchPayload(message)
  }

  func session(
    _ session: WCSession,
    didReceiveMessage message: [String: Any],
    replyHandler: @escaping ([String: Any]) -> Void
  ) {
    handleIncomingWatchPayload(message)
    var ack = lastStatePayload
    ack["ack"] = true
    replyHandler(ack)
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    handleIncomingWatchPayload(userInfo)
  }

  private func handleIncomingWatchPayload(_ payload: [String: Any]) {
    guard let cmd = payload["cmd"] as? String else { return }
    switch cmd {
    case "ball", "clear_or_cancel", "freeze_toggle":
      emitCommand(cmd)
    case "ping":
      if !lastStatePayload.isEmpty {
        pushToWatch(lastStatePayload)
      }
      emitStatus()
    default:
      break
    }
  }
}
