import Foundation
import WatchConnectivity
import WatchKit

/// Drives the OP-COURT POCKET Apple Watch UI:
/// - Single deterministic link: WatchConnectivity (`WCSession`) -> docked iPhone Flutter app
///   (<80 ms latency + full phone-vision bystander safety + rich state sync)
/// - Rich wrist haptic confirmations so the player feels every lock/catch/block without looking down.
final class WatchSessionManager: NSObject, ObservableObject, WCSessionDelegate {
  @Published private(set) var phoneReachable: Bool = false
  @Published private(set) var ballCount: Int = 0
  @Published private(set) var magazineCapacity: Int = 3
  @Published private(set) var dartActive: Bool = false
  @Published private(set) var paused: Bool = false
  @Published private(set) var jamLatched: Bool = false
  @Published private(set) var limp11v1: Bool = false
  @Published private(set) var vbatText: String = "--.-V"
  @Published private(set) var statusLabel: String = "READY"

  private var lastHapticSeq: Int = -1

  var isLinkReady: Bool {
    phoneReachable
  }

  var linkLabel: String {
    phoneReachable ? "Phone OK" : "No Phone"
  }

  override init() {
    super.init()
    if WCSession.isSupported() {
      let s = WCSession.default
      s.delegate = self
      s.activate()
    }
  }

  // MARK: - 2-Button Zero-Confusion Court Commands

  func tapBall() {
    WKInterfaceDevice.current().play(.click)
    sendPhoneCommand("ball")
  }

  func tapClearOrCancel() {
    WKInterfaceDevice.current().play(.click)
    sendPhoneCommand("clear_or_cancel")
  }

  func holdFreezeToggle() {
    WKInterfaceDevice.current().play(.stop)
    sendPhoneCommand("freeze_toggle")
  }

  private func sendPhoneCommand(_ cmd: String) {
    guard WCSession.isSupported() else {
      WKInterfaceDevice.current().play(.failure)
      return
    }
    let s = WCSession.default
    let payload: [String: Any] = ["cmd": cmd]
    if s.isReachable {
      s.sendMessage(
        payload,
        replyHandler: { [weak self] reply in
          DispatchQueue.main.async {
            self?.applyPhoneState(reply)
          }
        },
        errorHandler: { _ in
          DispatchQueue.main.async {
            WKInterfaceDevice.current().play(.failure)
          }
        }
      )
    } else {
      // Queue fallback if phone briefly slept, and buzz failure so player knows link is soft.
      s.transferUserInfo(payload)
      if cmd != "ping" {
        WKInterfaceDevice.current().play(.retry)
      }
    }
  }

  private func applyPhoneState(_ payload: [String: Any]) {
    if let c = payload["ballCount"] as? Int { ballCount = max(0, min(3, c)) }
    if let cap = payload["magazineCapacity"] as? Int { magazineCapacity = max(1, cap) }
    if let d = payload["dartActive"] as? Bool { dartActive = d }
    if let p = payload["paused"] as? Bool { paused = p }
    if let j = payload["jamLatched"] as? Bool { jamLatched = j }
    if let l = payload["limp11v1"] as? Bool { limp11v1 = l }
    if let mv = payload["vbatMv"] as? Int, mv > 0 {
      vbatText = String(format: "%.1fV", Double(mv) / 1000.0)
    }

    if jamLatched {
      statusLabel = "JAM"
    } else if paused {
      statusLabel = "FROZEN"
    } else if dartActive {
      statusLabel = "SCOOPING"
    } else if limp11v1 {
      statusLabel = "LOW BATT"
    } else if let lbl = payload["statusLabel"] as? String, !lbl.isEmpty {
      statusLabel = lbl
    } else {
      statusLabel = ballCount > 0 ? "READY" : "EMPTY"
    }

    if let haptic = payload["haptic"] as? String,
       let seq = payload["hapticSeq"] as? Int,
       seq != lastHapticSeq {
      lastHapticSeq = seq
      playNamedHaptic(haptic)
    }
  }

  private func playNamedHaptic(_ name: String) {
    switch name {
    case "toss", "catch", "success":
      WKInterfaceDevice.current().play(.success)
    case "scoop":
      WKInterfaceDevice.current().play(.notification)
    case "stop":
      WKInterfaceDevice.current().play(.stop)
    case "blocked", "jam":
      WKInterfaceDevice.current().play(.failure)
    default:
      break
    }
  }

  // MARK: - WCSessionDelegate

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    DispatchQueue.main.async {
      self.phoneReachable = session.isReachable
      if !session.receivedApplicationContext.isEmpty {
        self.applyPhoneState(session.receivedApplicationContext)
      }
      if session.isReachable {
        self.sendPhoneCommand("ping")
      }
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    DispatchQueue.main.async {
      self.phoneReachable = session.isReachable
    }
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    DispatchQueue.main.async {
      self.applyPhoneState(message)
    }
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    DispatchQueue.main.async {
      self.applyPhoneState(applicationContext)
    }
  }
}
