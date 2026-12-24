import SwiftUI

/// Entry point for the OP-COURT POCKET Apple Watch companion app.
/// Supports both paired-iPhone WatchConnectivity control and direct Watch-to-ESP32
/// CoreBluetooth fallback (for players who dock a spare phone on the robot).
@main
struct BallBoyWatchApp: App {
  @StateObject private var controller = WatchSessionManager()

  var body: some Scene {
    WindowGroup {
      ContentView(controller: controller)
    }
  }
}
