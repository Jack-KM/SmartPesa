package com.smartpesa.smartpesa

import android.content.ComponentName
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        const val METHOD_CHANNEL = "com.smartpesa.smartpesa/notification_capture"
        const val EVENT_CHANNEL  = "com.smartpesa.smartpesa/notification_stream"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── MethodChannel: permission checks & control ──
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isNotificationListenerEnabled" -> {
                        result.success(isNotificationListenerEnabled())
                    }
                    "openNotificationListenerSettings" -> {
                        openNotificationListenerSettings()
                        result.success(null)
                    }
                    "drainPendingNotifications" -> {
                        val pending = MpesaNotificationListenerService.drainPendingQueue()
                        result.success(pending)
                    }
                    else -> result.notImplemented()
                }
            }

        // ── EventChannel: real-time notification stream ──
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NotificationBridge.setEventSink(events)
                }
                override fun onCancel(arguments: Any?) {
                    NotificationBridge.setEventSink(null)
                }
            })
    }

    override fun onDestroy() {
        NotificationBridge.setEventSink(null)
        super.onDestroy()
    }

    /**
     * Checks whether our NotificationListenerService is enabled in Android settings.
     */
    private fun isNotificationListenerEnabled(): Boolean {
        val cn = ComponentName(this, MpesaNotificationListenerService::class.java)
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        return flat?.contains(cn.flattenToString()) == true
    }

    /**
     * Opens the system Notification Access settings screen.
     */
    private fun openNotificationListenerSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            android.content.Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        } else {
            android.content.Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
        }
        startActivity(intent)
    }
}
