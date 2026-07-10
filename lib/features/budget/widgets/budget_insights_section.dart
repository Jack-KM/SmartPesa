import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';

class BudgetInsightsSection extends StatelessWidget {
  final List<BudgetInsight> insights;
  final void Function(BudgetInsight insight)? onSuggestedAmountTap;

  const BudgetInsightsSection({
    super.key,
    required this.insights,
    this.onSuggestedAmountTap,
  });

  @override
  Widget build(BuildContext context) {
    if (insights.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline,
                  size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(
                'Ways to improve',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...insights.map((insight) => _InsightTile(
                insight: insight,
                onSuggestedAmountTap: onSuggestedAmountTap,
              )),
        ],
      ),
    );
  }
}

class _InsightTile extends StatelessWidget {
  final BudgetInsight insight;
  final void Function(BudgetInsight insight)? onSuggestedAmountTap;

  const _InsightTile({required this.insight, this.onSuggestedAmountTap});

  IconData get _icon {
    switch (insight.type) {
      case InsightType.unbudgetedSpending:
        return Icons.warning_amber_rounded;
      case InsightType.chronicOverBudget:
        return Icons.trending_up;
      case InsightType.feeLeakage:
        return Icons.receipt_long;
      case InsightType.biggestIncrease:
        return Icons.north_east;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currencyFormat =
        NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(_icon, size: 20, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    insight.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    insight.message,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (insight.suggestedAmount != null &&
                      onSuggestedAmountTap != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 32),
                        padding:
                            const EdgeInsets.symmetric(horizontal: 12),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => onSuggestedAmountTap!(insight),
                      child: Text(
                        'Set budget to ${currencyFormat.format(insight.suggestedAmount)}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}