import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/features/home/providers/home_providers.dart';
import 'package:smartpesa/features/home/widgets/header_widget.dart';
import 'package:smartpesa/features/home/widgets/balance_card.dart';
import 'package:smartpesa/features/home/widgets/accounts_list.dart';
import 'package:smartpesa/features/home/widgets/category_chart.dart';
import 'package:smartpesa/features/home/widgets/recent_transactions_list.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Check and update tip once per day
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(dailyTipProvider.notifier).checkAndUpdateTip();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (parentContext) => Scaffold(
        appBar: AppBar(
          title: const Text('Home'),
          leading: IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(parentContext).openDrawer(),
          ),
        ),
        body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with greeting and finance tip
                const SizedBox(height: 16),
                const HeaderWidget(),

              // Balance summary card
              const SizedBox(height: 24),
              const BalanceCard(),

              // Horizontal scrollable accounts
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 0),
                child: Text(
                  'Accounts',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const AccountsList(),

              // Category spending chart
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 0),
                child: Text(
                  'Top Spending Categories',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const CategoryChart(),

              // Recent transactions
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.only(left: 0),
                child: Text(
                  'Recent Transactions',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const RecentTransactionsList(),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),),
      floatingActionButton: _buildFABs(context),
    ));
  }

  Widget _buildFABs(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Secondary FAB - Paste M-Pesa (smaller)
        FloatingActionButton.small(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(autoPaste: true),
              ),
            );
          },
          backgroundColor: const Color(0xFF1D9E75), // M-Pesa green
          heroTag: 'home_paste_mpesa',
          child: const Icon(Icons.content_paste),
        ),
        const SizedBox(height: 16),
        // Primary FAB - Add transaction manually
        FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(),
              ),
            );
          },
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          heroTag: 'home_add_transaction',
          child: const Icon(Icons.add),
        ),
      ],
    );
  }
}
