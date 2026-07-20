package com.smartpesa.smartpesa

import android.util.Log
import io.flutter.plugin.common.EventChannel

/**
 * Singleton bridge allowing the NotificationListenerService to push
 * notification data into the Flutter EventChannel stream.
 *
 * The EventChannel sink is set when Flutter attaches (in MainActivity),
 * and cleared when Flutter detaches. If the sink is null (app killed),
 * notifications are queued in MpesaNotificationListenerService.
 */
object NotificationBridge {
    private var eventSink: EventChannel.EventSink? = null

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    /**
     * Attempt to send a notification to Flutter.
     * Returns true if the sink was available and data was sent.
     */
    fun sendNotification(data: Map<String, String>): Boolean {
        val sink = eventSink ?: return false
        return try {
            sink.success(data)
            true
        } catch (e: Exception) {
            Log.e("NotificationBridge", "Error sending to Flutter", e)
            false
        }
    }
}
