import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

/// Selected month/year for Fuliza view
final fulizaMonthProvider = StateProvider<DateTime>((ref) {
  return DateTime.now();
});

// ── Core Fuliza Data ──────────────────────────────────────────

/// All transactions that used Fuliza in the selected month.
/// Identified by [FulizaFee:...] tag in the note.
final fulizaTransactionsProvider = FutureProvider<List<Transaction>>((
  ref,
) async {
  final month = ref.watch(fulizaMonthProvider);
  final allTransactions = await ref.watch(transactionsProvider.future);

  final startDate = DateTime(month.year, month.month, 1);
  final endDate = DateTime(month.year, month.month + 1);

  return allTransactions.where((tx) {
    final note = tx.note ?? '';
    if (!note.contains('[FulizaFee:')) return false;
    return tx.timestamp.isAfter(
          startDate.subtract(const Duration(seconds: 1)),
        ) &&
        tx.timestamp.isBefore(endDate);
  }).toList()..sort((a, b) => b.timestamp.compareTo(a.timestamp));
});

/// All Fuliza transactions across ALL time (for debt calculation).
final allFulizaTransactionsProvider = FutureProvider<List<Transaction>>((
  ref,
) async {
  final allTransactions = await ref.watch(transactionsProvider.future);
  return allTransactions.where((tx) {
      final note = tx.note ?? '';
      return note.contains('[FulizaFee:');
    }).toList()
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp)); // oldest first
});

/// Fuliza repayments recorded in the dedicated table for the selected month.
final fulizaRepaymentsProvider = FutureProvider<List<FulizaRepayment>>((
  ref,
) async {
  final month = ref.watch(fulizaMonthProvider);
  final database = ref.watch(databaseProvider);

  final startDate = DateTime(month.year, month.month, 1);
  final endDate = DateTime(month.year, month.month + 1);

  final repayments = await database.getFulizaRepaymentsForPeriod(
    startDate,
    endDate,
  );
  return repayments
    ..sort((a, b) => b.timestamp.compareTo(a.timestamp)); // newest first
});

/// All Fuliza repayments across ALL time (for debt calculation).
final allFulizaRepaymentsProvider = FutureProvider<List<FulizaRepayment>>((
  ref,
) async {
  final database = ref.watch(databaseProvider);
  final repayments = await database.getAllFulizaRepayments();
  return repayments
    ..sort((a, b) => a.timestamp.compareTo(b.timestamp)); // oldest first
});

// ── Calculated Metrics ────────────────────────────────────────

/// Summary statistics for Fuliza in the selected month.
class FulizaSummary {
  /// Total amount borrowed via Fuliza this month
  final double totalBorrowed;

  /// Total access fees charged this month (from SMS)
  final double totalAccessFees;

  /// Total calculated charges (outstanding - borrowed)
  /// This captures daily charges and other fees not in SMS
  final double totalCalculatedCharges;

  /// Current outstanding Fuliza balance (from most recent transaction)
  final double? currentOutstanding;

  /// Number of Fuliza transactions this month
  final int transactionCount;

  /// Total repaid towards Fuliza this month
  final double totalRepaid;

  const FulizaSummary({
    required this.totalBorrowed,
    required this.totalAccessFees,
    required this.totalCalculatedCharges,
    this.currentOutstanding,
    required this.transactionCount,
    required this.totalRepaid,
  });
}

final fulizaSummaryProvider = FutureProvider<FulizaSummary>((ref) async {
  final monthTransactions = await ref.watch(fulizaTransactionsProvider.future);
  final allTransactions = await ref.watch(allFulizaTransactionsProvider.future);
  final monthRepayments = await ref.watch(fulizaRepaymentsProvider.future);
  final allRepayments = await ref.watch(allFulizaRepaymentsProvider.future);

  double totalBorrowed = 0;
  double totalAccessFees = 0;
  double totalRepaid = 0;

  for (final tx in monthTransactions) {
    final note = tx.note ?? '';
    final fulizaFee = _extractFulizaFee(note);
    final fulizaAmount = _extractFulizaAmount(note);

    totalAccessFees += fulizaFee;

    // Check if this is a repayment transaction
    // Fuliza repayments have category "Fuliza Repayment" or "Fuliza Manual Repayment"
    final isRepayment =
        tx.category == 'Fuliza Repayment' ||
        tx.category == 'Fuliza Manual Repayment' ||
        note.contains('[FulizaRepayment:true]');

    if (isRepayment) {
      totalRepaid += tx.amount;
    } else {
      // This is a draw (borrowing) - use fulizaAmount if available, otherwise use transaction amount
      totalBorrowed += fulizaAmount > 0 ? fulizaAmount : tx.amount;
    }
  }

  // Add repayments stored in the dedicated FulizaRepayments table.
  for (final r in monthRepayments) {
    totalRepaid += r.amount;
  }

  // Current outstanding from the most recent Fuliza event (all time).
  double? currentOutstanding;
  DateTime? latestTs;
  if (allTransactions.isNotEmpty) {
    // Sort by timestamp descending to get the most recent
    final sorted = List<Transaction>.from(allTransactions)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final outstanding = _extractFulizaOutstanding(sorted.first.note ?? '');
    if (outstanding != null) {
      currentOutstanding = outstanding;
      latestTs = sorted.first.timestamp;
    }
  }
  for (final r in allRepayments) {
    if (latestTs == null || r.timestamp.isAfter(latestTs)) {
      currentOutstanding = r.outstandingAfter;
      latestTs = r.timestamp;
    }
  }

  // Calculate total charges:
  // Total charges = Current outstanding - (Total borrowed all time - Total repaid all time)
  // This captures daily charges, interest, and other fees not in SMS
  double totalCalculatedCharges = 0;
  if (currentOutstanding != null) {
    double allTimeBorrowed = 0;
    double allTimeRepaid = 0;
    double allTimeAccessFees = 0;

    for (final tx in allTransactions) {
      final note = tx.note ?? '';
      final fee = _extractFulizaFee(note);
      final amount = _extractFulizaAmount(note);
      allTimeAccessFees += fee;

      // Check if this is a repayment transaction
      final isRepayment =
          tx.category == 'Fuliza Repayment' ||
          tx.category == 'Fuliza Manual Repayment' ||
          note.contains('[FulizaRepayment:true]');

      if (isRepayment) {
        allTimeRepaid += tx.amount;
      } else {
        allTimeBorrowed += amount > 0 ? amount : tx.amount;
      }
    }

    // Add table-based repayments (all time) to the repaid total.
    for (final r in allRepayments) {
      allTimeRepaid += r.amount;
    }

    // Calculated charges = outstanding - (borrowed - repaid)
    // This is the "hidden" cost that accumulates
    final netDebt = allTimeBorrowed - allTimeRepaid;
    totalCalculatedCharges = currentOutstanding - netDebt;
    if (totalCalculatedCharges < 0) totalCalculatedCharges = 0;
  }

  return FulizaSummary(
    totalBorrowed: totalBorrowed,
    totalAccessFees: totalAccessFees,
    totalCalculatedCharges: totalCalculatedCharges,
    currentOutstanding: currentOutstanding,
    transactionCount: monthTransactions.length,
    totalRepaid: totalRepaid,
  );
});

/// Fuliza fees grouped by category for the selected month
final fulizaFeesByCategoryProvider = FutureProvider<Map<String, double>>((
  ref,
) async {
  final transactions = await ref.watch(fulizaTransactionsProvider.future);
  final feesByCategory = <String, double>{};

  for (final tx in transactions) {
    final fee = _extractFulizaFee(tx.note ?? '');
    if (fee > 0) {
      feesByCategory[tx.category] = (feesByCategory[tx.category] ?? 0.0) + fee;
    }
  }

  return feesByCategory;
});

// ── Helpers ────────────────────────────────────────────────────

double _extractFulizaFee(String note) {
  final match = RegExp(r'\[FulizaFee:([\d.]+)\]').firstMatch(note);
  if (match == null) return 0.0;
  return double.tryParse(match.group(1) ?? '0') ?? 0.0;
}

double _extractFulizaAmount(String note) {
  final match = RegExp(r'\[FulizaAmount:([\d.]+)\]').firstMatch(note);
  if (match == null) return 0.0;
  return double.tryParse(match.group(1) ?? '0') ?? 0.0;
}

double? _extractFulizaOutstanding(String note) {
  final match = RegExp(r'\[FulizaOutstanding:([\d.]+)\]').firstMatch(note);
  if (match == null) return null;
  return double.tryParse(match.group(1) ?? '');
}
