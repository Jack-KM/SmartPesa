import 'package:flutter_riverpod/legacy.dart';

/// Filters state for the transactions list screen
class TransactionFilters {
  final String searchText;
  final DateTime? selectedMonth; // null = show all months
  final Set<String> transactionTypes; // 'income', 'expense'
  final Set<int> categoryIds;
  final Set<int> accountIds;

  const TransactionFilters({
    this.searchText = '',
    this.selectedMonth, // Defaults to null (show all)
    this.transactionTypes = const {},
    this.categoryIds = const {},
    this.accountIds = const {},
  });

  TransactionFilters copyWith({
    String? searchText,
    DateTime? selectedMonth,
    bool clearMonth = false,
    Set<String>? transactionTypes,
    Set<int>? categoryIds,
    Set<int>? accountIds,
  }) {
    return TransactionFilters(
      searchText: searchText ?? this.searchText,
      selectedMonth: clearMonth ? null : (selectedMonth ?? this.selectedMonth),
      transactionTypes: transactionTypes ?? this.transactionTypes,
      categoryIds: categoryIds ?? this.categoryIds,
      accountIds: accountIds ?? this.accountIds,
    );
  }

  /// Whether any filters are active (excluding month, which is always selected)
  bool get hasActiveFilters =>
      searchText.isNotEmpty ||
      transactionTypes.isNotEmpty ||
      categoryIds.isNotEmpty ||
      accountIds.isNotEmpty;
}

/// Notifier for transaction filters
class TransactionFiltersNotifier extends StateNotifier<TransactionFilters> {
  TransactionFiltersNotifier()
      : super(const TransactionFilters(
          selectedMonth: null, // Default to showing all months
        ));

  void updateSearchText(String text) {
    state = state.copyWith(searchText: text);
  }

  void setMonth(DateTime? month) {
    state = state.copyWith(
      selectedMonth: month,
      clearMonth: month == null,
    );
  }

  void showAllMonths() {
    state = state.copyWith(clearMonth: true);
  }

  void toggleTransactionType(String type) {
    final updated = Set<String>.from(state.transactionTypes);
    if (updated.contains(type)) {
      updated.remove(type);
    } else {
      updated.add(type);
    }
    state = state.copyWith(transactionTypes: updated);
  }

  /// Replaces the active transaction-type filter set.
  /// Pass an empty set to clear the type filter (e.g. the "All" chip).
  void setTransactionTypes(Set<String> types) {
    state = state.copyWith(transactionTypes: types);
  }

  void toggleCategory(int categoryId) {
    final updated = Set<int>.from(state.categoryIds);
    if (updated.contains(categoryId)) {
      updated.remove(categoryId);
    } else {
      updated.add(categoryId);
    }
    state = state.copyWith(categoryIds: updated);
  }

  void toggleAccount(int accountId) {
    final updated = Set<int>.from(state.accountIds);
    if (updated.contains(accountId)) {
      updated.remove(accountId);
    } else {
      updated.add(accountId);
    }
    state = state.copyWith(accountIds: updated);
  }

  void clearFilters() {
    state = state.copyWith(
      searchText: '',
      transactionTypes: {},
      categoryIds: {},
      accountIds: {},
    );
  }
}

/// Provider for transaction filters state
final transactionFiltersProvider =
    StateNotifierProvider<TransactionFiltersNotifier, TransactionFilters>((ref) {
  return TransactionFiltersNotifier();
});
