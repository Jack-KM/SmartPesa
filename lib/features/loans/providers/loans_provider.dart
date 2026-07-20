import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:drift/drift.dart';

const loanGivenCategory = 'Loan Given';
const loanReceivedCategory = 'Loan Received';
const loanRepaymentReceivedCategory = 'Loan Repayment Received';
const loanRepaymentMadeCategory = 'Loan Repayment Made';
const interestReceivedCategory = 'Interest Received';
const interestPaidCategory = 'Interest Paid';
const overpaymentUnallocatedCategory = 'Loan Overpayment - Unallocated';
const advancePaymentCategory = 'Advance Payment';

const loanCategories = {
  loanGivenCategory,
  loanReceivedCategory,
  loanRepaymentReceivedCategory,
  loanRepaymentMadeCategory,
  interestReceivedCategory,
  interestPaidCategory,
  overpaymentUnallocatedCategory,
  advancePaymentCategory,
};

bool isLoanCategory(String category) => loanCategories.contains(category);

String loanDirectionForCategory(String category) {
  return switch (category) {
    loanGivenCategory || loanRepaymentReceivedCategory || interestReceivedCategory || overpaymentUnallocatedCategory || advancePaymentCategory => 'lent',
    _ => 'borrowed',
  };
}

final loansProvider = AsyncNotifierProvider<LoansNotifier, List<Loan>>(
  LoansNotifier.new,
);

class LoansNotifier extends AsyncNotifier<List<Loan>> {
  @override
  Future<List<Loan>> build() async {
    final db = ref.read(databaseProvider);
    return db.getAllLoans();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final db = ref.read(databaseProvider);
      return db.getAllLoans();
    });
  }

  Future<void> createLoan({
    required String counterpartyName,
    required double principalAmount,
    required String direction,
    required double interestAmount,
    required DateTime startDate,
    required int accountId,
  }) async {
    final db = ref.read(databaseProvider);

    // Create the loan record
    final loanId = await db.insertLoan(
      LoansCompanion.insert(
        counterpartyName: counterpartyName,
        principalAmount: principalAmount,
        direction: direction,
        interestAmount: Value(interestAmount),
        startDate: startDate,
        status: 'active',
      ),
    );

    // Create corresponding transaction (disbursement or receipt)
    final isLent = direction == 'lent';
    final category = isLent ? 'Loan Given' : 'Loan Received';
    final type = isLent ? 'expense' : 'income';
    final noteText = isLent
        ? 'Loan to $counterpartyName'
        : 'Loan from $counterpartyName';

    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: principalAmount,
        fee: 0.0,
        category: category,
        type: type,
        timestamp: startDate,
        accountId: accountId,
        note: Value(noteText),
        isLoanRelated: Value(true),
        loanId: Value(loanId),
      ),
    );

    await refresh();
  }

  Future<void> logRepayment({
    required int loanId,
    required double amount,
    required DateTime timestamp,
    required int accountId,
  }) async {
    final db = ref.read(databaseProvider);
    final loan = await db.getLoanById(loanId);
    await _insertLoanRepayment(db, loan, amount, timestamp, accountId);
    await _refreshLoanStatus(db, loanId);
    await refresh();
  }

  Future<void> logInterest({
    required int loanId,
    required double amount,
    required DateTime timestamp,
    required int accountId,
  }) async {
    final db = ref.read(databaseProvider);
    final loan = await db.getLoanById(loanId);

    // Create interest transaction
    final isLent = loan.direction == 'lent';
    final category = isLent ? 'Interest Received' : 'Interest Paid';
    final type = isLent ? 'income' : 'expense';
    final noteText = isLent
        ? 'Interest from ${loan.counterpartyName}'
        : 'Interest to ${loan.counterpartyName}';

    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: amount,
        fee: 0.0,
        category: category,
        type: type,
        timestamp: timestamp,
        accountId: accountId,
        note: Value(noteText),
        isLoanRelated: Value(true),
        loanId: Value(loanId),
      ),
    );

    await refresh();
  }

  Future<void> updateLoan({
    required int loanId,
    required String counterpartyName,
    required double principalAmount,
    required String direction,
    required double interestAmount,
    required DateTime startDate,
    required int accountId,
  }) async {
    final db = ref.read(databaseProvider);
    final oldLoan = await db.getLoanById(loanId);

    await db.updateLoan(oldLoan.copyWith(
      counterpartyName: counterpartyName,
      principalAmount: principalAmount,
      direction: direction,
      interestAmount: interestAmount,
      startDate: startDate,
    ));

    final txs = await db.getLoanTransactions(loanId);
    final initial = txs.where((t) =>
        t.category == 'Loan Given' || t.category == 'Loan Received');
    if (initial.isNotEmpty) {
      final isLent = direction == 'lent';
      final tx = initial.first;
      await db.updateTransaction(tx.copyWith(
        amount: principalAmount,
        category: isLent ? 'Loan Given' : 'Loan Received',
        type: isLent ? 'expense' : 'income',
        timestamp: startDate,
        accountId: accountId,
        note: Value(isLent
            ? 'Loan to $counterpartyName'
            : 'Loan from $counterpartyName'),
      ));
    }

    await _refreshLoanStatus(db, loanId);
    await refresh();
  }

  Future<void> refreshLoanStatus(int loanId) async {
    final db = ref.read(databaseProvider);
    await _refreshLoanStatus(db, loanId);
    await refresh();
  }

  Future<void> deleteLoan(int loanId) async {
    final db = ref.read(databaseProvider);
    await db.deleteLoanWithTransactions(loanId);
    await refresh();
  }
}

/// Insert a repayment. If the amount exceeds the remaining principal,
/// checks if it can be allocated to expected interest. Any excess beyond
/// expected interest is marked as unallocated for user to manually allocate.
Future<void> _insertLoanRepayment(
  AppDatabase db,
  Loan loan,
  double amount,
  DateTime timestamp,
  int accountId,
) async {
  final isLent = loan.direction == 'lent';
  final summary = await db.getLoanSummary(loan.id);
  final totalRepaid = await db.getTotalPrincipalRepaidForLoan(loan.id);
  final remainingPrincipal = summary.disbursed - totalRepaid;

  if (amount > remainingPrincipal && remainingPrincipal > 0) {
    // Split the payment
    final principalPart = remainingPrincipal;
    final excessPart = amount - remainingPrincipal;

    // Record principal repayment (completes the loan principal)
    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: principalPart,
        fee: 0.0,
        category: isLent ? 'Loan Repayment Received' : 'Loan Repayment Made',
        type: isLent ? 'income' : 'expense',
        timestamp: timestamp,
        accountId: accountId,
        note: Value(isLent
            ? 'Repayment from ${loan.counterpartyName} (Principal completed)'
            : 'Repayment to ${loan.counterpartyName} (Principal completed)'),
        isLoanRelated: const Value(true),
        loanId: Value(loan.id),
      ),
    );

    // Check if excess can be allocated to expected interest
    final totalInterestPaid = await _getTotalInterestPaidForLoan(db, loan.id);
    final remainingInterest = loan.interestAmount - totalInterestPaid;

    if (remainingInterest > 0 && excessPart <= remainingInterest) {
      // Excess is within expected interest - auto-allocate to interest
      await db.insertTransaction(
        TransactionsCompanion.insert(
          amount: excessPart,
          fee: 0.0,
          category: isLent ? 'Interest Received' : 'Interest Paid',
          type: isLent ? 'income' : 'expense',
          timestamp: timestamp,
          accountId: accountId,
          note: Value(isLent
              ? 'Interest from ${loan.counterpartyName}'
              : 'Interest to ${loan.counterpartyName}'),
          isLoanRelated: const Value(true),
          loanId: Value(loan.id),
        ),
      );
    } else {
      // Overpayment: excess beyond expected interest or no interest defined
      // Create unallocated payment for user to manually allocate
      final overpaymentAmount = remainingInterest > 0
          ? (excessPart - remainingInterest)  // Excess beyond expected interest
          : excessPart;  // No interest defined, all excess is overpayment

      // If there's remaining interest and excess covers it, record that first
      if (remainingInterest > 0 && excessPart > remainingInterest) {
        await db.insertTransaction(
          TransactionsCompanion.insert(
            amount: remainingInterest,
            fee: 0.0,
            category: isLent ? 'Interest Received' : 'Interest Paid',
            type: isLent ? 'income' : 'expense',
            timestamp: timestamp,
            accountId: accountId,
            note: Value(isLent
                ? 'Interest from ${loan.counterpartyName}'
                : 'Interest to ${loan.counterpartyName}'),
            isLoanRelated: const Value(true),
            loanId: Value(loan.id),
          ),
        );
      }

      // Record the overpayment as unallocated
      await db.insertTransaction(
        TransactionsCompanion.insert(
          amount: overpaymentAmount,
          fee: 0.0,
          category: 'Loan Overpayment - Unallocated',
          type: isLent ? 'income' : 'expense',
          timestamp: timestamp,
          accountId: accountId,
          note: Value(
            'Overpayment from ${loan.counterpartyName} - Requires allocation. '
            'This payment exceeds the expected loan principal and interest. '
            'Please review and allocate as: Interest, Advance Payment, Gift, or Return.',
          ),
          isLoanRelated: const Value(true),
          loanId: Value(loan.id),
        ),
      );
    }
  } else {
    // Normal repayment within remaining principal
    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: amount,
        fee: 0.0,
        category: isLent ? 'Loan Repayment Received' : 'Loan Repayment Made',
        type: isLent ? 'income' : 'expense',
        timestamp: timestamp,
        accountId: accountId,
        note: Value(isLent
            ? 'Repayment from ${loan.counterpartyName}'
            : 'Repayment to ${loan.counterpartyName}'),
        isLoanRelated: const Value(true),
        loanId: Value(loan.id),
      ),
    );
  }
}

/// Get total interest paid for a loan (helper for overpayment detection)
Future<double> _getTotalInterestPaidForLoan(AppDatabase db, int loanId) async {
  final interestTransactions = await (db.select(db.transactions)
        ..where((t) => t.loanId.equals(loanId))
        ..where((t) => t.deletedAt.isNull())
        ..where((t) => t.category.isIn([
              'Interest Received',
              'Interest Paid',
            ])))
      .get();

  return interestTransactions.fold<double>(0.0, (sum, t) => sum + t.amount);
}

/// Recalculate and update loan status based on the derived transaction summary.
Future<void> _refreshLoanStatus(AppDatabase db, int loanId) async {
  final loan = await db.getLoanById(loanId);
  final summary = await db.getLoanSummary(loanId);
  final newStatus = summary.isSettled ? 'settled' : 'active';
  if (loan.status != newStatus) {
    await db.updateLoan(loan.copyWith(status: newStatus));
  }
}

// Provider for loan transactions (used in detail view)
final loanTransactionsProvider = FutureProvider.family<List<Transaction>, int>(
  (ref, loanId) async {
    final db = ref.read(databaseProvider);
    return db.getLoanTransactions(loanId);
  },
);

// Provider for total repaid for a loan
final totalRepaidProvider = FutureProvider.family<double, int>(
  (ref, loanId) async {
    final db = ref.read(databaseProvider);
    return db.getTotalRepaidForLoan(loanId);
  },
);

// Provider for the derived, transaction-accurate loan summary.
// This is the single source of truth for loan totals (handles overpayment).
final loanSummaryProvider = FutureProvider.family<LoanSummary, int>(
  (ref, loanId) async {
    final db = ref.read(databaseProvider);
    return db.getLoanSummary(loanId);
  },
);
