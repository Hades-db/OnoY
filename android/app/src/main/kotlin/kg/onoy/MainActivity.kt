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
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import kotlin.concurrent.thread

// FlutterFragmentActivity нужен для окна биометрии (local_auth).
class MainActivity : FlutterFragmentActivity() {
    /// Файл ждёт, пока пользователь выберет папку в системном окне.
    private var pendingSave: Pair<ByteArray, MethodChannel.Result>? = null
    private var pendingOpen: MethodChannel.Result? = null

    private val savePdf =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/pdf"), ::onSaveTo)

    private val saveBackup =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/octet-stream"), ::onSaveTo)

    private val openFile =
        registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            val result = pendingOpen ?: return@registerForActivityResult
            pendingOpen = null
            if (uri == null) {
                result.success(null)
                return@registerForActivityResult
            }
            inBackground(result, "open_failed") {
                contentResolver.openInputStream(uri)!!.use { it.readAtMost(MAX_FILE_SIZE) }
            }
        }

    private fun onSaveTo(uri: Uri?) {
        val (bytes, result) = pendingSave ?: return
        pendingSave = null
        if (uri == null) {
            result.success(false)
            return
        }
        inBackground(result, "save_failed") {
            // "wt": без обрезки от более длинного старого файла остался бы хвост.
            contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
            true
        }
    }

    /// Файл может лежать в облаке, поэтому в главном потоке его не трогаем.
    private fun inBackground(result: MethodChannel.Result, errorCode: String, action: () -> Any) {
        thread {
            try {
                val value = action()
                runOnUiThread { result.success(value) }
            } catch (error: Exception) {
                runOnUiThread { result.error(errorCode, error.message, null) }
            }
        }
    }

    private fun InputStream.readAtMost(limit: Int): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val count = read(buffer)
            if (count < 0) return output.toByteArray()
            output.write(buffer, 0, count)
            if (output.size() > limit) throw IOException("файл слишком большой")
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
                val isFree = pendingSave == null && pendingOpen == null
                when {
                    !isFree -> result.error("busy", "Другой файл ещё не выбран", null)
                    call.method == "savePdf" || call.method == "saveBackup" -> {
                        pendingSave = call.argument<ByteArray>("bytes")!! to result
                        val launcher = if (call.method == "savePdf") savePdf else saveBackup
                        launcher.launch(call.argument<String>("name")!!)
                    }
                    call.method == "open" -> {
                        pendingOpen = result
                        openFile.launch(arrayOf("*/*"))
                    }
                    else -> result.notImplemented()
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

    private companion object {
        /// Копия занимает килобайты: больше бывает, только если выбран чужой файл.
        const val MAX_FILE_SIZE = 20 * 1024 * 1024
    }
}
