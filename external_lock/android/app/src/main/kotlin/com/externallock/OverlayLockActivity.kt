package com.externallock

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.TextView
import android.widget.LinearLayout
import android.view.Gravity
import android.graphics.Color
import android.view.KeyEvent

/**
 * OverlayLockActivity
 *
 * ロック中にフォアグラウンドアプリが検出された際に表示する
 * フルスクリーンオーバーレイアクティビティ。
 *
 * ユーザーはこの画面からExternalLockアプリのパスコード入力画面に遷移できる。
 * バックボタン・ホームボタンは無効化されてい（後者はSystemUIが処理するため完全な無効化は不可）。
 */
class OverlayLockActivity : Activity() {

    private val unlockReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == "com.externallock.UNLOCK") {
                finish()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // ロック画面上に表示する設定
        window.addFlags(
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_FULLSCREEN
        )

        // UIをコードで構築
        val layout = createUI()
        setContentView(layout)

        // ロック解除ブロードキャストの受信
        val filter = IntentFilter("com.externallock.UNLOCK")
        registerReceiver(unlockReceiver, filter)
    }

    private fun createUI(): View {
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#E60A0A14"))
            setPadding(48, 48, 48, 48)
        }

        // ロックアイコンのテキスト表現
        val lockIcon = TextView(this).apply {
            text = "🔒"
            textSize = 72f
            gravity = Gravity.CENTER
        }

        // タイトル
        val titleText = TextView(this).apply {
            text = "ロック中"
            textSize = 28f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 0)
        }

        // サブタイトル
        val subText = TextView(this).apply {
            text = "デジタルデトックス実行中です"
            textSize = 14f
            setTextColor(Color.parseColor("#99FFFFFF"))
            gravity = Gravity.CENTER
            setPadding(0, 8, 0, 0)
        }

        // 説明テキスト
        val descText = TextView(this).apply {
            text = "このアプリはロックされています。\nキーホルダーのパスコードが必要です。"
            textSize = 13f
            setTextColor(Color.parseColor("#66FFFFFF"))
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 48)
        }

        // 解除ボタン
        val unlockButton = Button(this).apply {
            text = "パスコードを入力して解除"
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#3949AB"))
            setPadding(32, 16, 32, 16)
            setOnClickListener {
                openExternalLockApp()
            }
        }

        // 残り時間の表示
        val remainingText = TextView(this).apply {
            val prefs = context.getSharedPreferences("external_lock", Context.MODE_PRIVATE)
            val expiresAt = prefs.getLong("expires_at", 0L)
            if (expiresAt > 0) {
                val remaining = expiresAt - System.currentTimeMillis()
                val hours = remaining / (1000 * 60 * 60)
                val minutes = (remaining % (1000 * 60 * 60)) / (1000 * 60)
                text = "残り: ${hours}時間${minutes}分"
            } else {
                text = ""
            }
            textSize = 13f
            setTextColor(Color.parseColor("#66FFFFFF"))
            gravity = Gravity.CENTER
            setPadding(0, 16, 0, 0)
        }

        container.addView(lockIcon)
        container.addView(titleText)
        container.addView(subText)
        container.addView(descText)
        container.addView(unlockButton)
        container.addView(remainingText)

        return container
    }

    private fun openExternalLockApp() {
        // ExternalLockアプリのメイン画面（解除画面）を開く
        val intent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            putExtra("open_unlock", true)
        }
        if (intent != null) {
            startActivity(intent)
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        // バックボタンを無効化
        if (keyCode == KeyEvent.KEYCODE_BACK) {
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onBackPressed() {
        // バックプレスを無視
    }

    override fun onPause() {
        super.onPause()
        // ロックがまだ有効な場合、アクティビティを前面に戻す
        val prefs = getSharedPreferences("external_lock", Context.MODE_PRIVATE)
        val isLocked = prefs.getBoolean("is_locked", false)
        if (isLocked) {
            // サービスが次のウィンドウ変更で再度オーバーレイを表示する
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            unregisterReceiver(unlockReceiver)
        } catch (e: Exception) {
            // 登録されていない場合は無視
        }
    }
}
