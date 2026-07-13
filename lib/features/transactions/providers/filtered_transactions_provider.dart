import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_filters_provider.dart';

/// Filtered transactions based on current filters.
///
/// Applies filters in this order:
/// 1. Month range
/// 2. Search text (category name, note, counterparty)
/// 3. Transaction type (income / expense)
/// 4. Category IDs (mapped to category names)
/// 5. Account IDs
///
/// Results are sorted newest-first.
final filteredTransactionsProvider = Provider<List<Transaction>>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);
  final filters = ref.watch(transactionFiltersProvider);
  final categoriesAsync = ref.watch(categoriesProvider);

  return transactionsAsync.when(
    data: (transactions) {
      if (transactions.isEmpty) return const [];

      // Build a set of selected category names from IDs
      // so we can match against Transaction.category (stored as string).
      final selectedCategoryNames = _resolveCategoryNames(
        categoryIds: filters.categoryIds,
        categoriesAsync: categoriesAsync,
      );

      var filtered = transactions;

      // 1. Filter by selected month
      if (filters.selectedMonth != null) {
        final monthStart = DateTime(
          filters.selectedMonth!.year,
          filters.selectedMonth!.month,
        );
        final monthEnd = DateTime(
          filters.selectedMonth!.year,
          filters.selectedMonth!.month + 1,
        );

        filtered = filtered.where((txn) {
          return !txn.timestamp.isBefore(monthStart) &&
              txn.timestamp.isBefore(monthEnd);
        }).toList();
      }

      // 2. Apply search filter (category name + note)
      if (filters.searchText.isNotEmpty) {
        final query = filters.searchText.toLowerCase();
        filtered = filtered.where((txn) {
          return txn.category.toLowerCase().contains(query) ||
              txn.header.toLowerCase().contains(query) ||
              (txn.description?.toLowerCase().contains(query) ?? false) ||
              (txn.note?.toLowerCase().contains(query) ?? false);
        }).toList();
      }

      // 3. Apply transaction type filter
      if (filters.transactionTypes.isNotEmpty) {
        final types = filters.transactionTypes;
        filtered = filtered.where((txn) => types.contains(txn.type)).toList();
      }

      // 4. Apply category filter (ID → name mapping)
      if (selectedCategoryNames.isNotEmpty) {
        filtered = filtered
            .where((txn) => selectedCategoryNames.contains(txn.category))
            .toList();
      }

      // 5. Apply account filter
      if (filters.accountIds.isNotEmpty) {
        final accounts = filters.accountIds;
        filtered =
            filtered.where((txn) => accounts.contains(txn.accountId)).toList();
      }

      // Sort newest first
      filtered.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      return filtered;
    },
    loading: () => const [],
    error: (_, _) => const [],
  );
});

/// Resolves a set of category IDs into their display names.
///
/// Returns an empty set if:
/// - [categoryIds] is empty (no filter active)
/// - Categories haven't loaded yet (loading / error state)
Set<String> _resolveCategoryNames({
  required Set<int> categoryIds,
  required AsyncValue<List<Category>> categoriesAsync,
}) {
  if (categoryIds.isEmpty) return const {};

  return categoriesAsync.whenOrNull(
        data: (categories) {
          final nameById = {for (final c in categories) c.id: c.name};
          return categoryIds
              .where(nameById.containsKey)
              .map((id) => nameById[id]!)
              .toSet();
        },
      ) ??
      const {};
}

// ──────────────────────────────────────────────────
// GROUPED TRANSACTIONS
// ──────────────────────────────────────────────────

/// A group of transactions that occurred on the same date,
/// with a pre-calculated net amount for the day.
class DailyTransactionGroup {
  final DateTime date;
  final List<Transaction> transactions;
  final double netAmount;

  const DailyTransactionGroup({
    required this.date,
    required this.transactions,
    required this.netAmount,
  });
}

/// Transactions grouped by date (newest first) for list display.
///
/// Each group includes a [DailyTransactionGroup.netAmount] that
/// sums income and subtracts expenses (including fees) for that day.
final groupedTransactionsProvider =
    Provider<List<DailyTransactionGroup>>((ref) {
  final filtered = ref.watch(filteredTransactionsProvider);

  if (filtered.isEmpty) return const [];

  // Group transactions by calendar date
  final Map<DateTime, List<Transaction>> groups = {};

  for (final txn in filtered) {
    final dateKey = DateTime(
      txn.timestamp.year,
      txn.timestamp.month,
      txn.timestamp.day,
    );
    (groups[dateKey] ??= []).add(txn);
  }

  // Build group objects with net amounts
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

  // Sort newest day first
  result.sort((a, b) => b.date.compareTo(a.date));

  return result;
});
