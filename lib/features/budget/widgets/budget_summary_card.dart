import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';

class BudgetSummaryCard extends StatelessWidget {
  final List<BudgetProgress> budgetProgress;

  const BudgetSummaryCard({super.key, required this.budgetProgress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    // Calculate totals
    final totalBudget = budgetProgress.fold<double>(
      0,
      (sum, progress) => sum + progress.budget.monthlyLimit,
    );
    final totalSpent = budgetProgress.fold<double>(
      0,
      (sum, progress) => sum + progress.spent,
    );
    final remaining = totalBudget - totalSpent;
    final overallPercentage = totalBudget > 0 ? (totalSpent / totalBudget) * 100 : 0.0;

    // Determine overall status
    Color statusColor;
    String statusText;
    if (overallPercentage >= 100) {
      statusColor = Colors.red;
      statusText = 'Over Budget';
    } else if (overallPercentage >= 80) {
      statusColor = Colors.orange;
      statusText = 'Approaching Limit';
    } else {
      statusColor = Colors.green;
      statusText = 'On Track';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 24),
      elevation: 2,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              theme.colorScheme.primaryContainer,
              theme.colorScheme.primaryContainer.withValues(alpha: 0.7),
            ],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Monthly Budget Overview',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: statusColor, width: 1),
                  ),
                  child: Text(
                    statusText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (overallPercentage / 100).clamp(0.0, 1.0),
                backgroundColor: theme.colorScheme.surface.withValues(alpha: 0.5),
                color: statusColor,
                minHeight: 10,
              ),
            ),

            const SizedBox(height: 16),

            // Amounts row
            Row(
              children: [
                Expanded(
                  child: _buildAmountColumn(
                    theme,
                    'Spent',
                    currencyFormat.format(totalSpent),
                    statusColor,
                  ),
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.2),
                ),
                Expanded(
                  child: _buildAmountColumn(
                    theme,
                    'Budget',
                    currencyFormat.format(totalBudget),
                    theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.2),
                ),
                Expanded(
                  child: _buildAmountColumn(
                    theme,
                    remaining >= 0 ? 'Remaining' : 'Over By',
                    currencyFormat.format(remaining.abs()),
                    remaining >= 0 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Percentage
            Center(
              child: Text(
                '${overallPercentage.toStringAsFixed(1)}% of total budget used',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmountColumn(ThemeData theme, String label, String amount, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onPrimaryContainer.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          amount,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
