package com.example.digital_memory

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.StatFs
import android.system.Os
import android.system.OsConstants
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.security.MessageDigest
import java.util.concurrent.Executors

class MainActivity: FlutterFragmentActivity() {
    private val exportRequest = 0x4E42
    private val backupWorker = Executors.newSingleThreadExecutor()
    private var pendingBackup: MethodChannel.Result? = null
    private var backupSource: File? = null
    private var backupSize: Long = 0
    private var backupDigest: String = ""

    private val captureGuard = CaptureProtectionGuard()
    private var captureChannel: MethodChannel? = null

    private fun applyWindowFlagSecure(secure: Boolean) {
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Fail-closed: enable FLAG_SECURE on startup; Flutter's CaptureProtectionService
        // clears it only after confirming a safe foreground state with no sensitive scopes.
        applyWindowFlagSecure(captureGuard.isSecure)
    }

    override fun onResume() {
        super.onResume()
        applyWindowFlagSecure(captureGuard.onResume())
    }

    override fun onPause() {
        applyWindowFlagSecure(captureGuard.onPause())
        super.onPause()
    }

    override fun onStop() {
        applyWindowFlagSecure(captureGuard.onStop())
        super.onStop()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        val shouldSecure = captureGuard.onWindowFocusChanged(hasFocus)
        applyWindowFlagSecure(shouldSecure)
        if (hasFocus) {
            captureChannel?.invokeMethod(
                "onWindowFocusGained",
                mapOf("generation" to captureGuard.lifecycleGeneration),
            )
        }
        super.onWindowFocusChanged(hasFocus)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noteable/privacy_capture")
        captureChannel!!.setMethodCallHandler { call, result ->
                if (call.method == "setCaptureProtection") {
                    val requestedSecure = call.argument<Boolean>("secure") ?: true
                    val epoch = call.argument<Number>("epoch")?.toLong()
                    val generation = call.argument<Number>("generation")?.toLong()
                    runOnUiThread {
                        val effectiveSecure = captureGuard.applyRequest(requestedSecure, epoch, generation)
                        applyWindowFlagSecure(effectiveSecure)
                        result.success(effectiveSecure)
                    }
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noteable/backup_io")
            .setMethodCallHandler { call, result ->
                if (call.method == "syncDirectory" || call.method == "availableBytes") {
                    backupWorker.execute {
                    try {
                        val directory = File(call.argument<String>("path") ?: throw IOException()).canonicalFile
                        val root = File(applicationInfo.dataDir, "app_flutter").canonicalFile
                        if (!directory.isDirectory || (directory != root && !directory.path.startsWith(root.path + File.separator))) { throw IOException() }
                        if (call.method == "availableBytes") {
                            val available = StatFs(directory.path).availableBytes
                            runOnUiThread { result.success(available) }
                        }
                        else {
                            val fd = Os.open(directory.path, OsConstants.O_RDONLY, 0)
                            try {
                                if (!OsConstants.S_ISDIR(Os.fstat(fd).st_mode)) { throw IOException() }
                                Os.fsync(fd)
                            } finally { Os.close(fd) }
                            runOnUiThread { result.success(null) }
                        }
                    } catch (_: Exception) {
                        runOnUiThread { result.error("durability_unavailable", "Workspace storage durability check failed.", null) }
                    }
                    }
                    return@setMethodCallHandler
                }
                if (call.method != "saveEncryptedBackup") { result.notImplemented(); return@setMethodCallHandler }
                if (pendingBackup != null) { result.error("busy", "A backup save is already active.", null); return@setMethodCallHandler }
                try {
                    val path = call.argument<String>("sourcePath") ?: throw IOException()
                    val source = File(path).canonicalFile
                    val root = File(applicationInfo.dataDir, "app_flutter/backup-output").canonicalFile
                    val size = call.argument<Number>("expectedSize")?.toLong() ?: throw IOException()
                    val digest = call.argument<String>("expectedSha256") ?: throw IOException()
                    if (source.parentFile != root || !source.isFile || size <= 0 || size > 67112960 || source.length() != size ||
                        !source.name.matches(Regex("[0-9a-f-]{36}\\.part\\.nblbackup")) || !digest.matches(Regex("[0-9a-f]{64}"))) { throw IOException() }
                    backupSource = source; backupSize = size; backupDigest = digest; pendingBackup = result
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/octet-stream"
                        putExtra(Intent.EXTRA_TITLE, call.argument<String>("fileName") ?: "noteable.nblbackup")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                    }
                    startActivityForResult(intent, exportRequest)
                } catch (_: Exception) {
                    pendingBackup = null; backupSource = null
                    result.error("save_unavailable", "Backup destination is unavailable. Encrypted source retained.", null)
                }
            }
    }

    @Deprecated("Android activity result API used by Flutter embedding plugins")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != exportRequest) { super.onActivityResult(requestCode, resultCode, data); return }
        val result = pendingBackup ?: return
        val uri: Uri? = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pendingBackup = null; backupSource = null; result.success(null); return
        }
        val source = backupSource
        val expectedSize = backupSize
        val expectedHash = backupDigest
        backupWorker.execute {
            try {
                if (source == null) { throw IOException() }
                val actualSource = source.inputStream().use { hashBounded(it, expectedSize) }
                if (actualSource != expectedHash) { throw IOException() }
                val output = contentResolver.openOutputStream(uri, "wt") ?: throw IOException()
                output.use { destination ->
                    source.inputStream().use { input -> input.copyTo(destination, 65536) }
                    destination.flush()
                }
                val input = contentResolver.openInputStream(uri) ?: throw IOException()
                val destinationHash = input.use { hashBounded(it, expectedSize) }
                if (destinationHash != expectedHash) { throw IOException() }
                runOnUiThread {
                    pendingBackup = null; backupSource = null
                    result.success(uri.toString())
                }
            } catch (_: Exception) {
                runOnUiThread {
                    pendingBackup = null; backupSource = null
                    result.error("save_unverified", "Destination verification failed. Encrypted source retained.", null)
                }
            }
        }
    }

    private fun hashBounded(input: java.io.InputStream, expectedSize: Long): String {
        val hash = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(65536)
        var total = 0L
        while (true) {
            val count = input.read(buffer)
            if (count < 0) break
            total += count
            if (total > expectedSize) throw IOException()
            hash.update(buffer, 0, count)
        }
        if (total != expectedSize) throw IOException()
        return hash.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
    }
}
