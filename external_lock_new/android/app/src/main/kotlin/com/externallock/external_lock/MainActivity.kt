package com.externallock.external_lock

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val channel = "com.externallock.app/lock"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences("ExternalLockPrefs", MODE_PRIVATE)
                val dpm = getSystemService(DEVICE_POLICY_SERVICE) as DevicePolicyManager
                val adminComponent = ComponentName(this, ExternalLockAdminReceiver::class.java)

                when (call.method) {
                    "enableLock" -> {
                        prefs.edit().putBoolean("isLocked", true).apply()
                        result.success(true)
                    }
                    "disableLock" -> {
                        prefs.edit().putBoolean("isLocked", false).apply()
                        result.success(true)
                    }
                    "getLockStatus" -> {
                        result.success(prefs.getBoolean("isLocked", false))
                    }
                    "checkPermissions" -> {
                        val hasOverlay = Settings.canDrawOverlays(this)
                        val hasAccessibility = isAccessibilityEnabled()
                        val hasDeviceAdmin = dpm.isAdminActive(adminComponent)
                        result.success(mapOf(
                            "hasOverlayPermission" to hasOverlay,
                            "hasAccessibilityPermission" to hasAccessibility,
                            "hasDeviceAdminPermission" to hasDeviceAdmin,
                            "hasFamilyControlsPermission" to false
                        ))
                    }
                    "requestDeviceAdmin" -> {
                        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                            putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, adminComponent)
                            putExtra(
                                DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                                "ExternalLockがロック時に画面をロックするために必要です"
                            )
                        }
                        startActivity(intent)
                        result.success(null)
                    }
                    "requestOverlayPermission" -> {
                        startActivity(Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:$packageName")
                        ))
                        result.success(null)
                    }
                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isAccessibilityEnabled(): Boolean {
        val service = "$packageName/${AppMonitorService::class.java.canonicalName}"
        val enabled = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        return enabled.contains(service)
    }
}
