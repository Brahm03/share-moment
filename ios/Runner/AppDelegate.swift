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
      switch call.method {
      case "getGreeting":
        if let args = call.arguments as? [String: Any],
           let name = args["name"] as? String {
          let systemVersion = UIDevice.current.systemVersion
          result("Hello \(name) from iOS \(systemVersion)!")
        } else {
          result(FlutterError(code: "INVALID_ARGS", message: "Name argument missing", details: nil))
        }
      case "setAppIcon":
        let key = (call.arguments as? [String: Any])?["iconKey"] as? String ?? "default"
        AppDelegate.applyAppIcon(key: key, result: result)
      case "getAppIcon":
        let saved = UserDefaults.standard.string(forKey: "selected_app_icon") ?? "default"
        result(saved)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    self.nativeChannel = channel
  }

  /// Альтернативные иконки приложения (см. CFBundleAlternateIcons в Info.plist):
  /// ключ стиля логотипа -> имя набора иконок в Assets.xcassets.
  private static let alternateIcons: [String: String] = [
    "default": "AppIcon-Default",
    "film": "AppIcon-Film",
    "light": "AppIcon-Light",
    "mint": "AppIcon-Mint",
    "neon": "AppIcon-Neon",
    "sunset": "AppIcon-Sunset",
  ]

  /// Переключает иконку приложения на рабочем столе. iOS при первом
  /// переключении показывает системный алерт — это поведение платформы.
  static func applyAppIcon(key: String, result: @escaping FlutterResult) {
    let resolvedKey = alternateIcons[key] != nil ? key : "default"
    UserDefaults.standard.set(resolvedKey, forKey: "selected_app_icon")
    let name = alternateIcons[resolvedKey] ?? "AppIcon-Default"
    DispatchQueue.main.async {
      guard UIApplication.shared.supportsAlternateIcons else {
        result(FlutterError(code: "UNSUPPORTED", message: "Alternate icons not supported", details: nil))
        return
      }
      UIApplication.shared.setAlternateIconName(name) { error in
        if let error = error {
          result(FlutterError(code: "ICON_ERROR", message: error.localizedDescription, details: nil))
        } else {
          result(true)
        }
      }
    }
  }
}
