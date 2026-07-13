import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/loans/providers/loans_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/core/utils/snackbar.dart';

class TransactionDetailScreen extends ConsumerStatefulWidget {
  final int transactionId;

  const TransactionDetailScreen({super.key, required this.transactionId});

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  // Guards against the auto-pop (triggered when the transaction disappears
  // from the stream) firing on top of a manual pop we've already done.
  bool _isDeleting = false;

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final theme = Theme.of(context);

    // Combine all three AsyncValues into one so we only handle
    // loading/error state once instead of three nested `.when()` calls.
    final combined = _combine(
      transactionsAsync,
      categoriesAsync,
      accountsAsync,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction Details'),
        actions: [
          combined.maybeWhen(
            data: (data) => IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        AddTransactionScreen(transaction: data?.transaction),
                  ),
                );
              },
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          combined.maybeWhen(
            data: (_) => IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _isDeleting
                  ? null
                  : () => _showDeleteConfirmation(context),
            ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: combined.when(
        data: (data) {
          if (data == null) {
            // Only auto-pop if this wasn't caused by our own delete flow.
            if (!_isDeleting) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) Navigator.of(context).pop();
              });
            }
            return const Center(child: Text('Transaction not found'));
          }
          return _buildContent(
            context,
            theme,
            data.transaction,
            data.categoryIcon,
            data.account,
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading transaction: $e')),
      ),
    );
  }

  /// Merges transaction + category icon + account lookups into a single
  /// AsyncValue<_DetailData?>. Returns data=null when the transaction
  /// no longer exists (e.g. it was just deleted).
  AsyncValue<_DetailData?> _combine(
    AsyncValue<List<Transaction>> transactionsAsync,
    AsyncValue<List<Category>> categoriesAsync,
    AsyncValue<List<Account>> accountsAsync,
  ) {
    if (transactionsAsync.isLoading ||
        categoriesAsync.isLoading ||
        accountsAsync.isLoading) {
      return const AsyncValue.loading();
    }

    final error = transactionsAsync.hasError
        ? transactionsAsync
        : categoriesAsync.hasError
            ? categoriesAsync
            : accountsAsync.hasError
                ? accountsAsync
                : null;
    if (error != null) {
      return AsyncValue.error(error.error!, error.stackTrace!);
    }

    final transactions = transactionsAsync.requireValue;
    final categories = categoriesAsync.requireValue;
    final accounts = accountsAsync.requireValue;

    final transaction = transactions
        .firstWhereOrNull((t) => t.id == widget.transactionId);
    if (transaction == null) {
      return const AsyncValue.data(null);
    }

    final categoryMap = {for (final c in categories) c.name: c.icon};
    final categoryIcon = categoryMap[transaction.category] ?? 'more_horiz';

    final account =
        accounts.firstWhereOrNull((a) => a.id == transaction.accountId);
    if (account == null) {
      // Data integrity issue rather than "not found" - surface as error.
      return AsyncValue.error(
        'Account not found for this transaction',
        StackTrace.current,
      );
    }

    return AsyncValue.data(
      _DetailData(
        transaction: transaction,
        categoryIcon: categoryIcon,
        account: account,
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ThemeData theme,
    Transaction transaction,
    String categoryIcon,
    Account account,
  ) {
    final currencyFormat =
        NumberFormat.currency(symbol: 'KES ', decimalDigits: 2);
    final dateFormat = DateFormat('EEEE, MMMM d, yyyy');
    final timeFormat = DateFormat('h:mm a');

    final isIncome = transaction.type == 'income';
    final totalAmount = transaction.amount + transaction.fee;
    // TODO: move income/expense colors into a ThemeExtension so they
    // adapt to dark mode / your M-Pesa green (#1D9E75) brand palette
    // instead of raw Colors.green / Colors.red.
    final semanticColor = isIncome ? Colors.green : Colors.red;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    getCategoryIcon(categoryIcon),
                    size: 40,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  transaction.header.isNotEmpty
                      ? transaction.header
                      : transaction.category,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  isIncome ? 'Income' : 'Expense',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: semanticColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _buildDetailRow(
                  theme,
                  'Amount',
                  currencyFormat.format(transaction.amount),
                  isLarge: true,
                ),
                const SizedBox(height: 12),
                _buildDetailRow(
                  theme,
                  'Transaction Fee',
                  currencyFormat.format(transaction.fee),
                ),
                const Divider(height: 24),
                _buildDetailRow(
                  theme,
                  'Total',
                  currencyFormat.format(totalAmount),
                  isLarge: true,
                  color: semanticColor,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildInfoSection(theme, 'Category', transaction.category),
          const SizedBox(height: 16),
          _buildInfoSection(
            theme,
            'Account',
            account.name,
          ),
          const SizedBox(height: 16),
          _buildInfoSection(
            theme,
            'Date',
            dateFormat.format(transaction.timestamp),
          ),
          const SizedBox(height: 16),
          _buildInfoSection(
            theme,
            'Time',
            timeFormat.format(transaction.timestamp),
          ),
          if (transaction.balance != null) ...[
            const SizedBox(height: 16),
            _buildInfoSection(
              theme,
              'M-Pesa Balance After',
              currencyFormat.format(transaction.balance!),
            ),
          ],
          if (transaction.description != null &&
              transaction.description!.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Description',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                transaction.description!,
                style: theme.textTheme.bodyLarge,
              ),
            ),
          ],
          if (transaction.note != null && transaction.note!.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'M-Pesa Reference',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(transaction.note!, style: theme.textTheme.bodyLarge),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    ThemeData theme,
    String label,
    String value, {
    bool isLarge = false,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style:
              (isLarge ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        Text(
          value,
          style: (isLarge
                  ? theme.textTheme.headlineSmall
                  : theme.textTheme.bodyLarge)
              ?.copyWith(fontWeight: FontWeight.bold, color: color),
        ),
      ],
    );
  }

  Widget _buildInfoSection(ThemeData theme, String label, String value) {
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
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: const Text(
          'This transaction will be moved to Trash and permanently '
          'deleted after 3 days. You can restore it from Trash before then.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => _handleDelete(dialogContext),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDelete(BuildContext dialogContext) async {
    // Capture everything we need from context BEFORE any await or pop,
    // since the widget tree can change/dispose mid-async-gap.
    final rootNavigator = Navigator.of(context);
    final database = ref.read(databaseProvider);

    setState(() => _isDeleting = true);

    try {
      final transaction = await database.getTransactionById(widget.transactionId);
      final loanId = transaction.loanId;

      await database.trashTransaction(widget.transactionId);

      if (loanId != null) {
        await ref.read(loansProvider.notifier).refreshLoanStatus(loanId);
      }

      // Close dialog, then close the detail screen — exactly two pops,
      // and _isDeleting stops the reactive "not found" branch from
      // trying to pop a third time.
      Navigator.of(dialogContext).pop();
      rootNavigator.pop();

      if (mounted) {
        showAppSnackBar(
          context,
          'Transaction moved to Trash',
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => database.restoreTransaction(widget.transactionId),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isDeleting = false);
        Navigator.of(dialogContext).pop();
        showAppSnackBar(context, 'Failed to move transaction to Trash: $e',
            error: true);
      }
    }
  }
}

class _DetailData {
  final Transaction transaction;
  final String categoryIcon;
  final Account account;

  _DetailData({
    required this.transaction,
    required this.categoryIcon,
    required this.account,
  });
}
