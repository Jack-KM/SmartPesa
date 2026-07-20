import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for the platform channel bridge singleton.
final notificationCaptureChannelProvider = Provider<NotificationCaptureChannel>(
  (_) => NotificationCaptureChannel(),
);

/// Platform channel bridge for the Android NotificationListenerService.
///
/// Provides:
/// - A stream of incoming M-Pesa notification texts
/// - Methods to check/request notification listener permission
/// - Draining of queued notifications (received while app was killed)
class NotificationCaptureChannel {
  static const _methodChannel = MethodChannel(
    'com.smartpesa.smartpesa/notification_capture',
  );
  static const _eventChannel = EventChannel(
    'com.smartpesa.smartpesa/notification_stream',
  );

  /// Stream of M-Pesa notification data maps from the native listener.
  /// Each map contains: { "text": String, "package": String, "timestamp": String }
  Stream<Map<String, String>> get notificationStream {
    return _eventChannel.receiveBroadcastStream().map((event) {
      return Map<String, String>.from(event as Map);
    });
  }

  /// Whether the user has granted Notification Access to SmartPesa.
  Future<bool> isNotificationListenerEnabled() async {
    final result = await _methodChannel.invokeMethod<bool>(
      'isNotificationListenerEnabled',
    );
    return result ?? false;
  }

  /// Opens the system Notification Access settings screen.
  /// The user must manually toggle SmartPesa on.
  Future<void> openNotificationListenerSettings() async {
    await _methodChannel.invokeMethod('openNotificationListenerSettings');
  }

  /// Drains any notifications that arrived while the Flutter engine
  /// was not running (app killed). Returns a list of notification maps.
  Future<List<Map<String, String>>> drainPendingNotifications() async {
    final result = await _methodChannel.invokeMethod<List>(
      'drainPendingNotifications',
    );
    if (result == null) return [];
    return result
        .map((e) => Map<String, String>.from(e as Map))
        .toList();
  }
}
