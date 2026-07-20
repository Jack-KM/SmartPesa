import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/loans/providers/loans_provider.dart';
import 'package:smartpesa/features/loans/screens/add_loan_screen.dart';
import 'package:smartpesa/features/loans/screens/loan_detail_screen.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/data/db/database.dart';

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loansAsync = ref.watch(loansProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Loans'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => _navigateToAddLoan(context),
            tooltip: 'Add Loan',
          ),
        ],
      ),
      body: SafeArea(
        child: loansAsync.when(
          data: (loans) {
            if (loans.isEmpty) {
              return _buildEmptyState(context, theme);
            }

            // Separate active and settled loans
            final activeLoans = loans.where((l) => l.status == 'active').toList();
            final settledLoans = loans.where((l) => l.status == 'settled').toList();

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (activeLoans.isNotEmpty) ...[
                  Text(
                    'Active Loans',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...activeLoans.map((loan) => _buildLoanCard(context, ref, loan, theme)),
                ],
                if (settledLoans.isNotEmpty) ...[
                  if (activeLoans.isNotEmpty) const SizedBox(height: 24),
                  Text(
                    'Settled Loans',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...settledLoans.map((loan) => _buildLoanCard(context, ref, loan, theme)),
                ],
              ],
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => Center(
            child: Text('Error loading loans: $error'),
          ),
        ),
      ),
      floatingActionButton: _buildFABs(context),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.handshake_outlined,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 24),
            Text(
              'No Loans Yet',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Track money borrowed and lent, repayments, and interest',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: () => _navigateToAddLoan(context),
              icon: const Icon(Icons.add),
              label: const Text('Add Your First Loan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoanCard(BuildContext context, WidgetRef ref, Loan loan, ThemeData theme) {
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);
    final dateFormat = DateFormat('dd MMM yyyy');
    final isLent = loan.direction == 'lent';

    // Derived, transaction-accurate summary (single source of truth).
    final summaryAsync = ref.watch(loanSummaryProvider(loan.id));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _navigateToLoanDetail(context, loan),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: isLent
                        ? Colors.green.withValues(alpha: 0.2)
                        : Colors.orange.withValues(alpha: 0.2),
                    child: Icon(
                      isLent ? Icons.arrow_upward : Icons.arrow_downward,
                      color: isLent ? Colors.green : Colors.orange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loan.counterpartyName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          isLent ? 'Lent to' : 'Borrowed from',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  summaryAsync.when(
                    data: (summary) {
                      final totalOwed = summary.disbursed;
                      final overpaid = summary.overpaid;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            currencyFormat.format(totalOwed),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (overpaid > 0)
                            Text(
                              'Overpaid by ${currencyFormat.format(overpaid)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.green,
                              ),
                            ),
                        ],
                      );
                    },
                    loading: () => const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              summaryAsync.when(
                data: (summary) {
                  final disbursed = summary.disbursed;
                  final repaid = summary.repaid;
                  final outstanding = summary.outstanding;
                  final overpaid = summary.overpaid;
                  final progress = disbursed > 0 ? repaid / disbursed : 1.0;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            summary.isSettled
                                ? (overpaid > 0
                                    ? 'Overpaid — they owe you ${currencyFormat.format(overpaid)}'
                                    : 'Settled')
                                : '${currencyFormat.format(repaid)} of ${currencyFormat.format(disbursed)} repaid',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (!summary.isSettled)
                            Text(
                              '${(progress * 100).toStringAsFixed(0)}%',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: progress.clamp(0.0, 1.0),
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      if (outstanding > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${currencyFormat.format(outstanding)} remaining',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ] else if (overpaid > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          'You owe them ${currencyFormat.format(overpaid)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.green,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  );
                },
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const SizedBox.shrink(),
              ),
              const SizedBox(height: 12),
              Text(
                'Started ${dateFormat.format(loan.startDate)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToAddLoan(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const AddLoanScreen(),
      ),
    );
  }

  void _navigateToLoanDetail(BuildContext context, Loan loan) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LoanDetailScreen(loan: loan),
      ),
    );
  }

  Widget _buildFABs(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        // Secondary FAB - Paste M-Pesa (smaller)
        FloatingActionButton.small(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(autoPaste: true),
              ),
            );
          },
          heroTag: 'paste_mpesa_fab',
          tooltip: 'Paste M-Pesa',
          child: const Icon(Icons.content_paste),
        ),
        const SizedBox(height: 12),
        // Primary FAB - Add Transaction (larger)
        FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(),
              ),
            );
          },
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          heroTag: 'add_transaction_fab',
          tooltip: 'Add Transaction',
          child: const Icon(Icons.add),
        ),
      ],
    );
  }
}
