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

const loanCategories = {
  loanGivenCategory,
  loanReceivedCategory,
  loanRepaymentReceivedCategory,
  loanRepaymentMadeCategory,
  interestReceivedCategory,
  interestPaidCategory,
};

bool isLoanCategory(String category) => loanCategories.contains(category);

String loanDirectionForCategory(String category) {
  return switch (category) {
    loanGivenCategory || loanRepaymentReceivedCategory || interestReceivedCategory => 'lent',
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

/// Insert a repayment, splitting excess over remaining principal as interest.
Future<void> _insertLoanRepayment(
  AppDatabase db,
  Loan loan,
  double amount,
  DateTime timestamp,
  int accountId,
) async {
  final isLent = loan.direction == 'lent';
  final totalRepaid = await db.getTotalPrincipalRepaidForLoan(loan.id);
  final remainingPrincipal = loan.principalAmount - totalRepaid;

  if (amount > remainingPrincipal && remainingPrincipal > 0) {
    // Split: principal part + interest part
    final principalPart = remainingPrincipal;
    final interestPart = amount - remainingPrincipal;

    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: principalPart,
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

    await db.insertTransaction(
      TransactionsCompanion.insert(
        amount: interestPart,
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

/// Recalculate and update loan status based on total repayments.
Future<void> _refreshLoanStatus(AppDatabase db, int loanId) async {
  final loan = await db.getLoanById(loanId);
  final totalRepaid = await db.getTotalRepaidForLoan(loanId);
  final totalOwed = loan.principalAmount + loan.interestAmount;
  final newStatus = totalRepaid >= totalOwed ? 'settled' : 'active';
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
