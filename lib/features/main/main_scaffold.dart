import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:persistent_bottom_nav_bar_v2/persistent_bottom_nav_bar_v2.dart';
import 'package:smartpesa/core/providers/theme_provider.dart';
import 'package:smartpesa/core/config/drawer_config.dart';
import 'package:smartpesa/core/routes/app_router.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/home/screens/home_screen.dart';
import 'package:smartpesa/features/transactions/screens/transactions_screen.dart';
import 'package:smartpesa/features/budget/screens/budget_screen.dart';
import 'package:smartpesa/features/settings/screens/settings_screen.dart';

class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key});

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold> {
  late final PersistentTabController _controller;
  int _drawerSelectedIndex = -1;

  @override
  void initState() {
    super.initState();
    _controller = PersistentTabController(initialIndex: 0);
    // Permanently remove transactions that have been in Trash past the
    // 3-day retention period.
    Future.microtask(
      () => ref.read(databaseProvider).purgeTrashedTransactions(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = ref.watch(themeSettingsProvider).accentColor;
    final muted = theme.colorScheme.onSurfaceVariant;

    return PersistentTabView(
      controller: _controller,
      tabs: _buildTabs(accent, muted),
      backgroundColor: theme.brightness == Brightness.dark
          ? Colors.black
          : theme.colorScheme.surface,
      drawer: _buildDrawer(context),
      navBarBuilder: (navBarConfig) => Style2BottomNavBar(
        navBarConfig: navBarConfig,
        height: 82,
        itemPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          navBarDecoration: NavBarDecoration(
            color: theme.brightness == Brightness.dark
                ? Colors.black
                : theme.colorScheme.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border(
              top: BorderSide(
                color: theme.dividerTheme.color ??
                    theme.colorScheme.outlineVariant,
                width: 1,
              ),
            ),
          ),
      ),
    );
  }

  List<PersistentTabConfig> _buildTabs(Color accent, Color muted) {
    return [
      PersistentTabConfig(
        screen: const HomeScreen(),
        item: ItemConfig(
          icon: const Icon(Icons.home_outlined),
          title: 'Home',
          activeForegroundColor: accent,
          inactiveForegroundColor: muted,
          activeColorSecondary: accent.withValues(alpha: 0.2),
        ),
      ),
      PersistentTabConfig(
        screen: const TransactionsScreen(),
        item: ItemConfig(
          icon: const Icon(Icons.receipt_long_outlined),
          title: 'Transactions',
          activeForegroundColor: accent,
          inactiveForegroundColor: muted,
          activeColorSecondary: accent.withValues(alpha: 0.2),
        ),
      ),
      PersistentTabConfig(
        screen: const BudgetScreen(),
        item: ItemConfig(
          icon: const Icon(Icons.pie_chart_outline),
          title: 'Budget',
          activeForegroundColor: accent,
          inactiveForegroundColor: muted,
          activeColorSecondary: accent.withValues(alpha: 0.2),
        ),
      ),
      PersistentTabConfig(
        screen: const SettingsScreen(),
        item: ItemConfig(
          icon: const Icon(Icons.settings_outlined),
          title: 'Settings',
          activeForegroundColor: accent,
          inactiveForegroundColor: muted,
          activeColorSecondary: accent.withValues(alpha: 0.2),
        ),
      ),
    ];
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);

    return NavigationDrawer(
      selectedIndex: _drawerSelectedIndex,
      onDestinationSelected: (index) {
        setState(() => _drawerSelectedIndex = index);
        Navigator.of(context).pop();

        final route = drawerDestinations[index].route;
        final builder = AppRoutes.routes[route];
        if (builder != null) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: builder),
          );
        }
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Smart Pesa',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage your finances',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const Divider(indent: 28, endIndent: 28),
        for (final dest in drawerDestinations)
          NavigationDrawerDestination(
            icon: Icon(dest.icon),
            selectedIcon: Icon(dest.selectedIcon),
            label: Text(dest.label),
          ),
      ],
    );
  }
}
