import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

// Provider for selected month/year for transaction costs view
// null means "All Time" (default)
final transactionCostsMonthProvider = StateProvider<DateTime?>((ref) {
  return null; // Default to "All Time"
});

// Provider for transaction costs in the selected period
final transactionCostsProvider = FutureProvider<List<Transaction>>((ref) async {
  final db = ref.watch(databaseProvider);
  final selectedMonth = ref.watch(transactionCostsMonthProvider);

  if (selectedMonth == null) {
    // All time - get all transactions with fees
    final allTransactions = await db.select(db.transactions).get();
    return allTransactions.where((t) => t.fee > 0).toList();
  }

  // Specific month - get start and end of month
  final startDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
  final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0, 23, 59, 59);

  return db.getTransactionCostsForPeriod(startDate, endDate);
});

// Provider for total fees in the selected period
final totalFeesProvider = FutureProvider<double>((ref) async {
  final db = ref.watch(databaseProvider);
  final selectedMonth = ref.watch(transactionCostsMonthProvider);

  if (selectedMonth == null) {
    // All time - sum all transaction fees
    final allTransactions = await db.select(db.transactions).get();
    return allTransactions.fold<double>(0.0, (sum, t) => sum + t.fee);
  }

  // Specific month - get start and end of month
  final startDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
  final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0, 23, 59, 59);

  return db.getTotalFeesForPeriod(startDate, endDate);
});

// Provider for fees grouped by account
final feesByAccountProvider = FutureProvider<Map<String, double>>((ref) async {
  final transactionsAsync = await ref.watch(transactionCostsProvider.future);
  final accountsAsync = await ref.watch(accountsProvider.future);

  final accountMap = {for (var a in accountsAsync) a.id: a.name};
  final feesByAccount = <String, double>{};

  for (final tx in transactionsAsync) {
    final accountName = accountMap[tx.accountId] ?? 'Unknown';
    feesByAccount[accountName] = (feesByAccount[accountName] ?? 0.0) + tx.fee;
  }

  return feesByAccount;
});

// Provider for fees grouped by transaction type/category
final feesByCategoryProvider = FutureProvider<Map<String, double>>((ref) async {
  final transactionsAsync = await ref.watch(transactionCostsProvider.future);

  final feesByCategory = <String, double>{};

  for (final tx in transactionsAsync) {
    feesByCategory[tx.category] = (feesByCategory[tx.category] ?? 0.0) + tx.fee;
  }

  return feesByCategory;
});
