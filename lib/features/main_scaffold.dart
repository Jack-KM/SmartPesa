import 'package:flutter/material.dart';
import 'package:smartpesa/features/home/screens/home_screen.dart';
import 'package:smartpesa/features/transactions/screens/transactions_screen.dart';
import 'package:smartpesa/features/budget/screens/budget_screen.dart';
import 'package:smartpesa/features/settings/screens/settings_screen.dart';
import 'package:smartpesa/features/loans/screens/loans_screen.dart';
import 'package:smartpesa/features/transaction_costs/screens/transaction_costs_screen.dart';
import 'package:smartpesa/features/settings/screens/categories_management_screen.dart';

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final List<Widget> _screens = const [
    HomeScreen(),
    TransactionsScreen(),
    BudgetScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Initialize animation controller for subtle tab transitions
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _onDestinationSelected(int index) {
    if (_currentIndex != index) {
      setState(() {
        _currentIndex = index;
        // Subtle fade animation on tab change
        _animationController.reset();
        _animationController.forward();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      drawer: _buildDrawer(context),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        animationDuration: const Duration(milliseconds: 300),
        indicatorColor: theme.colorScheme.primaryContainer,
        backgroundColor: theme.colorScheme.surface,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined, color: theme.colorScheme.onSurfaceVariant),
            selectedIcon: Icon(Icons.home, color: theme.colorScheme.primary),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined, color: theme.colorScheme.onSurfaceVariant),
            selectedIcon: Icon(Icons.receipt_long, color: theme.colorScheme.primary),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline, color: theme.colorScheme.onSurfaceVariant),
            selectedIcon: Icon(Icons.pie_chart, color: theme.colorScheme.primary),
            label: 'Budget',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined, color: theme.colorScheme.onSurfaceVariant),
            selectedIcon: Icon(Icons.settings, color: theme.colorScheme.primary),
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

        // Categories menu item
        NavigationDrawerDestination(
          icon: const Icon(Icons.category_outlined),
          selectedIcon: const Icon(Icons.category),
          label: const Text('Categories'),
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
          case 2: // Categories
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const CategoriesManagementScreen(),
              ),
            );
            break;
        }
      },
    );
  }
}
