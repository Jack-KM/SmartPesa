import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class TransactionDetailScreen extends ConsumerWidget {
  final int transactionId;

  const TransactionDetailScreen({super.key, required this.transactionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaction Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              // Fetch the transaction to edit
              final transactionsAsync = ref.read(transactionsProvider);
              final transactions = transactionsAsync.value;

              if (transactions == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Loading transactions...')),
                );
                return;
              }

              final matches = transactions.where((t) => t.id == transactionId);

              if (matches.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Transaction not found')),
                );
                return;
              }

              final transaction = matches.first;
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AddTransactionScreen(transaction: transaction),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () {
              _showDeleteConfirmation(context, ref);
            },
          ),
        ],
      ),
      body: transactionsAsync.when(
        data: (transactions) {
          // Check if transaction still exists (handles deletion case)
          final matches = transactions.where((t) => t.id == transactionId);
          if (matches.isEmpty) {
            // Transaction was deleted, navigate back
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            });
            return const Center(
              child: Text('Transaction not found'),
            );
          }

          final transaction = matches.first;

          return categoriesAsync.when(
            data: (categories) {
              final categoryMap = {for (var c in categories) c.name: c.icon};
              final categoryIcon = categoryMap[transaction.category] ?? 'more_horiz';

              return accountsAsync.when(
                data: (accounts) {
                  // Safely handle missing account
                  final accountMatches = accounts.where((a) => a.id == transaction.accountId);
                  if (accountMatches.isEmpty) {
                    return const Center(child: Text('Account not found'));
                  }
                  final account = accountMatches.first;

                  return _buildContent(context, theme, transaction, categoryIcon, account);
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const Center(child: Text('Error loading account')),
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Center(child: Text('Error loading categories')),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Transaction not found')),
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
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 2);
    final dateFormat = DateFormat('EEEE, MMMM d, yyyy'); // "Monday, March 25, 2026"
    final timeFormat = DateFormat('h:mm a'); // "5:27 PM"

    final isIncome = transaction.type == 'income';
    final totalAmount = transaction.amount + transaction.fee;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category icon and name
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
                  transaction.category,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isIncome ? 'Income' : 'Expense',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isIncome ? Colors.green : Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Amount breakdown card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                // Amount
                _buildDetailRow(
                  theme,
                  'Amount',
                  currencyFormat.format(transaction.amount),
                  isLarge: true,
                ),
                const SizedBox(height: 12),

                // Transaction fee (SEPARATE from amount)
                _buildDetailRow(
                  theme,
                  'Transaction Fee',
                  currencyFormat.format(transaction.fee),
                ),
                const Divider(height: 24),

                // Total
                _buildDetailRow(
                  theme,
                  'Total',
                  currencyFormat.format(totalAmount),
                  isLarge: true,
                  color: isIncome ? Colors.green : Colors.red,
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Transaction details
          _buildInfoSection(theme, 'Account', account.name),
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

          if (transaction.note != null && transaction.note!.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Note',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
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
                transaction.note!,
                style: theme.textTheme.bodyLarge,
              ),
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
          style: (isLarge ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: (isLarge ? theme.textTheme.headlineSmall : theme.textTheme.bodyLarge)?.copyWith(
            fontWeight: FontWeight.bold,
            color: color,
          ),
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
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  void _showDeleteConfirmation(BuildContext context, WidgetRef ref) async {
    // Check if context is still mounted before showing dialog
    if (!context.mounted) return;

    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final database = ref.read(databaseProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Transaction'),
        content: const Text('Are you sure you want to delete this transaction? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await database.deleteTransaction(transactionId);

    // Show snack bar before navigating away
    scaffoldMessenger.showSnackBar(
      const SnackBar(
        content: Text('Transaction deleted'),
        duration: Duration(seconds: 2),
      ),
    );

    // Navigate away after snack bar duration completes
    await Future.delayed(const Duration(seconds: 2));
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }
}
