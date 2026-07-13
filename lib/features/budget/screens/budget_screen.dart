import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/features/budget/widgets/budget_card.dart';
import 'package:smartpesa/features/budget/widgets/create_budget_sheet.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/features/budget/widgets/budget_overview_card.dart';
import 'package:smartpesa/features/budget/widgets/budget_insights_section.dart';
import 'package:smartpesa/features/budget/screens/budget_detail_screen.dart';

class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final budgetProgress = ref.watch(budgetProgressProvider);
    final overview = ref.watch(monthlyOverviewProvider);

    return Builder(
      builder: (parentContext) => Scaffold(
        appBar: AppBar(
          title: const Text('Budget'),
          leading: IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(parentContext).openDrawer(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _showCreateBudgetSheet(context, ref),
              tooltip: 'Create Budget',
            ),
          ],
        ),
        body: SafeArea(
          child: budgetProgress.isEmpty
              ? _buildEmptyState(context, ref, theme)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Monthly overview (provider-driven)
                    if (overview.totalBudgeted > 0)
                      const BudgetOverviewCard(),

                    // Insights (provider-driven)
                    BudgetInsightsSection(
                      onSuggestedAmountTap: (insight) => _showCreateBudgetSheet(
                        context,
                        ref,
                        prefillCategory: insight.category,
                        prefillAmount: insight.suggestedAmount,
                      ),
                    ),

                    // Budget cards
                    ...budgetProgress.map((progress) => BudgetCard(
                          progress: progress,
                          daysRemaining: overview.daysRemaining,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => BudgetDetailScreen(
                                budget: progress.budget,
                              ),
                            ),
                          ),
                          onLongPress: () => _confirmDeleteBudget(
                            context,
                            ref,
                            progress.budget,
                          ),
                          onDelete: () => _confirmDeleteBudget(
                            context,
                            ref,
                            progress.budget,
                          ),
                        )),
                  ],
                ),
        ),
        floatingActionButton: _buildFABs(context, theme),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, WidgetRef ref, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.pie_chart_outline_rounded,
                size: 56,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Budgets Yet',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Set spending limits for your expense categories to stay on track and avoid overspending',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () => _showCreateBudgetSheet(context, ref),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Your First Budget'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCreateBudgetSheet(
    BuildContext context,
    WidgetRef ref, {
    String? prefillCategory,
    double? prefillAmount,
    Budget? existingBudget,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateBudgetSheet(
        prefillCategory: prefillCategory,
        prefillAmount: prefillAmount,
        existingBudget: existingBudget,
        onDelete: existingBudget != null
            ? () {
                Navigator.of(context).pop(); // Close the sheet first
                _confirmDeleteBudget(context, ref, existingBudget);
              }
            : null,
      ),
    );
  }

  void _confirmDeleteBudget(BuildContext context, WidgetRef ref, Budget budget) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Budget'),
        content: Text(
          'Are you sure you want to delete the budget for "${budget.category}"? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _deleteBudget(context, ref, budget);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteBudget(BuildContext context, WidgetRef ref, Budget budget) async {
    final messenger = ScaffoldMessenger.of(context);
    
    try {
      final database = ref.read(databaseProvider);
      await database.deleteBudget(budget.id);
      
      messenger.showSnackBar(
        SnackBar(
          content: Text('Budget for "${budget.category}" deleted'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to delete budget: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Widget _buildFABs(BuildContext context, ThemeData theme) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Secondary FAB - Paste M-Pesa
        FloatingActionButton.small(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(autoPaste: true),
              ),
            );
          },
          backgroundColor: theme.colorScheme.secondary,
          foregroundColor: theme.colorScheme.onSecondary,
          heroTag: 'budget_paste_mpesa',
          tooltip: 'Paste M-Pesa SMS',
          child: const Icon(Icons.content_paste_rounded),
        ),
        const SizedBox(height: 12),

        // Primary FAB - Add transaction
        FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(),
              ),
            );
          },
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          heroTag: 'budget_add_transaction',
          tooltip: 'Add Transaction',
          child: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }
}
