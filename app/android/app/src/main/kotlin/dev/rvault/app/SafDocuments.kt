package dev.rvault.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.MethodChannel
import java.io.FileNotFoundException
import java.io.IOException
import java.util.concurrent.Executors

class SafDocuments(private val activity: FlutterFragmentActivity) {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null

    private val launcher =
        activity.registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
            val result = pending ?: return@registerForActivityResult
            pending = null
            val uri = it.data?.data
            if (it.resultCode != Activity.RESULT_OK || uri == null) {
                result.success(null)
            } else {
                background(result) { keep(uri) }
            }
        }

    fun pick(result: MethodChannel.Result) =
        launch(Intent(Intent.ACTION_OPEN_DOCUMENT), result)

    fun create(name: String, result: MethodChannel.Result) =
        launch(Intent(Intent.ACTION_CREATE_DOCUMENT).putExtra(Intent.EXTRA_TITLE, name), result)

    fun read(uri: String, result: MethodChannel.Result) = background(result) {
        val stream = activity.contentResolver.openInputStream(Uri.parse(uri))
            ?: throw IOException("the provider returned no data")
        stream.use { it.readBytes() }
    }

    fun write(uri: String, bytes: ByteArray, result: MethodChannel.Result) = background(result) {
        // "w" alone does not truncate on some providers.
        val stream = activity.contentResolver.openOutputStream(Uri.parse(uri), "wt")
            ?: throw IOException("the provider refused to open the file")
        stream.use { it.write(bytes) }
        null
    }

    private fun launch(intent: Intent, result: MethodChannel.Result) {
        if (pending != null) throw NativeException("busy", "a file picker is already open")
        intent.addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/octet-stream")
            .addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        // Providers report unknown extensions with varying MIME types; do not filter when opening.
        if (intent.action == Intent.ACTION_OPEN_DOCUMENT) intent.type = "*/*"
        pending = result
        launcher.launch(intent)
    }

    private fun keep(uri: Uri): Map<String, String> {
        activity.contentResolver.takePersistableUriPermission(
            uri,
            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
        )
        val name = activity.contentResolver
            .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
        return mapOf("uri" to uri.toString(), "name" to (name ?: uri.lastPathSegment.orEmpty()))
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                val code = when (e) {
                    is SecurityException -> "permissionLost"
                    is FileNotFoundException -> "notFound"
                    else -> "io"
                }
                main.post { result.error(code, e.message, null) }
            }
        }
    }
}
