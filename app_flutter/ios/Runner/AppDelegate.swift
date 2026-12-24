import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let bleManager = TennisBotBleManager()
  private let visionManager = TennisBotVisionManager()
  private let watchManager = TennisBotWatchManager()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UIApplication.shared.isIdleTimerDisabled = true
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.applicationRegistrar
    let messenger = registrar.messenger()
    bleManager.register(with: messenger)
    visionManager.register(with: messenger)
    watchManager.register(with: messenger)
    registrar.register(visionManager.previewFactory(), withId: "com.tennisbot/camera_preview")
  }
}
