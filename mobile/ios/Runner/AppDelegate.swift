import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Phải trùng với Shared.group / baseURLKey trong ios/NextWidget/NextWidget.swift.
  private let appGroup = "group.com.showmeproduct.mobile"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // Cầu nối tới widget, cùng tên kênh với Android (lib/services/widget_bridge.dart).
    let channel = FlutterMethodChannel(
      name: "3next/widget",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [appGroup] call, result in
      switch call.method {
      case "setApiBaseUrl":
        let url = (call.arguments as? String ?? "").trimmingCharacters(in: .whitespaces)
        let clean = url.hasSuffix("/") ? String(url.dropLast()) : url
        let defaults = UserDefaults(suiteName: appGroup)
        if defaults?.string(forKey: "base_url") != clean { defaults?.removeObject(forKey: "cached_top") }
        defaults?.set(clean, forKey: "base_url")
        WidgetCenter.shared.reloadAllTimelines()
        result(nil)
      case "refresh":
        WidgetCenter.shared.reloadAllTimelines()
        result(nil)
      case "pin":
        // iOS không cho app thêm widget thay người dùng.
        result(false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
