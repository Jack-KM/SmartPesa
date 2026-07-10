import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/features/budget/widgets/budget_card.dart';
import 'package:smartpesa/features/budget/widgets/create_budget_sheet.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/features/budget/widgets/budget_overview_card.dart';
import 'package:smartpesa/features/budget/widgets/budget_insights_section.dart';

class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final budgetProgress = ref.watch(budgetProgressProvider);
    final overview = ref.watch(monthlyOverviewProvider);
    final insights = ref.watch(budgetInsightsProvider);

    return Builder(
      builder: (parentContext) => Scaffold(
        appBar: AppBar(
          title: const Text('Budget'),
          leading: IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(parentContext).openDrawer(),
          ),
          actions: [
            if (budgetProgress.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: () => _showCreateBudgetSheet(context),
                tooltip: 'Create Budget',
              ),
          ],
        ),
        body: SafeArea(
          child: budgetProgress.isEmpty && insights.isEmpty
              ? _buildEmptyState(context, theme)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (overview.totalBudgeted > 0)
                      BudgetOverviewCard(overview: overview),
                    BudgetInsightsSection(
                      insights: insights,
                      onSuggestedAmountTap: (insight) => _showCreateBudgetSheet(
                        context,
                        prefillCategory: insight.category,
                        prefillAmount: insight.suggestedAmount,
                      ),
                    ),
                    ...budgetProgress.map((p) => BudgetCard(progress: p)),
                  ],
                ),
        ),
        floatingActionButton: _buildFABs(context),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pie_chart_outline,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 24),
            Text(
              'No Budgets Yet',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Set spending limits for your expense categories to stay on track',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () => _showCreateBudgetSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('Create Your First Budget'),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateBudgetSheet(
    BuildContext context, {
    String? prefillCategory,
    double? prefillAmount,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => CreateBudgetSheet(
        prefillCategory: prefillCategory,
        prefillAmount: prefillAmount,
      ),
    );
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
          heroTag: 'budget_paste_mpesa',
          child: const Icon(Icons.content_paste),
        ),
        const SizedBox(height: 16),
        // Primary FAB - Add transaction manually
        FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
            );
          },
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          heroTag: 'budget_add_transaction',
          child: const Icon(Icons.add),
        ),
      ],
    );
  }
}
