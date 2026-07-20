import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/core/constants/app_strings.dart';
import 'package:smartpesa/core/services/mpesa_auto_capture_service.dart';
import 'package:smartpesa/features/settings/providers/user_profile_provider.dart';
import 'package:smartpesa/features/settings/widgets/edit_profile_sheet.dart';
import 'package:smartpesa/features/settings/screens/accounts_management_screen.dart';
import 'package:smartpesa/features/settings/screens/appearance_settings_screen.dart';
import 'package:smartpesa/features/settings/screens/auto_capture_settings_screen.dart';
import 'package:smartpesa/features/settings/screens/data_management_screen.dart';
import 'package:smartpesa/features/settings/screens/about_screen.dart';
import 'package:smartpesa/features/settings/screens/categories_management_screen.dart';
import 'package:smartpesa/features/settings/screens/auto_category_rules_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(userProfileProvider);

    return Builder(
      builder: (parentContext) => Scaffold(
        appBar: AppBar(
          title: const Text('Settings'),
          leading: IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(parentContext).openDrawer(),
          ),
        ),
        body: SafeArea(
          child: ListView(
            children: [
              const SizedBox(height: 8),

              // ── Profile Section ──
              _buildProfileSection(context, ref, theme, profile),

              const Divider(height: 24),

              // ── M-Pesa Auto-Capture ──
              _buildSectionHeader(context, 'M-Pesa Auto-Capture'),
              Consumer(
                builder: (context, ref, _) {
                  final service = ref.watch(mpesaAutoCaptureServiceProvider);
                  final isActive = service.isEnabled;
                  return ListTile(
                    leading: Icon(
                      Icons.notifications_active_rounded,
                      color: isActive ? AppColors.primary : null,
                    ),
                    title: const Text('Auto-Capture Transactions'),
                    subtitle: Text(
                      isActive
                          ? 'M-Pesa transactions are saved automatically'
                          : 'Automatically save M-Pesa transactions',
                    ),
                    trailing: isActive
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Active',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AutoCaptureSettingsScreen(),
                        ),
                      );
                    },
                  );
                },
              ),

              const Divider(height: 24),

              // Categories & Automation (Inspired by Cashew)
              _buildSectionHeader(context, 'Categories & Automation'),
              ListTile(
                leading: const Icon(Icons.category_rounded),
                title: const Text('Manage Categories'),
                subtitle: const Text('Custom categories, icons, and colors'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CategoriesManagementScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary),
                title: const Text('Auto-Categories & Rules'),
                subtitle: const Text('Cashew-inspired keyword matching & self-learning'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AutoCategoryRulesScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              // Accounts Management
              _buildSectionHeader(context, 'Accounts'),
              ListTile(
                leading: const Icon(Icons.account_balance_wallet),
                title: const Text('Manage Accounts'),
                subtitle: const Text('M-Pesa, Bank, Cash accounts'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AccountsManagementScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              // Appearance
              _buildSectionHeader(context, 'Appearance'),
              ListTile(
                leading: const Icon(Icons.palette),
                title: const Text('Theme & Colors'),
                subtitle: const Text('Dark mode, accent color'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AppearanceSettingsScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              // Currency
              _buildSectionHeader(context, 'Currency'),
              ListTile(
                leading: const Icon(Icons.attach_money),
                title: const Text('Currency'),
                subtitle: const Text('KES (Kenyan Shilling)'),
                enabled: false,
              ),

              const Divider(),

              // Data
              _buildSectionHeader(context, 'Data'),
              ListTile(
                leading: const Icon(Icons.import_export),
                title: const Text('Import / Export'),
                subtitle: const Text('Backup and restore your data'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DataManagementScreen(),
                    ),
                  );
                },
              ),

              const Divider(),

              // About
              _buildSectionHeader(context, 'About'),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text('About ${AppStrings.appName}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // PROFILE SECTION (top of settings)
  // ──────────────────────────────────────────────────

  Widget _buildProfileSection(
    BuildContext context,
    WidgetRef ref,
    ThemeData theme,
    UserProfile profile,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: InkWell(
        onTap: () => _showEditProfileSheet(context),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.1),
            ),
          ),
          child: Row(
            children: [
              // Avatar
              _buildAvatar(theme, profile),
              const SizedBox(width: 16),

              // Name + subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap to edit profile',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              // Edit icon
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(ThemeData theme, UserProfile profile) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.3),
          width: 2,
        ),
      ),
      child: ClipOval(child: _buildAvatarImage(theme, profile)),
    );
  }

  Widget _buildAvatarImage(ThemeData theme, UserProfile profile) {
    // Custom photo from gallery
    if (profile.avatarPath != null) {
      return Image.file(
        File(profile.avatarPath!),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallbackAvatar(theme),
      );
    }

    // Preset avatar
    if (profile.presetAvatarIndex != null) {
      const presets = [
        'assets/images/avatars/avatar_1.png',
        'assets/images/avatars/avatar_2.png',
        'assets/images/avatars/avatar_3.png',
        'assets/images/avatars/avatar_4.png',
        'assets/images/avatars/avatar_5.png',
        'assets/images/avatars/avatar_6.png',
      ];
      final index = profile.presetAvatarIndex!;
      if (index >= 0 && index < presets.length) {
        return Image.asset(
          presets[index],
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildFallbackAvatar(theme),
        );
      }
    }

    // Fallback
    return _buildFallbackAvatar(theme);
  }

  Widget _buildFallbackAvatar(ThemeData theme) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.15),
      child: Icon(Icons.person_rounded, size: 28, color: AppColors.primary),
    );
  }

  void _showEditProfileSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const EditProfileSheet(),
    );
  }

  // ──────────────────────────────────────────────────
  // SECTION HEADER
  // ──────────────────────────────────────────────────

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: AppColors.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
