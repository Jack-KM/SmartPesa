import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/core/utils/snackbar.dart';

class TrashScreen extends ConsumerWidget {
  const TrashScreen({super.key});

  static const Duration _retention = Duration(days: 3);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trashedAsync = ref.watch(trashedTransactionsProvider);
    final accountsAsync = ref.watch(accountsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Trash')),
      body: trashedAsync.when(
        data: (trashed) {
          if (trashed.isEmpty) {
            return _buildEmptyState(context);
          }

          final accountMap = {
            for (final a in accountsAsync.asData?.value ?? <Account>[]) a.id: a,
          };

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: trashed.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) =>
                _buildTrashTile(context, ref, trashed[index], accountMap),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const Center(child: Text('Error loading Trash')),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.delete_outline,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text('Trash is empty', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Transactions you delete stay here for 3 days before being '
              'permanently removed.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrashTile(
    BuildContext context,
    WidgetRef ref,
    Transaction txn,
    Map<int, Account> accountMap,
  ) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );
    final dateFormat = DateFormat('d MMM yyyy, HH:mm');

    final isIncome = txn.type == 'income';
    final amountColor = isIncome ? Colors.green : Colors.red;
    final accountName = accountMap[txn.accountId]?.name ?? 'Unknown';

    final deletedAt = txn.deletedAt!;
    final deleteOn = deletedAt.add(_retention);
    final remaining = deleteOn.difference(DateTime.now());
    final remainingText = remaining.isNegative
        ? 'Due for deletion'
        : remaining.inHours >= 24
            ? 'Auto-deletes in ${remaining.inDays}d '
                '${remaining.inHours % 24}h'
            : 'Auto-deletes in ${remaining.inHours}h '
                '${remaining.inMinutes % 60}m';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  child: Icon(
                    getCategoryIcon(txn.category),
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        txn.header.isNotEmpty ? txn.header : txn.category,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '$accountName • ${dateFormat.format(txn.timestamp)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${isIncome ? '+' : '-'}${currencyFormat.format(txn.amount)}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: amountColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                remainingText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        _restore(context, ref, txn.id),
                    icon: const Icon(Icons.restore_from_trash, size: 18),
                    label: const Text('Restore'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.errorContainer,
                      foregroundColor: theme.colorScheme.onErrorContainer,
                    ),
                    onPressed: () =>
                        _confirmPermanentDelete(context, ref, txn),
                    child: const Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _restore(
    BuildContext context,
    WidgetRef ref,
    int id,
  ) async {
    final db = ref.read(databaseProvider);
    await db.restoreTransaction(id);
    if (context.mounted) {
      showAppSnackBar(context, 'Transaction restored');
    }
  }

  void _confirmPermanentDelete(
    BuildContext context,
    WidgetRef ref,
    Transaction txn,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: const Text(
          'This transaction will be permanently deleted and cannot be recovered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              final db = ref.read(databaseProvider);
              await db.permanentlyDeleteTransaction(txn.id);
              if (context.mounted) {
                showAppSnackBar(context, 'Transaction permanently deleted');
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
