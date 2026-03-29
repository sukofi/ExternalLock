package com.externallock.external_lock

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent

class ExternalLockAdminReceiver : DeviceAdminReceiver() {
    override fun onEnabled(context: Context, intent: Intent) {}
    override fun onDisabled(context: Context, intent: Intent) {}
}
