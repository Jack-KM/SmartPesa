import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

/// Selected month/year for transaction costs view
final transactionCostsMonthProvider = StateProvider<DateTime>((ref) {
  return DateTime.now();
});

/// All transactions with fees in the selected month
final transactionCostsProvider = FutureProvider<List<Transaction>>((ref) async {
  final db = ref.watch(databaseProvider);
  final selectedMonth = ref.watch(transactionCostsMonthProvider);

  final startDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
  final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0, 23, 59, 59);

  return db.getTransactionCostsForPeriod(startDate, endDate);
});

/// Total regular M-Pesa fees (Transaction cost) in the selected month
final totalFeesProvider = FutureProvider<double>((ref) async {
  final db = ref.watch(databaseProvider);
  final selectedMonth = ref.watch(transactionCostsMonthProvider);

  final startDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
  final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0, 23, 59, 59);

  return db.getTotalFeesForPeriod(startDate, endDate);
});

// ── Fuliza-specific providers ──────────────────────────────────

/// Transactions that used Fuliza in the selected month.
/// Identified by note containing [FulizaFee:...] tag.
final fulizaTransactionsProvider = FutureProvider<List<Transaction>>((ref) async {
  final transactions = await ref.watch(transactionCostsProvider.future);
  return transactions.where((tx) {
    final note = tx.note ?? '';
    return note.contains('[FulizaFee:');
  }).toList();
});

/// Total Fuliza access fees in the selected month.
/// Extracted from [FulizaFee:X.XX] tags in transaction notes.
final totalFulizaFeesProvider = FutureProvider<double>((ref) async {
  final fulizaTransactions = await ref.watch(fulizaTransactionsProvider.future);
  double total = 0.0;
  for (final tx in fulizaTransactions) {
    total += _extractFulizaFee(tx.note ?? '');
  }
  return total;
});

/// Latest Fuliza outstanding balance (from the most recent Fuliza transaction).
final fulizaOutstandingProvider = FutureProvider<double?>((ref) async {
  final fulizaTransactions = await ref.watch(fulizaTransactionsProvider.future);
  if (fulizaTransactions.isEmpty) return null;

  // Sort by timestamp descending to get the most recent
  final sorted = List<Transaction>.from(fulizaTransactions)
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

  return _extractFulizaOutstanding(sorted.first.note ?? '');
});

/// Fees grouped by account (regular M-Pesa fees only, excludes Fuliza access fees)
final feesByAccountProvider = FutureProvider<Map<String, double>>((ref) async {
  final transactions = await ref.watch(transactionCostsProvider.future);
  final accounts = await ref.watch(accountsProvider.future);

  final accountMap = {for (var a in accounts) a.id: a.name};
  final feesByAccount = <String, double>{};

  for (final tx in transactions) {
    final accountName = accountMap[tx.accountId] ?? 'Unknown';
    // Only count the regular fee, not the Fuliza access fee
    feesByAccount[accountName] = (feesByAccount[accountName] ?? 0.0) + tx.fee;
  }

  return feesByAccount;
});

/// Fees grouped by category (regular M-Pesa fees only)
final feesByCategoryProvider = FutureProvider<Map<String, double>>((ref) async {
  final transactions = await ref.watch(transactionCostsProvider.future);

  final feesByCategory = <String, double>{};

  for (final tx in transactions) {
    feesByCategory[tx.category] = (feesByCategory[tx.category] ?? 0.0) + tx.fee;
  }

  return feesByCategory;
});

/// Fuliza fees grouped by category
final fulizaFeesByCategoryProvider = FutureProvider<Map<String, double>>((ref) async {
  final fulizaTransactions = await ref.watch(fulizaTransactionsProvider.future);

  final feesByCategory = <String, double>{};

  for (final tx in fulizaTransactions) {
    final fulizaFee = _extractFulizaFee(tx.note ?? '');
    if (fulizaFee > 0) {
      feesByCategory[tx.category] = (feesByCategory[tx.category] ?? 0.0) + fulizaFee;
    }
  }

  return feesByCategory;
});

// ── Helpers ────────────────────────────────────────────────────

/// Extract Fuliza access fee from note tag: [FulizaFee:0.50]
double _extractFulizaFee(String note) {
  final match = RegExp(r'\[FulizaFee:([\d.]+)\]').firstMatch(note);
  if (match == null) return 0.0;
  return double.tryParse(match.group(1) ?? '0') ?? 0.0;
}

/// Extract Fuliza outstanding balance from note tag: [FulizaOutstanding:710.32]
double? _extractFulizaOutstanding(String note) {
  final match = RegExp(r'\[FulizaOutstanding:([\d.]+)\]').firstMatch(note);
  if (match == null) return null;
  return double.tryParse(match.group(1) ?? '');
}
