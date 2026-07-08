import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Provider for the notification service singleton
final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Service for showing local notifications when transactions are saved
class NotificationService {
  static FlutterLocalNotificationsPlugin? _notifications;
  static bool _initialized = false;

  static FlutterLocalNotificationsPlugin get _notificationPlugin {
    _notifications ??= FlutterLocalNotificationsPlugin();
    return _notifications!;
  }

  /// Initialize the notification system (call once at app start)
  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _notificationPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTap,
    );

    // Create Android notification channel
    const channel = AndroidNotificationChannel(
      'transaction_saves',
      'Transaction Notifications',
      description: 'Notifications when transactions are saved',
      importance: Importance.high,
    );

    await _notificationPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    _initialized = true;
  }

  /// Request notification permission (Android 13+)
  /// Returns true if granted, false if denied
  Future<bool> requestPermission() async {
    final android = _notificationPlugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (android == null) return true; // Not Android, assume granted

    // Check if already granted
    final granted = await android.areNotificationsEnabled();
    if (granted ?? true) return true;

    // Request permission
    final result = await android.requestNotificationsPermission();
    return result ?? false;
  }

  /// Show notification for a saved transaction
  ///
  /// [type] - budget category (Income, Expense, Transfer, etc.)
  /// [amount] - transaction amount
  /// [counterparty] - recipient/sender name (optional)
  Future<void> showTransactionSaved({
    required String type,
    required double amount,
    String? counterparty,
  }) async {
    // Initialize if not already done
    if (!_initialized) {
      await initialize();
    }

    // Request permission on first use (Android 13+)
    final hasPermission = await requestPermission();
    if (!hasPermission) {
      // Permission denied, silently skip notification
      return;
    }

    // Format notification content
    final amountStr = 'KES ${amount.toStringAsFixed(2)}';
    final title = '$type saved: $amountStr';
    final body = counterparty != null && counterparty.isNotEmpty
        ? counterparty
        : 'Transaction saved successfully';

    // Show notification
    await _notificationPlugin.show(
      DateTime.now().millisecondsSinceEpoch % 100000, // Unique ID
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'transaction_saves',
          'Transaction Notifications',
          channelDescription: 'Notifications when transactions are saved',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
    );
  }

  /// Handle notification tap (opens app)
  static void _onNotificationTap(NotificationResponse response) {
    // For now, just opens the app
    // TODO: Navigate to transaction detail view when routing is set up
  }
}
