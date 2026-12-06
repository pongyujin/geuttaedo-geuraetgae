import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // 앱을 보고 있을 때도 알림이 뜨고, 알림을 누르면 앱에 전달되게 (flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "GeuttaedoWidgetBridge") {
      WidgetBridge.attach(registrar.messenger())
    }
  }
}

/// 홈 화면 위젯과 데이터 주고받기 (lib/services/widget_bridge.dart).
/// 앱과 위젯은 App Group의 UserDefaults를 함께 쓴다.
enum WidgetBridge {
  static let group = "group.com.geuttaedo.geuttaedoGeuraetgae"
  static var channel: FlutterMethodChannel?

  static func attach(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "geuttaedo/widget", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let defaults = UserDefaults(suiteName: group)
      switch call.method {
      case "save":
        // 앱이 위젯에 그릴 것(스냅샷)을 적고 위젯을 다시 그린다
        defaults?.set(call.arguments as? String, forKey: "snapshot")
        WidgetCenter.shared.reloadAllTimelines()
        result(nil)
      case "takePending":
        // 위젯이 인터넷 없이 눌린 것: 앱이 가져가 서버에 올린다
        let pending = defaults?.string(forKey: "pending")
        defaults?.removeObject(forKey: "pending")
        result(pending)
      case "putPending":
        // 앱도 못 올린 것은 다시 넣어 둔다 (위젯이 쌓은 것과 합친다)
        let back = decode(call.arguments as? String)
        let now = decode(defaults?.string(forKey: "pending"))
        defaults?.set(encode(back + now), forKey: "pending")
        result(nil)
      case "clear":
        for key in ["snapshot", "pending", "localMood", "localDoses", "doseCheck"] {
          defaults?.removeObject(forKey: key)
        }
        WidgetCenter.shared.reloadAllTimelines()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  private static func decode(_ text: String?) -> [Any] {
    guard let data = text?.data(using: .utf8),
          let list = try? JSONSerialization.jsonObject(with: data) as? [Any] else { return [] }
    return list
  }

  private static func encode(_ list: [Any]) -> String? {
    guard let data = try? JSONSerialization.data(withJSONObject: list) else { return nil }
    return String(data: data, encoding: .utf8)
  }
}
