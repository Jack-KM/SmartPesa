import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/home/providers/home_providers.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class RecentTransactionsList extends ConsumerWidget {
  const RecentTransactionsList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentTransactions = ref.watch(recentTransactionsProvider(10));
    final categoriesAsync = ref.watch(categoriesProvider);

    if (recentTransactions.isEmpty) {
      return _buildEmptyState(context);
    }

    return categoriesAsync.when(
      data: (categories) {
        final categoryMap = {for (var c in categories) c.name: c.icon};

        return Column(
          children: recentTransactions.map((transaction) {
            return _buildTransactionRow(
              context,
              transaction,
              categoryMap[transaction.category] ?? 'more_horiz',
            );
          }).toList(),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => _buildEmptyState(context),
    );
  }

  Widget _buildTransactionRow(
    BuildContext context,
    Transaction transaction,
    String categoryIcon,
  ) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 2);

    // Amount shown = amount + fee combined
    final totalAmount = transaction.amount + transaction.fee;
    final isIncome = transaction.type == 'income';

    final amountColor = isIncome ? Colors.green : Colors.red;
    final arrowIcon = isIncome ? Icons.arrow_downward : Icons.arrow_upward;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          // Category icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              getCategoryIcon(categoryIcon),
              color: theme.colorScheme.onPrimaryContainer,
              size: 24,
            ),
          ),

          const SizedBox(width: 12),

          // Transaction details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category as title with auto-capture badge
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        transaction.category,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if ((transaction.note ?? '').contains('[AutoCapture]')) ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: 'Auto-captured from notification',
                        child: Icon(
                          Icons.flash_on_rounded,
                          size: 14,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),

                // Note as subtitle (truncated)
                if (transaction.note != null && transaction.note!.isNotEmpty)
                  Text(
                    transaction.note!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // Amount with arrow icon
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                arrowIcon,
                size: 16,
                color: amountColor,
              ),
              const SizedBox(width: 4),
              Text(
                currencyFormat.format(totalAmount),
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: amountColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No transactions yet',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the button below to add your first transaction',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
