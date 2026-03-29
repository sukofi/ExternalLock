package com.externallock.external_lock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.IBinder
import android.view.Gravity
import android.view.MotionEvent
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat

class LockOverlayService : Service() {

    private var windowManager: WindowManager? = null
    private var overlayView: FrameLayout? = null

    companion object {
        const val CHANNEL_ID = "lock_overlay_channel"
        const val NOTIFICATION_ID = 1001
        var isRunning = false

        fun start(context: Context) {
            val intent = Intent(context, LockOverlayService::class.java)
            context.startForegroundService(intent)
        }

        fun stop(context: Context) {
            isRunning = false
            val intent = Intent(context, LockOverlayService::class.java)
            context.stopService(intent)
        }
    }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        isRunning = true
        startForeground(NOTIFICATION_ID, buildNotification())
        return START_STICKY
    }

    fun showOverlay() {
        if (overlayView != null) return

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            // タッチを完全に吸収（下のアプリを操作させない）
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
        }

        val frame = object : FrameLayout(this) {
            override fun onTouchEvent(event: MotionEvent): Boolean = true // タッチを消費
        }.apply {
            setBackgroundColor(Color.parseColor("#F00D0D1A"))
        }

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }

        val lockIcon = TextView(this).apply {
            text = "🔒"
            textSize = 64f
            gravity = Gravity.CENTER
        }

        val title = TextView(this).apply {
            text = "ExternalLock 実行中"
            setTextColor(Color.WHITE)
            textSize = 24f
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 12)
        }

        val subtitle = TextView(this).apply {
            text = "このアプリは使用制限中です\nデジタルデトックス中..."
            setTextColor(Color.parseColor("#99FFFFFF"))
            textSize = 16f
            gravity = Gravity.CENTER
            setLineSpacing(8f, 1f)
        }

        val hint = TextView(this).apply {
            text = "ExternalLock アプリでパスコードを入力して解除"
            setTextColor(Color.parseColor("#557986CB"))
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(32, 48, 32, 0)
        }

        container.addView(lockIcon)
        container.addView(title)
        container.addView(subtitle)
        container.addView(hint)

        frame.addView(container, FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.CENTER
        ))

        overlayView = frame
        windowManager?.addView(frame, params)
    }

    fun hideOverlay() {
        overlayView?.let {
            try {
                windowManager?.removeView(it)
            } catch (_: Exception) {}
            overlayView = null
        }
    }

    override fun onDestroy() {
        isRunning = false
        hideOverlay()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun buildNotification(): Notification {
        val openIntent = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("🔒 ExternalLock 実行中")
            .setContentText("デジタルデトックス中です。パスコードで解除できます。")
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build()
    }

    private fun createNotificationChannel() {
        val channel = NotificationChannel(
            CHANNEL_ID,
            "ExternalLock",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "ロック実行中の通知"
        }
        (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
            .createNotificationChannel(channel)
    }
}
