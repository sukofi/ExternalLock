package com.externallock

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.view.accessibility.AccessibilityEvent
import android.util.Log

/**
 * LockAccessibilityService
 *
 * フォアグラウンドで起動中のアプリを監視し、ロック中は
 * OverlayLockActivity を表示してアプリの使用をブロックする。
 *
 * 必要な権限: BIND_ACCESSIBILITY_SERVICE
 * AndroidManifest.xml で <service> タグに設定済み
 */
class LockAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "LockAccessibilityService"
        // これらのパッケージはロック中でも使用を許可する
        private val WHITELIST = setOf(
            "com.externallock.app",       // 自アプリ
            "com.android.systemui",        // システムUI
            "com.android.launcher",        // ホームアプリ
            "com.android.launcher3",
            "com.google.android.apps.nexuslauncher",
            "com.sec.android.app.launcher", // Samsung
            "com.miui.home",               // MIUI
            "com.huawei.android.launcher", // Huawei
            "com.android.settings",        // 設定
            "com.android.phone",           // 電話
            "com.android.dialer",          // ダイヤラー
        )
    }

    private var isOverlayShowing = false
    private var lastPackageName: String? = null

    private val unlockReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.externallock.UNLOCK") {
                isOverlayShowing = false
                Log.d(TAG, "ロック解除ブロードキャスト受信")
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        Log.d(TAG, "アクセシビリティサービス接続")

        val info = AccessibilityServiceInfo().apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                    AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            flags = AccessibilityServiceInfo.FLAG_REPORT_VIEW_IDS
            notificationTimeout = 100
        }
        serviceInfo = info

        // ロック解除ブロードキャストのレシーバー登録
        val filter = IntentFilter("com.externallock.UNLOCK")
        registerReceiver(unlockReceiver, filter)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return

        val packageName = event.packageName?.toString() ?: return

        // パッケージが変わっていない場合はスキップ
        if (packageName == lastPackageName) return
        lastPackageName = packageName

        // ロック状態を確認
        if (!isCurrentlyLocked()) {
            isOverlayShowing = false
            return
        }

        // ホワイトリストのアプリは通過させる
        if (WHITELIST.contains(packageName)) {
            return
        }

        // ロック中にホワイトリスト外のアプリが起動された場合
        Log.d(TAG, "ロック中に不正なアプリが検出されました: $packageName")
        showOverlay()
    }

    private fun isCurrentlyLocked(): Boolean {
        val prefs = getSharedPreferences("external_lock", Context.MODE_PRIVATE)
        val isLocked = prefs.getBoolean("is_locked", false)
        val expiresAt = prefs.getLong("expires_at", 0L)

        // 期限チェック
        if (isLocked && expiresAt > 0 && System.currentTimeMillis() > expiresAt) {
            prefs.edit().putBoolean("is_locked", false).apply()
            return false
        }

        return isLocked
    }

    private fun showOverlay() {
        if (isOverlayShowing) return

        try {
            isOverlayShowing = true
            val intent = Intent(this, OverlayLockActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            startActivity(intent)
            Log.d(TAG, "オーバーレイロック画面を表示")
        } catch (e: Exception) {
            isOverlayShowing = false
            Log.e(TAG, "オーバーレイの表示に失敗: ${e.message}")
        }
    }

    override fun onInterrupt() {
        Log.d(TAG, "アクセシビリティサービスが中断されました")
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            unregisterReceiver(unlockReceiver)
        } catch (e: Exception) {
            // 登録されていない場合は無視
        }
        Log.d(TAG, "アクセシビリティサービスが停止されました")
    }
}
