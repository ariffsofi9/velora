import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "InvitationSharing") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "velora/invitation_sharing", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments as? [String: String] ?? [:]
      switch call.method {
      case "email":
        guard let uri = arguments["uri"], let url = URL(string: uri),
          url.scheme == "mailto" else { result(false); return }
        UIApplication.shared.open(url, options: [:]) { result($0) }
      case "share":
        guard let text = arguments["text"],
          let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
          var presenter = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else { result(false); return }
        while let presented = presenter.presentedViewController { presenter = presented }
        let activity = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = presenter.view
        presenter.present(activity, animated: true) { result(true) }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
