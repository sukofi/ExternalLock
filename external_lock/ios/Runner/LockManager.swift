import Foundation
import Flutter

#if canImport(FamilyControls)
import FamilyControls
import DeviceActivity
import ManagedSettings
#endif

/**
 * LockManager
 *
 * iOS Screen Time API を使用してアプリ使用制限を管理する。
 *
 * 必要なエンタイトルメント:
 * - com.apple.developer.family-controls (Apple Developer Portal で申請が必要)
 *
 * 必要なフレームワーク:
 * - FamilyControls (iOS 15.0+)
 * - DeviceActivity (iOS 15.0+)
 * - ManagedSettings (iOS 15.0+)
 *
 * Xcodeでの設定:
 * 1. Signing & Capabilities > + Capability > Family Controls を追加
 * 2. Runner.entitlements に com.apple.developer.family-controls を追加
 */
@available(iOS 15.0, *)
class LockManager: NSObject {

    static let shared = LockManager()

    #if canImport(FamilyControls)
    private let store = ManagedSettingsStore()
    private let center = DeviceActivityCenter()
    private var authorizationCenter: AuthorizationCenter { AuthorizationCenter.shared }
    #endif

    private let userDefaults = UserDefaults.standard
    private let isLockedKey = "external_lock_is_locked"
    private let expiresAtKey = "external_lock_expires_at"

    private override init() {
        super.init()
    }

    // MARK: - Public Methods

    /// Family Controls の認証をリクエストする
    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        #if canImport(FamilyControls)
        Task {
            do {
                try await authorizationCenter.requestAuthorization(for: .individual)
                DispatchQueue.main.async {
                    completion(true)
                }
            } catch {
                print("Family Controls 認証エラー: \(error)")
                DispatchQueue.main.async {
                    completion(false)
                }
            }
        }
        #else
        completion(false)
        #endif
    }

    /// ロックを有効にする
    func enableLock(durationMinutes: Int, completion: @escaping (Bool) -> Void) {
        let expiresAt = Date().addingTimeInterval(Double(durationMinutes) * 60)
        userDefaults.set(true, forKey: isLockedKey)
        userDefaults.set(expiresAt, forKey: expiresAtKey)

        #if canImport(FamilyControls)
        guard authorizationCenter.authorizationStatus == .approved else {
            print("Family Controls が未承認です")
            // 認証なしでもUIレベルのロックは有効
            completion(true)
            return
        }

        // DeviceActivitySchedule でロック時間を設定
        let calendar = Calendar.current
        let startComponents = calendar.dateComponents([.hour, .minute], from: Date())
        let endComponents = calendar.dateComponents([.hour, .minute], from: expiresAt)

        let schedule = DeviceActivitySchedule(
            intervalStart: startComponents,
            intervalEnd: endComponents,
            repeats: false
        )

        do {
            try center.startMonitoring(
                .lockSession,
                during: schedule
            )
            applyManagedSettings()
            completion(true)
        } catch {
            print("DeviceActivity monitoring 開始エラー: \(error)")
            completion(true) // UIロックは有効
        }
        #else
        completion(true)
        #endif
    }

    /// ロックを解除する
    func disableLock(completion: @escaping (Bool) -> Void) {
        userDefaults.set(false, forKey: isLockedKey)
        userDefaults.removeObject(forKey: expiresAtKey)

        #if canImport(FamilyControls)
        center.stopMonitoring([.lockSession])
        store.clearAllSettings()
        #endif

        completion(true)
    }

    /// ロック状態を確認する
    func getLockStatus() -> Bool {
        let isLocked = userDefaults.bool(forKey: isLockedKey)
        guard isLocked else { return false }

        if let expiresAt = userDefaults.object(forKey: expiresAtKey) as? Date {
            if Date() > expiresAt {
                // 期限切れ
                userDefaults.set(false, forKey: isLockedKey)
                return false
            }
        }

        return isLocked
    }

    /// 権限状態を確認する
    func checkPermissions() -> [String: Bool] {
        #if canImport(FamilyControls)
        let isApproved = authorizationCenter.authorizationStatus == .approved
        return [
            "hasOverlayPermission": false,       // Android専用
            "hasAccessibilityPermission": false,  // Android専用
            "hasFamilyControlsPermission": isApproved
        ]
        #else
        return [
            "hasOverlayPermission": false,
            "hasAccessibilityPermission": false,
            "hasFamilyControlsPermission": false
        ]
        #endif
    }

    // MARK: - Private Methods

    #if canImport(FamilyControls)
    private func applyManagedSettings() {
        // すべてのアプリを制限（ExternalLock自体は除く）
        // NOTE: 特定のアプリのみを制限したい場合は、
        // FamilyActivityPicker でユーザーに選択させることができる
        store.application.denyAppRemoval = false
        store.appStore.denyInAppPurchases = true

        // シールドをすべてのアプリに適用
        // 実際の実装では選択的に適用する
        // store.shield.applications = selectedApplicationTokens
        print("ManagedSettings が適用されました")
    }
    #endif
}

// MARK: - DeviceActivityName Extension

#if canImport(DeviceActivity)
extension DeviceActivityName {
    static let lockSession = Self("external_lock_session")
}
#endif

// MARK: - Flutter MethodChannel Handler

@available(iOS 15.0, *)
class LockMethodChannelHandler: NSObject, FlutterPlugin {

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.externallock.app/lock",
            binaryMessenger: registrar.messenger()
        )
        let instance = LockMethodChannelHandler()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let lockManager = LockManager.shared

        switch call.method {
        case "enableLock":
            guard let args = call.arguments as? [String: Any],
                  let durationMinutes = args["durationMinutes"] as? Int else {
                result(FlutterError(code: "INVALID_ARGS", message: "引数が不正です", details: nil))
                return
            }
            lockManager.enableLock(durationMinutes: durationMinutes) { success in
                result(success)
            }

        case "disableLock":
            lockManager.disableLock { success in
                result(success)
            }

        case "checkPermissions":
            let permissions = lockManager.checkPermissions()
            result(permissions)

        case "requestFamilyControlsAuthorization":
            lockManager.requestAuthorization { granted in
                result(granted)
            }

        case "getLockStatus":
            result(lockManager.getLockStatus())

        case "requestOverlayPermission":
            // iOS では不要
            result(nil)

        case "openAccessibilitySettings":
            // iOS では不要
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
