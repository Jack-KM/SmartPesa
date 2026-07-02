import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_filters_provider.dart';

/// Filtered transactions based on current filters
final filteredTransactionsProvider = Provider<List<Transaction>>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);
  final filters = ref.watch(transactionFiltersProvider);

  return transactionsAsync.when(
    data: (transactions) {
      var filtered = transactions;

      // 1. Filter by selected month (skip if null = show all)
      if (filters.selectedMonth != null) {
        final monthStart = DateTime(filters.selectedMonth!.year, filters.selectedMonth!.month);
        final monthEnd = DateTime(filters.selectedMonth!.year, filters.selectedMonth!.month + 1);

        filtered = filtered.where((txn) {
          return txn.timestamp.isAfter(monthStart.subtract(const Duration(seconds: 1))) &&
              txn.timestamp.isBefore(monthEnd);
        }).toList();
      }

      // 2. Apply search filter (title/note/counterparty)
      if (filters.searchText.isNotEmpty) {
        final searchLower = filters.searchText.toLowerCase();
        filtered = filtered.where((txn) {
          final categoryLower = txn.category.toLowerCase();
          final noteLower = (txn.note ?? '').toLowerCase();
          return categoryLower.contains(searchLower) || noteLower.contains(searchLower);
        }).toList();
      }

      // 3. Apply transaction type filter
      if (filters.transactionTypes.isNotEmpty) {
        filtered = filtered.where((txn) {
          return filters.transactionTypes.contains(txn.type);
        }).toList();
      }

      // 4. Apply category filter
      if (filters.categoryIds.isNotEmpty) {
        // Since category is stored as string in transactions, we need to match by name
        // For now, we'll skip this filter since we'd need to load categories to map IDs to names
        // TODO: Enhance this when we have category lookup
      }

      // 5. Apply account filter
      if (filters.accountIds.isNotEmpty) {
        filtered = filtered.where((txn) {
          return filters.accountIds.contains(txn.accountId);
        }).toList();
      }

      // Sort by timestamp descending (newest first)
      filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      return filtered;
    },
    loading: () => [],
    error: (_, __) => [],
  );
});

/// Grouped transactions by date for UI display
class DailyTransactionGroup {
  final DateTime date;
  final List<Transaction> transactions;
  final double netAmount;

  DailyTransactionGroup({
    required this.date,
    required this.transactions,
    required this.netAmount,
  });
}

final groupedTransactionsProvider = Provider<List<DailyTransactionGroup>>((ref) {
  final filtered = ref.watch(filteredTransactionsProvider);

  // Group by date (ignoring time)
  final Map<DateTime, List<Transaction>> groups = {};

  for (final txn in filtered) {
    final dateKey = DateTime(txn.timestamp.year, txn.timestamp.month, txn.timestamp.day);
    groups.putIfAbsent(dateKey, () => []).add(txn);
  }

  // Calculate net amount per day and create group objects
  final result = groups.entries.map((entry) {
    double netAmount = 0;
    for (final txn in entry.value) {
      if (txn.type == 'income') {
        netAmount += txn.amount;
      } else {
        netAmount -= (txn.amount + txn.fee);
      }
    }

    return DailyTransactionGroup(
      date: entry.key,
      transactions: entry.value,
      netAmount: netAmount,
    );
  }).toList();

  // Sort by date descending (newest first)
  result.sort((a, b) => b.date.compareTo(a.date));

  return result;
});
