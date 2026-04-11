package com.externallock.external_lock

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Intent
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import android.widget.Toast

class AppMonitorService : AccessibilityService() {

    private lateinit var prefs: SharedPreferences
    private val handler = Handler(Looper.getMainLooper())
    private var lastBlockedPkg: String? = null
    private var lastBlockTime = 0L

    companion object {
        var instance: AppMonitorService? = null
        private const val OWN_PKG = "com.externallock.external_lock"
        private val HOME_LAUNCHERS = setOf(
            "com.android.launcher", "com.android.launcher2", "com.android.launcher3",
            "com.google.android.apps.nexuslauncher", "com.sec.android.app.launcher",
            "com.miui.home", "com.huawei.android.launcher", "com.oppo.launcher",
            "com.coloros.launcher", "com.vivo.launcher",
        )
        private val IGNORE = setOf(
            "com.android.systemui", "android",
            "com.google.android.inputmethod.latin",
            "com.samsung.android.inputmethod",
            // 電話機能は常にアクセス可能
            "com.android.dialer", "com.android.phone",
            "com.google.android.dialer",
            "com.samsung.android.dialer", "com.samsung.android.incallui",
            "com.sec.android.app.dialertab",
            "com.miui.phone", "com.huawei.calls",
            "com.oppo.dialer", "com.vivo.dialer",
        )
    }

    override fun onCreate() {
        super.onCreate()
        prefs = getSharedPreferences("ExternalLockPrefs", MODE_PRIVATE)
        instance = this
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        serviceInfo = AccessibilityServiceInfo().apply {
            eventTypes = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
            feedbackType = AccessibilityServiceInfo.FEEDBACK_GENERIC
            notificationTimeout = 50
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = event.packageName?.toString() ?: return
        val className = event.className?.toString() ?: ""

        // システムUIと無視リストはスキップ
        if (IGNORE.any { pkg.startsWith(it) }) return
        // Activity の切り替えのみ処理
        if (!className.contains("Activity")) return

        val isLocked = prefs.getBoolean("isLocked", false)
        if (!isLocked) return

        // ホーム・ExternalLock自身はブロックしない
        if (HOME_LAUNCHERS.any { pkg.startsWith(it) }) return
        if (pkg == OWN_PKG) return

        // 同じアプリの連続ブロックを500ms以内は無視（ループ防止）
        val now = System.currentTimeMillis()
        if (pkg == lastBlockedPkg && now - lastBlockTime < 500) return

        lastBlockedPkg = pkg
        lastBlockTime = now

        // ホームに強制送還
        performGlobalAction(GLOBAL_ACTION_HOME)

        // トースト表示
        handler.post {
            Toast.makeText(
                applicationContext,
                "🔒 このアプリはExternalLockでブロックされています",
                Toast.LENGTH_SHORT
            ).show()
        }
    }

    override fun onInterrupt() {}
    override fun onDestroy() { instance = null; super.onDestroy() }
}
