import Flutter
import UIKit
import FamilyControls
import ManagedSettings

@main
@objc class AppDelegate: FlutterAppDelegate {

    @available(iOS 16.0, *)
    private lazy var store = ManagedSettingsStore()

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        GeneratedPluginRegistrant.register(with: self)
        setupLockChannel()
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    private func setupLockChannel() {
        guard let controller = window?.rootViewController as? FlutterViewController else { return }
        let channel = FlutterMethodChannel(
            name: "com.externallock.app/lock",
            binaryMessenger: controller.binaryMessenger
        )
        channel.setMethodCallHandler { [weak self] call, result in
            self?.handleMethodCall(call, result: result)
        }
    }

    private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if #available(iOS 16.0, *) {
            switch call.method {

            case "checkPermissions":
                let status = AuthorizationCenter.shared.authorizationStatus
                let granted = (status == .approved)
                result([
                    "hasOverlayPermission": granted,
                    "hasAccessibilityPermission": granted,
                    "hasFamilyControlsPermission": granted,
                ])

            case "requestFamilyControlsAuthorization":
                Task {
                    do {
                        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                        DispatchQueue.main.async { result(true) }
                    } catch {
                        DispatchQueue.main.async { result(false) }
                    }
                }

            case "enableLock":
                // 全カテゴリをブロック（電話アプリはiOSシステム保護により常にアクセス可能）
                store.shield.applicationCategories = .all()
                store.shield.webDomainCategories = .all()
                result(true)

            case "disableLock":
                store.shield.applicationCategories = nil
                store.shield.webDomainCategories = nil
                result(true)

            case "getLockStatus":
                result(store.shield.applicationCategories != nil)

            case "requestOverlayPermission":
                // iOSはFamilyControls認証を使用
                Task {
                    do {
                        try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
                        DispatchQueue.main.async { result(nil) }
                    } catch {
                        DispatchQueue.main.async { result(nil) }
                    }
                }

            case "openAccessibilitySettings":
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
                result(nil)

            default:
                result(FlutterMethodNotImplemented)
            }
        } else {
            switch call.method {
            case "checkPermissions":
                result([
                    "hasOverlayPermission": false,
                    "hasAccessibilityPermission": false,
                    "hasFamilyControlsPermission": false,
                ])
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }
}
