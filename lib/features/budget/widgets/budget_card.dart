import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class BudgetCard extends StatelessWidget {
  final BudgetProgress progress;

  const BudgetCard({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    // Determine color based on status
    Color progressColor;
    Color backgroundColor;
    String statusText;

    switch (progress.status) {
      case BudgetStatus.safe:
        progressColor = Colors.green;
        backgroundColor = Colors.green.withValues(alpha: 0.1);
        statusText = 'On track';
        break;
      case BudgetStatus.warning:
        progressColor = Colors.orange;
        backgroundColor = Colors.orange.withValues(alpha: 0.1);
        statusText = 'Approaching limit';
        break;
      case BudgetStatus.overBudget:
        progressColor = Colors.red;
        backgroundColor = Colors.red.withValues(alpha: 0.1);
        final overage = progress.spent - progress.budget.monthlyLimit;
        statusText = 'Over by ${currencyFormat.format(overage)}';
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category name and icon
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    getCategoryIcon(progress.budget.category),
                    color: progressColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        progress.budget.category,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        statusText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: progressColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (progress.percentage / 100).clamp(0.0, 1.0),
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: progressColor,
                minHeight: 8,
              ),
            ),

            const SizedBox(height: 12),

            // Spent vs Limit
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${currencyFormat.format(progress.spent)} spent',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  'of ${currencyFormat.format(progress.budget.monthlyLimit)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),

            // Percentage
            const SizedBox(height: 4),
            Text(
              '${progress.percentage.toStringAsFixed(0)}% used',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
