import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transaction_costs/providers/transaction_costs_provider.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';

class TransactionCostsScreen extends ConsumerWidget {
  const TransactionCostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selectedMonth = ref.watch(transactionCostsMonthProvider);
    final transactionsAsync = ref.watch(transactionCostsProvider);
    final totalFeesAsync = ref.watch(totalFeesProvider);
    final feesByAccountAsync = ref.watch(feesByAccountProvider);

    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);
    final dateTimeFormat = DateFormat('EEE, dd MMM • HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Transaction Costs')),
      body: SafeArea(
        child: Column(
          children: [
            _buildMonthPicker(context, ref, selectedMonth, theme),
            const Divider(height: 1),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 100),
                children: [
                  // ── Total fees summary ──
                  totalFeesAsync.when(
                    data: (totalFees) => _buildTotalFeesCard(
                      theme, totalFees, selectedMonth, currencyFormat,
                    ),
                    loading: () => _buildLoadingCard(theme),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                  // ── Fees by account ──
                  feesByAccountAsync.when(
                    data: (feesByAccount) => _buildFeesByAccount(
                      theme, feesByAccount, currencyFormat,
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                  const Divider(height: 1),

                  // ── Transaction list header ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      'Fee Transactions',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),

                  // ── Transactions list ──
                  transactionsAsync.when(
                    data: (transactions) {
                      if (transactions.isEmpty) {
                        return _buildEmptyState(theme);
                      }
                      final sorted = List<Transaction>.from(transactions)
                        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: sorted.length,
                        itemBuilder: (context, index) {
                          return _buildTransactionCard(
                            sorted[index], theme, currencyFormat, dateTimeFormat,
                          );
                        },
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, _) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Error loading transactions: $error'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _buildFABs(context),
    );
  }

  // ──────────────────────────────────────────────────
  // MONTH PICKER
  // ──────────────────────────────────────────────────

  Widget _buildMonthPicker(
    BuildContext context, WidgetRef ref, DateTime selectedMonth, ThemeData theme,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              ref.read(transactionCostsMonthProvider.notifier).state = DateTime(
                selectedMonth.year, selectedMonth.month - 1,
              );
            },
          ),
          Text(
            DateFormat('MMMM yyyy').format(selectedMonth),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () {
              final now = DateTime.now();
              final nextMonth = DateTime(selectedMonth.year, selectedMonth.month + 1);
              if (nextMonth.isBefore(DateTime(now.year, now.month + 1))) {
                ref.read(transactionCostsMonthProvider.notifier).state = nextMonth;
              }
            },
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // TOTAL FEES CARD
  // ──────────────────────────────────────────────────

  Widget _buildTotalFeesCard(
    ThemeData theme, double totalFees, DateTime month, NumberFormat fmt,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.15),
        ),
      ),
      child: Column(
        children: [
          Text(
            'Total M-Pesa Fees',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            fmt.format(totalFees),
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('MMMM yyyy').format(month),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }



  // ──────────────────────────────────────────────────
  // FEES BY ACCOUNT
  // ──────────────────────────────────────────────────

  Widget _buildFeesByAccount(
    ThemeData theme, Map<String, double> feesByAccount, NumberFormat fmt,
  ) {
    if (feesByAccount.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BREAKDOWN BY ACCOUNT',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: feesByAccount.entries.map((entry) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 14,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${entry.key}: ${fmt.format(entry.value)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // EMPTY STATE
  // ──────────────────────────────────────────────────

  Widget _buildEmptyState(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        children: [
          Icon(
            Icons.check_circle_outline_rounded,
            size: 64,
            color: AppColors.success.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text(
            'No Transaction Fees',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'You had no transaction fees this month',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // TRANSACTION CARD
  // ──────────────────────────────────────────────────

  Widget _buildTransactionCard(
    Transaction tx, ThemeData theme, NumberFormat fmt, DateFormat dateFmt,
  ) {
    final note = tx.note ?? '';
    final hasFuliza = note.contains('[FulizaFee:');
    final fulizaFee = _extractFulizaFee(note);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: hasFuliza
              ? AppColors.warning.withValues(alpha: 0.12)
              : theme.colorScheme.errorContainer,
          child: Icon(
            hasFuliza ? Icons.bolt_rounded : Icons.money_off_rounded,
            color: hasFuliza ? AppColors.warning : theme.colorScheme.error,
            size: 20,
          ),
        ),
        title: Text(
          tx.category,
          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateFmt.format(tx.timestamp)),
            if (note.isNotEmpty && !note.startsWith('['))
              Text(
                _cleanNoteForDisplay(note),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (tx.fee > 0)
              Text(
                fmt.format(tx.fee),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.error,
                ),
              ),
            if (hasFuliza && fulizaFee > 0) ...[
              const SizedBox(height: 2),
              Text(
                '+ ${fmt.format(fulizaFee)} fuliza',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // FABs
  // ──────────────────────────────────────────────────

  Widget _buildFABs(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        FloatingActionButton.small(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(autoPaste: true),
              ),
            );
          },
          backgroundColor: Theme.of(context).colorScheme.secondary,
          foregroundColor: Theme.of(context).colorScheme.onSecondary,
          heroTag: 'paste_mpesa_fab',
          tooltip: 'Paste M-Pesa',
          child: const Icon(Icons.content_paste_rounded),
        ),
        const SizedBox(height: 12),
        FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(),
              ),
            );
          },
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          heroTag: 'add_transaction_fab',
          tooltip: 'Add Transaction',
          child: const Icon(Icons.add),
        ),
      ],
    );
  }

  // ── Helpers ──

  double _extractFulizaFee(String note) {
    final match = RegExp(r'\[FulizaFee:([\d.]+)\]').firstMatch(note);
    if (match == null) return 0.0;
    return double.tryParse(match.group(1) ?? '0') ?? 0.0;
  }

  String _cleanNoteForDisplay(String note) {
    return note
        .replaceAll(RegExp(r'\[Ref:[A-Z0-9]+\]'), '')
        .replaceAll(RegExp(r'\[FulizaFee:[\d.]+\]'), '')
        .replaceAll(RegExp(r'\[FulizaOutstanding:[\d.]+\]'), '')
        .replaceAll(' • ', ' · ')
        .trim();
  }
}
