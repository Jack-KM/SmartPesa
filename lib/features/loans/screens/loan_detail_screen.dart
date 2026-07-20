import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/loans/providers/loans_provider.dart';
import 'package:smartpesa/features/loans/widgets/repayment_sheet.dart';
import 'package:smartpesa/features/loans/widgets/interest_sheet.dart';

import 'package:smartpesa/features/loans/screens/add_loan_screen.dart';

class LoanDetailScreen extends ConsumerWidget {
  final Loan loan;

  const LoanDetailScreen({super.key, required this.loan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);
    final dateTimeFormat = DateFormat('EEE, dd MMM yyyy • HH:mm');
    final isLent = loan.direction == 'lent';

    final transactionsAsync = ref.watch(loanTransactionsProvider(loan.id));
    final summaryAsync = ref.watch(loanSummaryProvider(loan.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(loan.counterpartyName),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AddLoanScreen(loan: loan),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _confirmDelete(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Loan summary card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: isLent
                              ? Colors.green.withValues(alpha: 0.2)
                              : Colors.orange.withValues(alpha: 0.2),
                          child: Icon(
                            isLent ? Icons.arrow_upward : Icons.arrow_downward,
                            color: isLent ? Colors.green : Colors.orange,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isLent ? 'Lent to' : 'Borrowed from',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                loan.counterpartyName,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (loan.status == 'settled')
                          Chip(
                            label: const Text('Settled'),
                            backgroundColor: Colors.green.withValues(alpha: 0.2),
                            labelStyle: TextStyle(
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 32),
                    summaryAsync.when(
                      data: (summary) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildDetailRow(
                            'Principal (disbursed)',
                            currencyFormat.format(summary.disbursed),
                            theme,
                          ),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                            'Repaid',
                            currencyFormat.format(summary.repaid),
                            theme,
                          ),
                          const SizedBox(height: 8),
                          _buildDetailRow(
                            summary.overpaid > 0
                                ? 'Overpaid — owed back'
                                : 'Total Owed',
                            currencyFormat.format(
                              summary.overpaid > 0
                                  ? summary.overpaid
                                  : summary.outstanding,
                            ),
                            theme,
                            isTotal: true,
                          ),
                        ],
                      ),
                      loading: () => const LinearProgressIndicator(),
                      error: (_, _) => const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 8),
                    _buildDetailRow(
                      'Start Date',
                      dateTimeFormat.format(loan.startDate),
                      theme,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Progress card
            summaryAsync.when(
              data: (summary) {
                final disbursed = summary.disbursed;
                final repaid = summary.repaid;
                final progress = disbursed > 0 ? repaid / disbursed : 1.0;
                final outstanding = summary.outstanding;
                final overpaid = summary.overpaid;

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Repayment Progress',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (!summary.isSettled)
                              Text(
                                '${(progress * 100).toStringAsFixed(0)}%',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: progress.clamp(0.0, 1.0),
                          backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                          minHeight: 8,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Repaid: ${currencyFormat.format(repaid)}',
                              style: theme.textTheme.bodyMedium,
                            ),
                            if (outstanding > 0)
                              Text(
                                'Remaining: ${currencyFormat.format(outstanding)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.error,
                                  fontWeight: FontWeight.w500,
                                ),
                              )
                            else if (overpaid > 0)
                              Text(
                                'Overpaid: ${currencyFormat.format(overpaid)}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                ),
              ),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),

            // Action buttons (only for active loans)
            if (loan.status == 'active')
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _showRepaymentSheet(context, loan),
                      icon: const Icon(Icons.payment),
                      label: const Text('Log Repayment'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _showInterestSheet(context, loan),
                      icon: const Icon(Icons.trending_up),
                      label: const Text('Log Interest'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 24),

            // Transaction history
            Text(
              'Transaction History',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            transactionsAsync.when(
              data: (transactions) {
                if (transactions.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No transactions yet',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                // Sort transactions by timestamp (newest first)
                final sortedTransactions = List<Transaction>.from(transactions)
                  ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

                return Column(
                  children: sortedTransactions
                      .map((tx) => _buildTransactionCard(tx, theme, currencyFormat, dateTimeFormat))
                      .toList(),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Error loading transactions: $error'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, ThemeData theme, {bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: isTotal ? FontWeight.bold : null,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionCard(
    Transaction tx,
    ThemeData theme,
    NumberFormat currencyFormat,
    DateFormat dateTimeFormat,
  ) {
    IconData icon;
    Color iconColor;
    String title;

    switch (tx.category) {
      case 'Loan Given':
        icon = Icons.arrow_upward;
        iconColor = Colors.orange;
        title = 'Loan Disbursed';
        break;
      case 'Loan Received':
        icon = Icons.arrow_downward;
        iconColor = Colors.green;
        title = 'Loan Received';
        break;
      case 'Loan Repayment Received':
        icon = Icons.arrow_downward;
        iconColor = Colors.green;
        title = 'Repayment Received';
        break;
      case 'Loan Repayment Made':
        icon = Icons.arrow_upward;
        iconColor = Colors.orange;
        title = 'Repayment Made';
        break;
      case 'Interest Received':
        icon = Icons.trending_up;
        iconColor = Colors.green;
        title = 'Interest Received';
        break;
      case 'Interest Paid':
        icon = Icons.trending_down;
        iconColor = Colors.orange;
        title = 'Interest Paid';
        break;
      default:
        icon = Icons.swap_horiz;
        iconColor = Colors.grey;
        title = tx.category;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: iconColor.withValues(alpha: 0.2),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Text(
          title,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Text(dateTimeFormat.format(tx.timestamp)),
        trailing: Text(
          currencyFormat.format(tx.amount),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: tx.type == 'income' ? Colors.green : Colors.red,
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Loan'),
        content: const Text(
          'Delete this loan and all related transactions? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await ref.read(loansProvider.notifier).deleteLoan(loan.id);
              if (context.mounted) {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showRepaymentSheet(BuildContext context, Loan loan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => RepaymentSheet(loan: loan),
    );
  }

  void _showInterestSheet(BuildContext context, Loan loan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => InterestSheet(loan: loan),
    );
  }
}
