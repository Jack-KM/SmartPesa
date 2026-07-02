import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/features/settings/screens/accounts_management_screen.dart';
import 'package:smartpesa/features/settings/screens/appearance_settings_screen.dart';
import 'package:smartpesa/features/settings/screens/data_management_screen.dart';
import 'package:smartpesa/features/settings/screens/about_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
                enabled: false, // Fixed for now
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
                title: const Text('About Smart Pesa'),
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

  Widget _buildSectionHeader(BuildContext context, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
