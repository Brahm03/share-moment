import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Keep a strong reference so the channel stays alive
  private var nativeChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Register the MethodChannel using the engineBridge messenger
    let channel = FlutterMethodChannel(
      name: "com.momentlab.shareMoments/greeting",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )

    channel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
      if call.method == "getGreeting" {
        if let args = call.arguments as? [String: Any],
           let name = args["name"] as? String {
          let systemVersion = UIDevice.current.systemVersion
          result("Hello \(name) from iOS \(systemVersion)!")
        } else {
          result(FlutterError(code: "INVALID_ARGS", message: "Name argument missing", details: nil))
        }
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    self.nativeChannel = channel
  }
}
