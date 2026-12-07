import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var clipboardChannel: FlutterMethodChannel?
  private var clipboardURLResult: (revision: Int, url: String?)?
#if targetEnvironment(simulator)
  private var simulatorClipboardTimer: Timer?
  private var simulatorClipboardRevision: Int?
#endif

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "dubu/clipboard",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "webLink" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard #available(iOS 14.0, *) else {
        result(nil)
        return
      }

      guard let self else {
        result(nil)
        return
      }
      self.readWebLink(result, retryIfChanged: true)
    }
    clipboardChannel = channel

    let notifications = NotificationCenter.default
    for name in [UIPasteboard.changedNotification, UIPasteboard.removedNotification] {
      notifications.removeObserver(self, name: name, object: nil)
      notifications.addObserver(
        self, selector: #selector(clipboardDidChange(_:)), name: name, object: nil)
    }

#if targetEnvironment(simulator)
    // Simulator can sync the Mac pasteboard without activating the iOS scene
    // or delivering an iOS pasteboard notification.
    simulatorClipboardTimer?.invalidate()
    simulatorClipboardRevision = UIPasteboard.general.changeCount
    simulatorClipboardTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) {
      [weak self] _ in
      self?.checkSimulatorClipboard()
    }
#endif
  }

#if targetEnvironment(simulator)
  private func checkSimulatorClipboard() {
    guard UIApplication.shared.applicationState == .active else { return }
    let revision = UIPasteboard.general.changeCount
    guard revision != simulatorClipboardRevision else { return }
    simulatorClipboardRevision = revision
    notifyClipboardChanged()
  }
#endif

  @objc private func clipboardDidChange(_ notification: Notification) {
    notifyClipboardChanged()
  }

  private func notifyClipboardChanged() {
    DispatchQueue.main.async {
      self.clipboardChannel?.invokeMethod("webLinkChanged", arguments: nil)
    }
  }

  @available(iOS 14.0, *)
  private func readWebLink(_ result: @escaping FlutterResult, retryIfChanged: Bool) {
    let pasteboard = UIPasteboard.general
    let revision = pasteboard.changeCount

    func reply(with url: String?) {
      result(url.map { ["revision": revision, "url": $0] as [String: Any] })
    }

    if let cached = clipboardURLResult, cached.revision == revision {
      reply(with: cached.url)
      return
    }

    func finish(with url: String?) {
      guard pasteboard.changeCount == revision else {
        if retryIfChanged {
          readWebLink(result, retryIfChanged: false)
        } else {
          result(FlutterError(code: "CLIPBOARD_CHANGED", message: nil, details: nil))
        }
        return
      }

      // Reuse the outcome even if the system denied access to this revision.
      clipboardURLResult = (revision, url)
      reply(with: url)
    }

    let urlPattern: Set<UIPasteboard.DetectionPattern> = [.probableWebURL]
    pasteboard.detectPatterns(for: urlPattern) { detection in
      DispatchQueue.main.async {
        guard pasteboard.changeCount == revision,
              (try? detection.get())?.contains(.probableWebURL) == true else {
          finish(with: nil)
          return
        }

        // UIKit handles permission when returning the value from another app.
        pasteboard.detectValues(for: urlPattern) { detection in
          DispatchQueue.main.async {
            let url = (try? detection.get())?[.probableWebURL] as? String
            finish(with: url)
          }
        }
      }
    }
  }
}
