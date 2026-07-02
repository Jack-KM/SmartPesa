import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:drift/drift.dart';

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

    // Create repayment transaction
    final isLent = loan.direction == 'lent';
    final category = isLent ? 'Loan Repayment Received' : 'Loan Repayment Made';
    final type = isLent ? 'income' : 'expense';
    final noteText = isLent
        ? 'Repayment from ${loan.counterpartyName}'
        : 'Repayment to ${loan.counterpartyName}';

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

    // Check if loan is fully repaid
    final totalRepaid = await db.getTotalRepaidForLoan(loanId);
    final totalOwed = loan.principalAmount + loan.interestAmount;

    if (totalRepaid >= totalOwed) {
      // Update loan status to settled
      await db.updateLoan(
        loan.copyWith(status: 'settled'),
      );
    }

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

  Future<void> deleteLoan(int loanId) async {
    final db = ref.read(databaseProvider);
    await db.deleteLoan(loanId);
    await refresh();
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
