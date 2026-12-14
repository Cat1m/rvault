package dev.rvault.app

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock

class SensitiveClipboard(private val activity: Activity) {
    private val manager by lazy {
        activity.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    }
    private val handler = Handler(Looper.getMainLooper())
    private val timer = Runnable { clearIfDue() }
    private var copied: String? = null
    private var dueAt = 0L

    fun copy(text: String, clearAfterSeconds: Int) {
        val clip = ClipData.newPlainText("rvault", text)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            clip.description.extras = PersistableBundle().apply {
                putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
            }
        }
        manager.setPrimaryClip(clip)
        copied = text
        dueAt = SystemClock.elapsedRealtime() + clearAfterSeconds * 1000L
        handler.removeCallbacks(timer)
        handler.postDelayed(timer, clearAfterSeconds * 1000L)
    }

    fun clearIfDue() {
        val secret = copied ?: return
        if (SystemClock.elapsedRealtime() < dueAt) return
        // Android 10+ hides the clipboard from unfocused apps: try again when focus returns.
        if (!activity.hasWindowFocus()) return
        copied = null
        if (manager.primaryClip?.getItemAt(0)?.text?.toString() != secret) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.clearPrimaryClip()
        } else {
            manager.setPrimaryClip(ClipData.newPlainText("", ""))
        }
    }
}
