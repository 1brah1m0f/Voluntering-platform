package com.openlyapply.app

import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** What the Dart side can't do by itself; lib/data/phone.dart is the other end. */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "openly").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "watch" -> {
                        NewOpenings.watch(applicationContext, call.arguments as Map<*, *>?)
                        result.success(null)
                    }
                    // The notification that opened the app, once.
                    "opening" -> {
                        result.success(intent?.getStringExtra(NewOpenings.OPENING))
                        intent?.removeExtra(NewOpenings.OPENING)
                    }
                    "documentsChanged" -> {
                        contentResolver.notifyChange(DocumentsContract.buildRootsUri(DocumentsFolder.AUTHORITY), null)
                        result.success(null)
                    }
                    "view" -> result.success(view(call.arguments as String))
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra(NewOpenings.OPENING)?.let { channel?.invokeMethod("open", it) }
    }

    /** Opens one of the person's documents in the app made for it; false when there is none. */
    private fun view(name: String): Boolean {
        val uri = DocumentsContract.buildDocumentUri(DocumentsFolder.AUTHORITY, DocumentsFolder.idOf(name))
        val open = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, DocumentsFolder.typeOf(name))
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            startActivity(open)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
