package com.externallock

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * BootReceiver
 * デバイス再起動後にロックサービスを再開始する
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == "android.intent.action.QUICKBOOT_POWERON"
        ) {
            val prefs = context.getSharedPreferences("external_lock", Context.MODE_PRIVATE)
            val isLocked = prefs.getBoolean("is_locked", false)
            val expiresAt = prefs.getLong("expires_at", 0L)

            // 期限が有効かつロック中の場合のみ再開始
            if (isLocked && expiresAt > System.currentTimeMillis()) {
                val serviceIntent = Intent(context, LockAccessibilityService::class.java)
                context.startService(serviceIntent)
            } else {
                // 期限切れの場合はロックをクリア
                prefs.edit().putBoolean("is_locked", false).apply()
            }
        }
    }
}
