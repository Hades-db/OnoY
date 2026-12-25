package kg.onoy

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.provider.DocumentsContract
import android.provider.Settings
import android.view.WindowManager
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.io.InputStream
import kotlin.concurrent.thread

// FlutterFragmentActivity нужен для окна биометрии (local_auth).
class MainActivity : FlutterFragmentActivity() {
    /// Файл ждёт, пока пользователь выберет папку в системном окне. Лежит на
    /// диске: за это время Android может закрыть приложение.
    private val saveFile get() = File(cacheDir, "pending_save")
    private var pendingSave: MethodChannel.Result? = null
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
        val pending = pendingSave
        pendingSave = null
        if (uri == null) {
            saveFile.delete()
            pending?.success(false)
            return
        }
        if (pending != null) {
            inBackground(pending, "save_failed") {
                writeTo(uri)
                true
            }
            return
        }
        // Пока окно было открыто, Android закрыл приложение: экран, который ждал
        // ответа, пропал, поэтому о результате говорит система.
        thread {
            val message = try {
                writeTo(uri)
                "Файл OnoY сохранён"
            } catch (error: Exception) {
                "Файл OnoY не сохранён. Попробуйте ещё раз"
            }
            runOnUiThread { Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show() }
        }
    }

    private fun writeTo(uri: Uri) {
        try {
            val bytes = saveFile.readBytes()
            // "wt": без обрезки от более длинного старого файла остался бы хвост.
            contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
        } catch (error: Exception) {
            deleteIfEmpty(uri)
            throw error
        } finally {
            saveFile.delete()
        }
    }

    /// Пустой файл легко принять за готовую копию.
    private fun deleteIfEmpty(uri: Uri) {
        try {
            val size = contentResolver.openFileDescriptor(uri, "r")?.use { it.statSize }
            if (size == 0L) DocumentsContract.deleteDocument(contentResolver, uri)
        } catch (_: Exception) {
            // Не всякое хранилище умеет удалять, об ошибке человек уже узнает.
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

    // До Android 13 снимок для списка недавних скрывает только этот флаг. Он
    // запрещает и обычные снимки экрана, поэтому нужен лишь при уходе.
    override fun onPause() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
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
                        try {
                            saveFile.writeBytes(call.argument<ByteArray>("bytes")!!)
                            pendingSave = result
                            val launcher = if (call.method == "savePdf") savePdf else saveBackup
                            launcher.launch(call.argument<String>("name")!!)
                        } catch (error: Exception) {
                            pendingSave = null
                            saveFile.delete()
                            result.error("save_failed", error.message, null)
                        }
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
