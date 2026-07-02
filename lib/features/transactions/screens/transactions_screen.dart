import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/transactions/providers/transaction_filters_provider.dart';
import 'package:smartpesa/features/transactions/providers/filtered_transactions_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/features/transactions/screens/transaction_detail_screen.dart';
import 'package:smartpesa/features/transactions/widgets/month_picker.dart';
import 'package:smartpesa/features/transactions/widgets/transaction_filters_sheet.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groupedTransactions = ref.watch(groupedTransactionsProvider);
    final filters = ref.watch(transactionFiltersProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return Builder(
      builder: (parentContext) => Scaffold(
        appBar: AppBar(
          title: const Text('Transactions'),
          leading: IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(parentContext).openDrawer(),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Header with search and filter
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search transactions...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(
                                          transactionFiltersProvider.notifier,
                                        )
                                        .updateSearchText('');
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        onChanged: (value) {
                          ref
                              .read(transactionFiltersProvider.notifier)
                              .updateSearchText(value);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Filter button with badge
                    Badge(
                      isLabelVisible: filters.hasActiveFilters,
                      child: IconButton.filledTonal(
                        icon: const Icon(Icons.filter_list),
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => const TransactionFiltersSheet(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Month picker
              const MonthPicker(),

              const SizedBox(height: 8),

              // Transaction list
              Expanded(
                child: categoriesAsync.when(
                  data: (categories) {
                    final categoryMap = {
                      for (var c in categories) c.name: c.icon,
                    };

                    if (groupedTransactions.isEmpty) {
                      return _buildEmptyState(context, filters);
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: groupedTransactions.length,
                      itemBuilder: (context, index) {
                        final group = groupedTransactions[index];
                        return _buildDateGroup(context, group, categoryMap);
                      },
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => _buildEmptyState(context, filters),
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: _buildFABs(context),
      ),
    );
  }

  Widget _buildDateGroup(
    BuildContext context,
    DailyTransactionGroup group,
    Map<String, String> categoryMap,
  ) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );
    final dateFormat = DateFormat('EEEE, d MMMM'); // "Monday, 31 March"

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Date group header
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dateFormat.format(group.date),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                currencyFormat.format(group.netAmount),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: group.netAmount >= 0 ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
        ),

        // Transactions for this date
        ...group.transactions.map((txn) {
          final categoryIcon = categoryMap[txn.category] ?? 'more_horiz';
          return _buildTransactionRow(context, txn, categoryIcon);
        }),

        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildTransactionRow(
    BuildContext context,
    dynamic transaction,
    String categoryIcon,
  ) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );

    // Amount shown = amount + fee combined
    final totalAmount = transaction.amount + transaction.fee;
    final isIncome = transaction.type == 'income';

    final amountColor = isIncome ? Colors.green : Colors.red;
    final arrowIcon = isIncome ? Icons.arrow_downward : Icons.arrow_upward;

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                TransactionDetailScreen(transactionId: transaction.id),
          ),
        );
      },
      child: Padding(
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
                  // Category as title
                  Text(
                    transaction.category,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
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
                Icon(arrowIcon, size: 16, color: amountColor),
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
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, TransactionFilters filters) {
    final theme = Theme.of(context);

    String message;
    String subtitle;

    if (filters.searchText.isNotEmpty) {
      message = 'No results found';
      subtitle = 'Try a different search term';
    } else if (filters.hasActiveFilters) {
      message = 'No matching transactions';
      subtitle = 'Try adjusting your filters';
    } else if (filters.selectedMonth != null) {
      final monthFormat = DateFormat('MMMM yyyy');
      message =
          'No transactions in ${monthFormat.format(filters.selectedMonth!)}';
      subtitle = 'Add a transaction to get started';
    } else {
      message = 'No transactions yet';
      subtitle = 'Add a transaction to get started';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.7,
                ),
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
          backgroundColor: const Color(0xFF1D9E75), // M-Pesa green
          heroTag: 'transactions_paste_mpesa',
          child: const Icon(Icons.content_paste),
        ),
        const SizedBox(height: 16),
        // Primary FAB - Add transaction manually
        FloatingActionButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
            );
          },
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          heroTag: 'transactions_add_transaction',
          child: const Icon(Icons.add),
        ),
      ],
    );
  }
}
