import 'package:flutter/material.dart';
import 'package:smartpesa/features/home/screens/home_screen.dart';
import 'package:smartpesa/features/transactions/screens/transactions_screen.dart';
import 'package:smartpesa/features/budget/screens/budget_screen.dart';
import 'package:smartpesa/features/settings/screens/settings_screen.dart';
import 'package:smartpesa/features/loans/screens/loans_screen.dart';
import 'package:smartpesa/features/transaction_costs/screens/transaction_costs_screen.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    HomeScreen(),
    TransactionsScreen(),
    BudgetScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: _buildDrawer(context),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Budget',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);

    return NavigationDrawer(
      children: [
        // Drawer header
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 16, 16, 16),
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
        const SizedBox(height: 12),

        // Loans menu item
        NavigationDrawerDestination(
          icon: const Icon(Icons.handshake_outlined),
          selectedIcon: const Icon(Icons.handshake),
          label: const Text('Loans'),
        ),

        // Transaction Costs menu item
        NavigationDrawerDestination(
          icon: const Icon(Icons.money_off_outlined),
          selectedIcon: const Icon(Icons.money_off),
          label: const Text('Transaction Costs'),
        ),
      ],
      onDestinationSelected: (index) {
        // Close the drawer
        Navigator.of(context).pop();

        // Navigate to the selected screen
        switch (index) {
          case 0: // Loans
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const LoansScreen(),
              ),
            );
            break;
          case 1: // Transaction Costs
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const TransactionCostsScreen(),
              ),
            );
            break;
        }
      },
    );
  }
}
