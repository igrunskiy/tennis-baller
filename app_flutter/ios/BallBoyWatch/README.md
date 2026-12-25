# OP-COURT POCKET — Apple Watch Companion App (`BallBoyWatch`)

Sweat-proof, no-look 2-half Apple Watch controller for **OP-COURT POCKET Rev 7.2**.

## Controls
- **Top Half (Optic Yellow — `BALL`):** Tap (or **Apple Watch Double-Tap finger pinch** on watchOS 11+ while holding your racket) to send 1 ball. If the robot is empty (`0/3`), automatically darts & scoops 1 net ball.
- **Bottom Half (Orange — `CLEAR NET`):** Tap to scoop a dead net ball (or cancel mid-run). **Hold `0.75 s`** for instant **FREEZE / E-STOP** (hold again to resume).
- **Top Status Pill (`Phone OK` / `No Phone`):** Shows live `WatchConnectivity` (`WCSession`) link status to the docked iPhone running the Flutter app (`<80 ms` latency + full phone-vision bystander safety + rich wrist haptics).

## 1-Minute Xcode Setup (macOS)
The iPhone-side `WatchConnectivity` bridge (`Runner/TennisBotWatchManager.swift`) is already linked into `Runner.xcodeproj` and compiled on CI. To embed the Watch target when building on macOS:

1. Open `app_flutter/ios/Runner.xcworkspace` in Xcode.
2. **File → New → Target… → watchOS → App**, name it `BallBoyWatch`, set **Watch App for Existing iOS App** (`Runner`), bundle ID `com.tennisbot.tennisbotApp.watchkitapp`, minimum deployment **watchOS 10.0**.
3. Replace the generated Swift files & `Info.plist` in the `BallBoyWatch` target with the files in `app_flutter/ios/BallBoyWatch/` (`BallBoyWatchApp.swift`, `WatchSessionManager.swift`, `ContentView.swift`, `Info.plist`).
4. Select your Apple Developer Team on both `Runner` and `BallBoyWatch`, then run on your iPhone + Apple Watch.
