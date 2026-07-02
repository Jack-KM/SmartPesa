import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
      appBar: AppBar(
        title: const Text('Transaction Costs'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Period selector
            _buildPeriodSelector(context, ref, selectedMonth, theme),
            const Divider(height: 1),

            // Total fees summary
            totalFeesAsync.when(
              data: (totalFees) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                  child: Column(
                    children: [
                      Text(
                        'Total Fees',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        currencyFormat.format(totalFees),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getPeriodLabel(selectedMonth),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              },
              loading: () => Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                child: const Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),

            // Fees by account breakdown
            feesByAccountAsync.when(
              data: (feesByAccount) {
                if (feesByAccount.isEmpty) {
                  return const SizedBox.shrink();
                }

                return Container(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Breakdown by Account',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: feesByAccount.entries.map((entry) {
                          return Chip(
                            label: Text(
                              '${entry.key}: ${currencyFormat.format(entry.value)}',
                              style: theme.textTheme.bodySmall,
                            ),
                            backgroundColor: theme.colorScheme.surfaceContainerHighest,
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const Divider(height: 1),

            // Transactions list
            Expanded(
              child: transactionsAsync.when(
                data: (transactions) {
                  if (transactions.isEmpty) {
                    return _buildEmptyState(context, theme, selectedMonth);
                  }

                  // Sort transactions by timestamp (newest first)
                  final sortedTransactions = List<Transaction>.from(transactions)
                    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: sortedTransactions.length,
                    itemBuilder: (context, index) {
                      final tx = sortedTransactions[index];
                      return _buildTransactionCard(
                        tx,
                        theme,
                        currencyFormat,
                        dateTimeFormat,
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Error loading transactions: $error'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _buildFABs(context),
    );
  }

  String _getPeriodLabel(DateTime? selectedMonth) {
    if (selectedMonth == null) {
      return 'All Time';
    }
    return DateFormat('MMMM yyyy').format(selectedMonth);
  }

  Widget _buildPeriodSelector(
    BuildContext context,
    WidgetRef ref,
    DateTime? selectedMonth,
    ThemeData theme,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _showPeriodPicker(context, ref, selectedMonth),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: theme.colorScheme.outline),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Period',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _getPeriodLabel(selectedMonth),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selectedMonth != null)
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () {
                          ref.read(transactionCostsMonthProvider.notifier).state = null;
                        },
                        tooltip: 'Clear filter',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_drop_down,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPeriodPicker(BuildContext context, WidgetRef ref, DateTime? currentMonth) {
    showModalBottomSheet(
      context: context,
      builder: (context) => _PeriodPickerSheet(
        currentMonth: currentMonth,
        onPeriodSelected: (month) {
          ref.read(transactionCostsMonthProvider.notifier).state = month;
          Navigator.of(context).pop();
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme, DateTime? selectedMonth) {
    final period = selectedMonth == null ? 'for all time' : 'this month';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 80,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 24),
            Text(
              'No Transaction Fees',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'You had no transaction fees $period',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionCard(
    Transaction tx,
    ThemeData theme,
    NumberFormat currencyFormat,
    DateFormat dateTimeFormat,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.errorContainer,
          child: Icon(
            Icons.money_off,
            color: theme.colorScheme.error,
            size: 20,
          ),
        ),
        title: Text(
          tx.category,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dateTimeFormat.format(tx.timestamp)),
            if (tx.note != null && tx.note!.isNotEmpty)
              Text(
                tx.note!,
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
            Text(
              currencyFormat.format(tx.fee),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.error,
              ),
            ),
            Text(
              'fee',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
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

class _PeriodPickerSheet extends StatefulWidget {
  final DateTime? currentMonth;
  final Function(DateTime?) onPeriodSelected;

  const _PeriodPickerSheet({
    required this.currentMonth,
    required this.onPeriodSelected,
  });

  @override
  State<_PeriodPickerSheet> createState() => _PeriodPickerSheetState();
}

class _PeriodPickerSheetState extends State<_PeriodPickerSheet> {
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    _displayedMonth = widget.currentMonth ?? DateTime.now();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthFormat = DateFormat('MMMM yyyy');
    final now = DateTime.now();

    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Text(
            'Select Period',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),

          // All Time option
          ListTile(
            leading: Icon(
              Icons.all_inclusive,
              color: theme.colorScheme.primary,
            ),
            title: const Text('All Time'),
            subtitle: const Text('Show all transaction costs'),
            trailing: widget.currentMonth == null
                ? Icon(Icons.check, color: theme.colorScheme.primary)
                : null,
            tileColor: widget.currentMonth == null
                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.3)
                : null,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () => widget.onPeriodSelected(null),
          ),
          const SizedBox(height: 16),

          // Month selector
          Text(
            'Select Month',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),

          // Month navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _displayedMonth = DateTime(
                      _displayedMonth.year,
                      _displayedMonth.month - 1,
                    );
                  });
                },
              ),
              Text(
                monthFormat.format(_displayedMonth),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  final nextMonth = DateTime(
                    _displayedMonth.year,
                    _displayedMonth.month + 1,
                  );
                  // Don't allow navigating to future months
                  if (nextMonth.isBefore(DateTime(now.year, now.month + 1))) {
                    setState(() {
                      _displayedMonth = nextMonth;
                    });
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Select this month button
          FilledButton(
            onPressed: () => widget.onPeriodSelected(_displayedMonth),
            child: Text('Select ${monthFormat.format(_displayedMonth)}'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
