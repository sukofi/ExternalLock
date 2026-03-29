package com.externallock

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.externallock.app/lock"
        private const val NOTIFICATION_CHANNEL_ID = "external_lock_default"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enableLock" -> {
                        val durationMinutes = call.argument<Int>("durationMinutes") ?: 60
                        val success = enableLock(durationMinutes)
                        result.success(success)
                    }
                    "disableLock" -> {
                        val success = disableLock()
                        result.success(success)
                    }
                    "checkPermissions" -> {
                        val permissions = checkPermissions()
                        result.success(permissions)
                    }
                    "requestOverlayPermission" -> {
                        requestOverlayPermission()
                        result.success(null)
                    }
                    "openAccessibilitySettings" -> {
                        openAccessibilitySettings()
                        result.success(null)
                    }
                    "getLockStatus" -> {
                        val isLocked = getLockStatus()
                        result.success(isLocked)
                    }
                    "requestFamilyControlsAuthorization" -> {
                        // iOS専用 - Androidでは常にfalseを返す
                        result.success(false)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun enableLock(durationMinutes: Int): Boolean {
        return try {
            val prefs = getSharedPreferences("external_lock", Context.MODE_PRIVATE)
            val expiresAt = System.currentTimeMillis() + (durationMinutes * 60 * 1000L)
            prefs.edit()
                .putBoolean("is_locked", true)
                .putLong("expires_at", expiresAt)
                .apply()

            // アクセシビリティサービスを開始
            val serviceIntent = Intent(this, LockAccessibilityService::class.java)
            startService(serviceIntent)

            true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    private fun disableLock(): Boolean {
        return try {
            val prefs = getSharedPreferences("external_lock", Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean("is_locked", false)
                .remove("expires_at")
                .apply()

            // OverlayLockActivity を終了させる
            val broadcastIntent = Intent("com.externallock.UNLOCK")
            sendBroadcast(broadcastIntent)

            true
        } catch (e: Exception) {
            e.printStackTrace()
            false
        }
    }

    private fun checkPermissions(): Map<String, Boolean> {
        val hasOverlay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }

        val hasAccessibility = isAccessibilityServiceEnabled()

        return mapOf(
            "hasOverlayPermission" to hasOverlay,
            "hasAccessibilityPermission" to hasAccessibility,
            "hasFamilyControlsPermission" to false // iOS専用
        )
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val serviceName = "${packageName}/${LockAccessibilityService::class.java.canonicalName}"
        val accessibilityEnabled = try {
            Settings.Secure.getInt(
                contentResolver,
                Settings.Secure.ACCESSIBILITY_ENABLED
            )
        } catch (e: Settings.SettingNotFoundException) {
            return false
        }

        if (accessibilityEnabled == 1) {
            val enabledServices = Settings.Secure.getString(
                contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false

            return enabledServices.split(":").any { it.equals(serviceName, ignoreCase = true) }
        }
        return false
    }

    private fun requestOverlayPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            if (!Settings.canDrawOverlays(this)) {
                val intent = Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:$packageName")
                )
                startActivityForResult(intent, 1001)
            }
        }
    }

    private fun openAccessibilitySettings() {
        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
        startActivity(intent)
    }

    private fun getLockStatus(): Boolean {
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

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                getString(R.string.notification_channel_name),
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = getString(R.string.notification_channel_description)
            }
            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager.createNotificationChannel(channel)
        }
    }
}
