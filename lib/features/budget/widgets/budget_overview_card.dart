import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';

class BudgetOverviewCard extends StatelessWidget {
  final MonthlyOverview overview;

  const BudgetOverviewCard({super.key, required this.overview});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 0,
    );

    Color progressColor;
    if (overview.overallPercentage >= 100) {
      progressColor = Colors.red;
    } else if (overview.overallPercentage >= 80) {
      progressColor = Colors.orange;
    } else {
      progressColor = Colors.green;
    }

    final daysLeft = overview.daysInMonth - overview.daysElapsed;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('MMMM yyyy').format(DateTime.now()),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),

            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (overview.overallPercentage / 100).clamp(0.0, 1.0),
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: progressColor,
                minHeight: 10,
              ),
            ),
            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${currencyFormat.format(overview.totalSpent)} spent',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  'of ${currencyFormat.format(overview.totalBudgeted)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),

            if (overview.totalBudgeted > 0) ...[
              const SizedBox(height: 12),
              Divider(color: theme.colorScheme.outlineVariant),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    overview.isAheadOfPace
                        ? Icons.trending_up
                        : Icons.trending_flat,
                    size: 18,
                    color: overview.isAheadOfPace
                        ? Colors.orange
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      overview.isAheadOfPace
                          ? 'Spending ahead of pace — on track for ${currencyFormat.format(overview.projectedMonthEndSpend)} by month end'
                          : '$daysLeft day${daysLeft == 1 ? '' : 's'} left · on pace for ${currencyFormat.format(overview.projectedMonthEndSpend)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
