package com.example.annex

import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val SYSTEM_CHANNEL = "com.example.annex/system"
    }

    private var jmrtdNfcBridge: JmrtdNfcBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val jmrtdChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            JmrtdNfcBridge.CHANNEL_NAME,
        )
        jmrtdNfcBridge = JmrtdNfcBridge(this, jmrtdChannel).also {
            jmrtdChannel.setMethodCallHandler(it)
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SYSTEM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openNfcSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_NFC_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("NFC_SETTINGS_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        jmrtdNfcBridge?.onHostResume()
    }

    override fun onPause() {
        jmrtdNfcBridge?.onHostPause()
        super.onPause()
    }

    override fun onDestroy() {
        jmrtdNfcBridge?.dispose()
        jmrtdNfcBridge = null
        super.onDestroy()
    }
}
