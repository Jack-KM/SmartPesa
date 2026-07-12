import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

/// Displays a single budget's progress with visual indicators.
class BudgetCard extends ConsumerWidget {
  final BudgetProgress progress;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onDelete;
  final int daysRemaining;

  const BudgetCard({
    super.key,
    required this.progress,
    this.onTap,
    this.onLongPress,
    this.onDelete,
    this.daysRemaining = 0,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);
    final statusColor = progress.status.color;
    final percentage = (progress.percentage / 100).clamp(0.0, 1.0);
    final iconName = ref.watch(budgetDisplayIconProvider(progress.budget));
    final displayName = progress.budget.displayName;

    return Dismissible(
      key: ValueKey('budget_${progress.budget.id}'),
      direction: onDelete != null ? DismissDirection.endToStart : DismissDirection.none,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.delete_outline_rounded,
              color: AppColors.error,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              'Delete',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (onDelete == null) return false;
        // Let the parent handle confirmation
        onDelete!();
        return false; // Don't auto-dismiss, let parent handle it
      },
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.1),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Icon + Category + Status badge
                Row(
                  children: [
                    // Category icon
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        getCategoryIcon(iconName),
                        color: statusColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Category name + status
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayName,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _getStatusText(progress, currencyFormat),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Percentage badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${progress.percentage.toStringAsFixed(0)}%',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: percentage,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    color: statusColor,
                    minHeight: 8,
                  ),
                ),

                const SizedBox(height: 12),

                // Stats row: Spent | Remaining | Daily allowance
                Row(
                  children: [
                    _buildStat(
                      theme,
                      label: 'Spent',
                      value: currencyFormat.format(progress.spent),
                      color: theme.colorScheme.onSurface,
                    ),
                    const SizedBox(width: 16),
                    _buildStat(
                      theme,
                      label: 'Remaining',
                      value: progress.remaining > 0
                          ? currencyFormat.format(progress.remaining)
                          : 'KES 0',
                      color: progress.remaining > 0
                          ? AppColors.success
                          : AppColors.error,
                    ),
                    if (daysRemaining > 0 && progress.remaining > 0) ...[
                      const SizedBox(width: 16),
                      _buildStat(
                        theme,
                        label: 'Daily',
                        value: currencyFormat.format(
                          progress.dailyAllowance(daysRemaining),
                        ),
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ],
                ),

                // Transaction count
                if (progress.transactionCount > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${progress.transactionCount} transaction${progress.transactionCount == 1 ? '' : 's'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getStatusText(BudgetProgress progress, NumberFormat currencyFormat) {
    switch (progress.status) {
      case BudgetStatus.safe:
        return 'On track';
      case BudgetStatus.warning:
        final remaining = progress.budget.monthlyLimit - progress.spent;
        return 'KES ${remaining.toStringAsFixed(0)} left';
      case BudgetStatus.overBudget:
        final overage = progress.spent - progress.budget.monthlyLimit;
        return 'Over by ${currencyFormat.format(overage)}';
    }
  }

  Widget _buildStat(
    ThemeData theme, {
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Column(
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
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
