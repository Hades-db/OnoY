package kg.onoy

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.provider.Settings
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity нужен для окна биометрии (local_auth).
class MainActivity : FlutterFragmentActivity() {
    /// Файл ждёт, пока пользователь выберет папку в системном окне.
    private var pendingPdf: Pair<ByteArray, MethodChannel.Result>? = null

    private val savePdf =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/pdf")) { uri ->
            val (bytes, result) = pendingPdf ?: return@registerForActivityResult
            pendingPdf = null
            if (uri == null) {
                result.success(false)
                return@registerForActivityResult
            }
            try {
                contentResolver.openOutputStream(uri)!!.use { it.write(bytes) }
                result.success(true)
            } catch (error: Exception) {
                result.error("save_failed", error.message, null)
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Не показывать балансы в списке недавних приложений.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(false)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kg.onoy/clipboard")
            .setMethodCallHandler { call, result ->
                if (call.method == "copySensitive") {
                    copySensitive(call.arguments as String)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kg.onoy/files")
            .setMethodCallHandler { call, result ->
                if (call.method == "savePdf" && pendingPdf == null) {
                    pendingPdf = call.argument<ByteArray>("bytes")!! to result
                    savePdf.launch(call.argument<String>("name")!!)
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kg.onoy/settings")
            .setMethodCallHandler { call, result ->
                if (call.method == "openAppSettings") {
                    val uri = Uri.fromParts("package", packageName, null)
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, uri))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun copySensitive(text: String) {
        val clip = ClipData.newPlainText("", text)
        clip.description.extras = PersistableBundle().apply {
            // ClipDescription.EXTRA_IS_SENSITIVE: сама константа есть только с API 33.
            putBoolean("android.content.extra.IS_SENSITIVE", true)
        }
        getSystemService(ClipboardManager::class.java).setPrimaryClip(clip)
    }
}
