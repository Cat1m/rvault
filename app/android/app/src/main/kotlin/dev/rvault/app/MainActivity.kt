package dev.rvault.app

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class NativeException(val code: String, message: String? = null) : Exception(message ?: code)

fun MethodChannel.Result.fail(e: Exception) =
    error((e as? NativeException)?.code ?: "unknown", e.message, null)

// BiometricPrompt requires a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    private val documents = SafDocuments(this)
    private val biometrics = BiometricVault(this)
    private val clipboard = SensitiveClipboard(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) clipboard.clearIfDue()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rvault/native")
            .setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "app.dataDir" -> result.success(filesDir.absolutePath)
                "saf.pick" -> documents.pick(result)
                "saf.create" -> documents.create(call.argument("name")!!, result)
                "saf.read" -> documents.read(call.argument("uri")!!, result)
                "saf.write" -> documents.write(call.argument("uri")!!, call.argument("bytes")!!, result)
                "bio.status" -> result.success(biometrics.status())
                "bio.hasKey" -> result.success(biometrics.hasKey())
                "bio.save" -> biometrics.save(call.argument("secret")!!, call.argument("title")!!, call.argument("cancel")!!, result)
                "bio.load" -> biometrics.load(call.argument("title")!!, call.argument("cancel")!!, result)
                "bio.clear" -> {
                    biometrics.clear()
                    result.success(null)
                }
                "clip.copy" -> {
                    clipboard.copy(call.argument("text")!!, call.argument("clearAfterSeconds")!!)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.fail(e)
        }
    }
}
