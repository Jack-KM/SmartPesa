package com.smartpesa.smartpesa

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

/**
 * Listens for M-Pesa notifications and forwards their text content
 * to Flutter for parsing and auto-saving.
 *
 * Targets two notification sources:
 * 1. M-Pesa app (package: com.safaricom.mpesa)
 * 2. SMS notifications from "MPESA" sender (Android Messages, Samsung, etc.)
 */
class MpesaNotificationListenerService : NotificationListenerService() {

    companion object {
        const val TAG = "MpesaNLS"

        // Package name of the Safaricom M-Pesa app
        const val MPESA_APP_PACKAGE = "com.safaricom.mpesa"

        // Known SMS app packages
        val SMS_PACKAGES = setOf(
            "com.google.android.apps.messaging",  // Google Messages
            "com.android.mms",                     // Stock Android SMS
            "com.samsung.android.messaging",       // Samsung Messages
            "com.sonyericsson.conversations",      // Sony Messages
        )

        // Queue for notifications received when Flutter engine isn't ready
        private val pendingQueue = mutableListOf<Map<String, String>>()

        @Synchronized
        fun drainPendingQueue(): List<Map<String, String>> {
            val copy = pendingQueue.toList()
            pendingQueue.clear()
            return copy
        }

        @Synchronized
        private fun enqueue(data: Map<String, String>) {
            pendingQueue.add(data)
            // Cap queue size to prevent unbounded memory use
            if (pendingQueue.size > 50) pendingQueue.removeAt(0)
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        sbn ?: return

        val packageName = sbn.packageName
        val notification = sbn.notification ?: return

        // Extract notification text
        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString() ?: ""

        // Use bigText if available (contains full M-Pesa message), fall back to text
        val messageBody = bigText.ifBlank { text }
        if (messageBody.isBlank()) return

        // --- Filter: only M-Pesa related notifications ---

        val isMpesaApp = packageName == MPESA_APP_PACKAGE
        val isSmsWithMpesa = SMS_PACKAGES.contains(packageName) &&
                (title.contains("MPESA", ignoreCase = true) ||
                 title.contains("M-PESA", ignoreCase = true) ||
                 title.contains("Safaricom", ignoreCase = true) ||
                 (messageBody.contains("confirmed", ignoreCase = true) &&
                  messageBody.contains("Ksh", ignoreCase = true)))

        if (!isMpesaApp && !isSmsWithMpesa) return

        Log.d(TAG, "M-Pesa notification intercepted from $packageName")

        // For SMS notifications, title is typically "MPESA" and text is the message
        // For M-Pesa app, combine title and body
        val fullText = if (isSmsWithMpesa) messageBody else "$title $messageBody"

        val notificationData = mapOf(
            "text" to fullText,
            "package" to packageName,
            "timestamp" to sbn.postTime.toString()
        )

        // Try to send via the EventChannel sink; if Flutter engine isn't running, queue it
        val sent = NotificationBridge.sendNotification(notificationData)
        if (!sent) {
            Log.d(TAG, "Flutter engine not ready, queuing notification")
            enqueue(notificationData)
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        // Not needed for our use case
    }
}
