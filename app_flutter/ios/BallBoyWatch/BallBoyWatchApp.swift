import SwiftUI

/// Entry point for the OP-COURT POCKET Apple Watch companion app.
/// Routes all court commands through paired-iPhone WatchConnectivity so the
/// docked iPhone's vision safety gates always guard every dart and toss.
@main
struct BallBoyWatchApp: App {
  @StateObject private var controller = WatchSessionManager()

  var body: some Scene {
    WindowGroup {
      ContentView(controller: controller)
    }
  }
}
