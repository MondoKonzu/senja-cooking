package com.mondokonzu.senja

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hands recipe files opened with "Open with" (ACTION_VIEW) or sent with
 * "Share" (ACTION_SEND) to Flutter, as bytes. See lib/data/incoming_files.dart.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    /** The file the app was launched with, until Flutter asks for it. */
    private var pending: Uri? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pending = fileIn(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeInitialFile" -> {
                        val uri = pending
                        pending = null
                        if (uri == null) result.success(null) else read(uri) { result.success(it) }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val uri = fileIn(intent) ?: return
        read(uri) { bytes -> if (bytes != null) channel?.invokeMethod("onFile", bytes) }
    }

    private fun fileIn(intent: Intent?): Uri? = when (intent?.action) {
        Intent.ACTION_VIEW -> intent.data
        Intent.ACTION_SEND ->
            if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
        else -> null
    }

    /** Reads off the main thread (zips with photos can be large). */
    private fun read(uri: Uri, done: (ByteArray?) -> Unit) {
        val main = Handler(Looper.getMainLooper())
        Thread {
            val bytes = try {
                contentResolver.openInputStream(uri)?.use { it.readBytes() }
            } catch (e: Exception) {
                null
            }
            main.post { done(bytes) }
        }.start()
    }

    companion object {
        private const val CHANNEL = "senja/incoming_files"
    }
}
