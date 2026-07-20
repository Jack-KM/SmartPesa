import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/core/services/mpesa_auto_capture_service.dart';
import 'package:smartpesa/core/services/notification_capture_channel.dart';

/// Provider that checks if notification listener is enabled at the system level.
/// Refreshed when the screen is shown or app resumes.
final notificationListenerEnabledProvider = FutureProvider<bool>((ref) async {
  final channel = ref.watch(notificationCaptureChannelProvider);
  return channel.isNotificationListenerEnabled();
});

class AutoCaptureSettingsScreen extends ConsumerStatefulWidget {
  const AutoCaptureSettingsScreen({super.key});

  @override
  ConsumerState<AutoCaptureSettingsScreen> createState() =>
      _AutoCaptureSettingsScreenState();
}

class _AutoCaptureSettingsScreenState
    extends ConsumerState<AutoCaptureSettingsScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh permission status when returning from system settings
      ref.invalidate(notificationListenerEnabledProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final service = ref.watch(mpesaAutoCaptureServiceProvider);
    final permissionAsync = ref.watch(notificationListenerEnabledProvider);
    final isEnabled = service.isEnabled;

    return Scaffold(
      appBar: AppBar(title: const Text('M-Pesa Auto-Capture')),
      body: ListView(
        children: [
          // Hero section explaining the feature
          _buildHeroSection(theme),

          const Divider(height: 1),

          // Main toggle
          permissionAsync.when(
            data: (hasPermission) => _buildToggleSection(
              theme,
              isEnabled,
              hasPermission,
            ),
            loading: () => const ListTile(
              title: Text('Auto-Capture M-Pesa Transactions'),
              trailing: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (_, _) => _buildToggleSection(theme, isEnabled, false),
          ),

          const Divider(height: 1),

          // Permission status
          permissionAsync.when(
            data: (hasPermission) =>
                _buildPermissionStatus(theme, hasPermission),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => _buildPermissionStatus(theme, false),
          ),

          const SizedBox(height: 24),

          // How it works section
          _buildHowItWorks(theme),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildHeroSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(24),
      color: AppColors.primary.withValues(alpha: 0.05),
      child: Column(
        children: [
          Icon(
            Icons.notifications_active_rounded,
            size: 48,
            color: AppColors.primary,
          ),
          const SizedBox(height: 12),
          Text(
            'Automatic Transaction Capture',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'SmartPesa can automatically read M-Pesa notifications and '
            'save transactions without you lifting a finger.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildToggleSection(
    ThemeData theme,
    bool isEnabled,
    bool hasPermission,
  ) {
    return SwitchListTile(
      title: const Text('Auto-Capture M-Pesa Transactions'),
      subtitle: Text(
        isEnabled && hasPermission
            ? 'Transactions are saved automatically'
            : 'Tap to enable automatic capture',
      ),
      value: isEnabled && hasPermission,
      onChanged: (value) async {
        if (value && !hasPermission) {
          // Need to get permission first
          _showPermissionSheet();
          return;
        }
        final service = ref.read(mpesaAutoCaptureServiceProvider);
        await service.setEnabled(value);
        setState(() {});
      },
      secondary: Icon(
        isEnabled && hasPermission
            ? Icons.sync_rounded
            : Icons.sync_disabled_rounded,
        color: isEnabled && hasPermission
            ? AppColors.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  Widget _buildPermissionStatus(ThemeData theme, bool hasPermission) {
    return ListTile(
      leading: Icon(
        hasPermission ? Icons.check_circle : Icons.error_outline,
        color: hasPermission ? AppColors.success : AppColors.warning,
      ),
      title: Text(
        hasPermission
            ? 'Notification Access granted'
            : 'Notification Access required',
      ),
      subtitle: Text(
        hasPermission
            ? 'SmartPesa can read M-Pesa notifications'
            : 'Tap to open settings and grant access',
      ),
      trailing: hasPermission
          ? null
          : FilledButton.tonal(
              onPressed: () => _openSystemSettings(),
              child: const Text('Grant'),
            ),
      onTap: hasPermission ? null : () => _openSystemSettings(),
    );
  }

  Widget _buildHowItWorks(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How it works',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          _buildStep(theme, '1', 'M-Pesa sends you a notification'),
          _buildStep(theme, '2', 'SmartPesa reads the notification text'),
          _buildStep(theme, '3', 'Transaction is parsed and auto-categorized'),
          _buildStep(theme, '4', 'Saved to your account with a confirmation'),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.security,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Your data stays on your device. SmartPesa only reads '
                    'M-Pesa notifications — nothing else.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep(ThemeData theme, String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              number,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: theme.textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }

  void _showPermissionSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_active,
              size: 48,
              color: AppColors.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Grant Notification Access',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'To auto-capture M-Pesa transactions, SmartPesa needs access '
              'to read notifications.\n\n'
              'You\'ll be taken to Android settings. Find "SmartPesa" in the '
              'list and toggle it on.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openSystemSettings();
              },
              icon: const Icon(Icons.settings),
              label: const Text('Open Settings'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Not Now'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSystemSettings() async {
    final channel = ref.read(notificationCaptureChannelProvider);
    await channel.openNotificationListenerSettings();
  }
}
