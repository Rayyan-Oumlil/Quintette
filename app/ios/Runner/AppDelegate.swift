import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let notifications = PhoneNotifications()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Set before the launch ends, or the tap that opened the app is lost.
    UNUserNotificationCenter.current().delegate = notifications
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    notifications.connect(engineBridge.applicationRegistrar.messenger())
  }

  override func application(
    _ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    notifications.answer(token: deviceToken.map { String(format: "%02x", $0) }.joined())
  }

  override func application(
    _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    notifications.answer(token: nil)
  }
}

/// The iPhone's side of lib/notifications.dart.
final class PhoneNotifications: NSObject, UNUserNotificationCenterDelegate {
  private var channel: FlutterMethodChannel?
  private var waiting: [FlutterResult] = []
  /// The tab that a tapped notification opens, until the app has read it.
  private var launchTab: Int?

  func connect(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "quintette/notifications", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call.method, result) }
    self.channel = channel
  }

  func answer(token: String?) {
    waiting.forEach { $0(token) }
    waiting = []
  }

  private func handle(_ method: String, _ result: @escaping FlutterResult) {
    let center = UNUserNotificationCenter.current()
    switch method {
    case "status":
      status(result)
    case "request":
      center.requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in self?.status(result) }
    case "register":
      waiting.append(result)
      UIApplication.shared.registerForRemoteNotifications()
    case "unregister":
      UIApplication.shared.unregisterForRemoteNotifications()
      result(nil)
    case "launchTab":
      result(launchTab)
      launchTab = nil
    case "openSettings":
      var address = UIApplication.openSettingsURLString
      if #available(iOS 16.0, *) { address = UIApplication.openNotificationSettingsURLString }
      if let url = URL(string: address) { UIApplication.shared.open(url) }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func status(_ result: @escaping FlutterResult) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let name: String
      switch settings.authorizationStatus {
      case .notDetermined: name = "unasked"
      case .denied: name = "refused"
      default: name = "allowed"
      }
      DispatchQueue.main.async { result(name) }
    }
  }

  // While the app is open, the notification shows at the top as in other apps.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .sound])
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let tab = response.notification.request.content.userInfo["tab"] as? Int ?? 1
    // The app asks for it now, or once it has started.
    launchTab = tab
    channel?.invokeMethod("opened", arguments: nil)
    completionHandler()
  }
}
