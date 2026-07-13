import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/fuliza/providers/fuliza_provider.dart';

class FulizaScreen extends ConsumerWidget {
  const FulizaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selectedMonth = ref.watch(fulizaMonthProvider);
    final summaryAsync = ref.watch(fulizaSummaryProvider);
    final transactionsAsync = ref.watch(fulizaTransactionsProvider);
    final repaymentsAsync = ref.watch(fulizaRepaymentsProvider);

    final currencyFmt = NumberFormat.currency(symbol: 'KES ', decimalDigits: 2);
    final dateFmt = DateFormat('EEE, dd MMM • HH:mm');

    return Scaffold(
      appBar: AppBar(title: const Text('Fuliza')),
      body: Column(
        children: [
          // ── Month picker ──
          _buildMonthPicker(context, ref, selectedMonth, theme),
          const Divider(height: 1),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                // ── Outstanding balance card ──
                summaryAsync.when(
                  data: (summary) => _buildOutstandingCard(theme, summary, currencyFmt),
                  loading: () => _buildLoadingCard(theme),
                  error: (_, _) => const SizedBox.shrink(),
                ),

                // ── Monthly stats grid ──
                summaryAsync.when(
                  data: (summary) => _buildStatsGrid(theme, summary, currencyFmt),
                  loading: () => const SizedBox(height: 120),
                  error: (_, _) => const SizedBox.shrink(),
                ),

                // ── Fees by category ──
                _buildFeesByCategory(ref, theme, currencyFmt),

                const SizedBox(height: 16),

                // ── Transaction list header ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    'FULIZA TRANSACTIONS',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),

                // ── Transaction list ──
                transactionsAsync.when(
                  data: (transactions) {
                    if (transactions.isEmpty) {
                      return _buildEmptyState(theme);
                    }
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: transactions.length,
                      itemBuilder: (context, index) {
                        return _buildTransactionCard(
                          transactions[index], theme, currencyFmt, dateFmt,
                        );
                      },
                    );
                  },
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (e, _) => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Error: $e'),
                  ),
                ),

                // ── Repayments section ──
                repaymentsAsync.when(
                  data: (repayments) {
                    if (repayments.isEmpty) return const SizedBox.shrink();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                          child: Text(
                            'REPAYMENTS',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        ...repayments.map(
                          (r) => _buildRepaymentCard(
                            r, theme, currencyFmt, dateFmt,
                          ),
                        ),
                      ],
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // MONTH PICKER
  // ──────────────────────────────────────────────────

  Widget _buildMonthPicker(
    BuildContext context, WidgetRef ref, DateTime month, ThemeData theme,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              ref.read(fulizaMonthProvider.notifier).state =
                  DateTime(month.year, month.month - 1);
            },
          ),
          Text(
            DateFormat('MMMM yyyy').format(month),
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () {
              final now = DateTime.now();
              final next = DateTime(month.year, month.month + 1);
              if (next.isBefore(DateTime(now.year, now.month + 1))) {
                ref.read(fulizaMonthProvider.notifier).state = next;
              }
            },
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // OUTSTANDING BALANCE CARD
  // ──────────────────────────────────────────────────

  Widget _buildOutstandingCard(
    ThemeData theme, FulizaSummary summary, NumberFormat fmt,
  ) {
    final outstanding = summary.currentOutstanding ?? 0;
    final hasDebt = outstanding > 0;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: hasDebt
              ? [
                  AppColors.error.withValues(alpha: 0.15),
                  AppColors.error.withValues(alpha: 0.05),
                ]
              : [
                  AppColors.success.withValues(alpha: 0.15),
                  AppColors.success.withValues(alpha: 0.05),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasDebt
              ? AppColors.error.withValues(alpha: 0.2)
              : AppColors.success.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                hasDebt ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                size: 20,
                color: hasDebt ? AppColors.error : AppColors.success,
              ),
              const SizedBox(width: 8),
              Text(
                'Current Outstanding',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            fmt.format(outstanding),
            style: theme.textTheme.displaySmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: hasDebt ? AppColors.error : AppColors.success,
            ),
          ),
          if (hasDebt) ...[
            const SizedBox(height: 8),
            Text(
              'Repay to avoid daily charges',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.error.withValues(alpha: 0.7),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingCard(ThemeData theme) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Center(child: CircularProgressIndicator()),
    );
  }

  // ──────────────────────────────────────────────────
  // STATS GRID
  // ──────────────────────────────────────────────────

  Widget _buildStatsGrid(
    ThemeData theme, FulizaSummary summary, NumberFormat fmt,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  theme,
                  label: 'Borrowed',
                  value: fmt.format(summary.totalBorrowed),
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  theme,
                  label: 'Access Fees',
                  value: fmt.format(summary.totalAccessFees),
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  theme,
                  label: 'Calculated Charges',
                  value: fmt.format(summary.totalCalculatedCharges),
                  icon: Icons.calculate_rounded,
                  color: AppColors.error,
                  subtitle: 'Outstanding - Borrowed',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  theme,
                  label: 'Repaid',
                  value: fmt.format(summary.totalRepaid),
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Transaction count
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.swap_horiz_rounded, size: 16,
                    color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Text(
                  '${summary.transactionCount} Fuliza transaction${summary.transactionCount == 1 ? '' : 's'} this month',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    ThemeData theme, {
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // FEES BY CATEGORY
  // ──────────────────────────────────────────────────

  Widget _buildFeesByCategory(WidgetRef ref, ThemeData theme, NumberFormat fmt) {
    final feesByCategoryAsync = ref.watch(fulizaFeesByCategoryProvider);

    return feesByCategoryAsync.when(
      data: (feesByCategory) {
        if (feesByCategory.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'FEES BY CATEGORY',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              ...feesByCategory.entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.warning,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.key,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        fmt.format(entry.value),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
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
            Icons.account_balance_wallet_rounded,
            size: 56,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No Fuliza Transactions',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Fuliza transactions will appear here\nwhen you paste M-Pesa messages',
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
    final fulizaFee = _extractFulizaFee(note);
    final fulizaOutstanding = _extractFulizaOutstanding(note);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.bolt_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tx.category,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        dateFmt.format(tx.timestamp),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  fmt.format(tx.amount),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

            // Fuliza details row
            if (fulizaFee > 0 || fulizaOutstanding != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    if (fulizaFee > 0) ...[
                      _buildDetailChip(theme, 'Access Fee', fmt.format(fulizaFee), AppColors.warning),
                      const SizedBox(width: 12),
                    ],
                    if (fulizaOutstanding != null)
                      _buildDetailChip(theme, 'Outstanding', fmt.format(fulizaOutstanding), AppColors.error),
                  ],
                ),
              ),
            ],

            // Note (cleaned)
            if (note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _cleanNote(note),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // REPAYMENT CARD
  // ──────────────────────────────────────────────────

  Widget _buildRepaymentCard(
    FulizaRepayment repayment, ThemeData theme, NumberFormat fmt, DateFormat dateFmt,
  ) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.arrow_upward_rounded,
                size: 18,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Fuliza Repayment',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    dateFmt.format(repayment.timestamp),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fmt.format(repayment.amount),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.success,
                  ),
                ),
                if (repayment.outstandingAfter >= 0)
                  Text(
                    'Outstanding ${fmt.format(repayment.outstandingAfter)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailChip(
    ThemeData theme, String label, String value, Color color,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ── Helpers ──

  double _extractFulizaFee(String note) {
    final match = RegExp(r'\[FulizaFee:([\d.]+)\]').firstMatch(note);
    return double.tryParse(match?.group(1) ?? '0') ?? 0.0;
  }

  double? _extractFulizaOutstanding(String note) {
    final match = RegExp(r'\[FulizaOutstanding:([\d.]+)\]').firstMatch(note);
    return double.tryParse(match?.group(1) ?? '');
  }

  String _cleanNote(String note) {
    return note
        .replaceAll(RegExp(r'\[Ref:[A-Z0-9]+\]'), '')
        .replaceAll(RegExp(r'\[FulizaFee:[\d.]+\]'), '')
        .replaceAll(RegExp(r'\[FulizaOutstanding:[\d.]+\]'), '')
        .replaceAll(RegExp(r'\[FulizaAmount:[\d.]+\]'), '')
        .replaceAll(' • ', ' · ')
        .trim();
  }
}
