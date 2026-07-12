import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';

/// Displays overall monthly budget summary with progress bar and pacing analysis.
/// Automatically watches [monthlyOverviewProvider].
class BudgetOverviewCard extends ConsumerWidget {
  const BudgetOverviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(monthlyOverviewProvider);
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    // No budgets set
    if (overview.totalBudgeted == 0) {
      return _buildNoBudgetsState(theme);
    }

    final progressColor = _getProgressColor(overview.overallPercentage);
    final percentage = (overview.overallPercentage / 100).clamp(0.0, 1.0);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Month + percentage
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormat('MMMM yyyy').format(DateTime.now()),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: progressColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${overview.overallPercentage.toStringAsFixed(0)}%',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: progressColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Progress bar
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: percentage,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                color: progressColor,
                minHeight: 10,
              ),
            ),
            const SizedBox(height: 14),

            // Spent vs Budgeted
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildAmountLabel(
                  theme,
                  label: 'Spent',
                  amount: currencyFormat.format(overview.totalSpent),
                  color: theme.colorScheme.onSurface,
                ),
                _buildAmountLabel(
                  theme,
                  label: 'Budget',
                  amount: currencyFormat.format(overview.totalBudgeted),
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),

            // Remaining
            if (overview.totalRemaining > 0) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildAmountLabel(
                    theme,
                    label: 'Remaining',
                    amount: currencyFormat.format(overview.totalRemaining),
                    color: AppColors.success,
                  ),
                  _buildAmountLabel(
                    theme,
                    label: 'Daily allowance',
                    amount: currencyFormat.format(overview.dailyAllowance),
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],

            // Pacing info
            const SizedBox(height: 12),
            Divider(color: theme.colorScheme.outline.withValues(alpha: 0.15)),
            const SizedBox(height: 10),
            _buildPacingInfo(theme, overview, currencyFormat),
          ],
        ),
      ),
    );
  }

  Widget _buildNoBudgetsState(ThemeData theme) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.pie_chart_outline_rounded,
              size: 40,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text(
              'No budgets set',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Create budgets to track your spending',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAmountLabel(
    ThemeData theme, {
    required String label,
    required String amount,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          amount,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildPacingInfo(
    ThemeData theme,
    MonthlyOverview overview,
    NumberFormat currencyFormat,
  ) {
    IconData icon;
    Color iconColor;
    String message;

    if (overview.overallPercentage >= 100) {
      icon = Icons.warning_amber_rounded;
      iconColor = AppColors.error;
      message =
          'Over budget by ${currencyFormat.format(overview.totalSpent - overview.totalBudgeted)}';
    } else if (overview.isAheadOfPace) {
      icon = Icons.trending_up_rounded;
      iconColor = AppColors.warning;
      final projected = overview.projectedMonthEndSpend;
      message =
          'Spending too fast — projected ${currencyFormat.format(projected)} by month end';
    } else if (overview.isBehindPace) {
      icon = Icons.check_circle_outline_rounded;
      iconColor = AppColors.success;
      message =
          'Under budget — ${overview.daysRemaining} days left, ${currencyFormat.format(overview.dailyAllowance)}/day safe to spend';
    } else {
      icon = Icons.trending_flat_rounded;
      iconColor = theme.colorScheme.onSurfaceVariant;
      message =
          'On track — ${overview.daysRemaining} days left, ${currencyFormat.format(overview.dailyAllowance)}/day';
    }

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Color _getProgressColor(double percentage) {
    if (percentage >= 100) return AppColors.error;
    if (percentage >= 80) return AppColors.warning;
    return AppColors.success;
  }
}
