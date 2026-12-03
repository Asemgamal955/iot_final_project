package com.example.smart_garage_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.media.RingtoneManager
import android.media.Ringtone

class MainActivity : FlutterActivity() {
    private var alertRingtone: Ringtone? = null
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "smart_garage/alerts")
            .setMethodCallHandler { call, result ->
                if (call.method == "playGasAlert") {
                    try {
                        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        alertRingtone?.stop()
                        if (uri != null) {
                            alertRingtone = RingtoneManager.getRingtone(applicationContext, uri)
                            alertRingtone?.play()
                        }
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("alert_sound_failed", "Unable to play the alert sound", null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
