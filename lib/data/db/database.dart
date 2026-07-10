import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:smartpesa/data/db/tables.dart';
import 'package:smartpesa/core/services/notification_service.dart';

part 'database.g.dart';

@DriftDatabase(tables: [Accounts, Transactions, Categories, Budgets, Loans])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  // Test constructor for in-memory database
  AppDatabase.forTestingInternal(QueryExecutor e) : super(e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();

        // Insert default M-Pesa account
        await into(accounts).insert(
          AccountsCompanion.insert(
            name: 'M-Pesa',
            type: 'mpesa',
          ),
        );

        // Insert default categories
        await _insertDefaultCategories();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 2) {
          // Add budgets table for schema version 2
          await m.createTable(budgets);
        }
        if (from < 3) {
          // Add loans table for schema version 3
          await m.createTable(loans);
          // Add loan-related categories
          await _insertLoanCategories();
        }
      },
    );
  }

  Future<void> _insertDefaultCategories() async {
    final defaultCategories = [
      // Expense categories
      ('Food & Dining', 'restaurant', 'expense'),
      ('Transport', 'directions_bus', 'expense'),
      ('Shopping', 'shopping_cart', 'expense'),
      ('Bills & Utilities', 'receipt_long', 'expense'),
      ('Entertainment', 'movie', 'expense'),
      ('Healthcare', 'local_hospital', 'expense'),
      ('Education', 'school', 'expense'),
      ('Personal Care', 'face', 'expense'),
      ('Other Expenses', 'more_horiz', 'expense'),

      // Income categories
      ('Salary', 'payments', 'income'),
      ('Business', 'business', 'income'),
      ('Gifts', 'card_giftcard', 'income'),
      ('Other Income', 'attach_money', 'income'),

      // Loan categories
      ('Loan Given', 'arrow_upward', 'expense'),
      ('Loan Received', 'arrow_downward', 'income'),
      ('Loan Repayment Received', 'arrow_downward', 'income'),
      ('Loan Repayment Made', 'arrow_upward', 'expense'),
      ('Interest Received', 'trending_up', 'income'),
      ('Interest Paid', 'trending_down', 'expense'),
    ];

    for (final (name, icon, type) in defaultCategories) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: name,
          icon: icon,
          type: type,
        ),
      );
    }
  }

  Future<void> _insertLoanCategories() async {
    final loanCategories = [
      ('Loan Given', 'arrow_upward', 'expense'),
      ('Loan Received', 'arrow_downward', 'income'),
      ('Loan Repayment Received', 'arrow_downward', 'income'),
      ('Loan Repayment Made', 'arrow_upward', 'expense'),
      ('Interest Received', 'trending_up', 'income'),
      ('Interest Paid', 'trending_down', 'expense'),
    ];

    for (final (name, icon, type) in loanCategories) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: name,
          icon: icon,
          type: type,
        ),
      );
    }
  }

  // Transaction queries
  Future<List<Transaction>> getAllTransactions() {
    return select(transactions).get();
  }

  Future<Transaction> getTransactionById(int id) {
    return (select(transactions)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<int> insertTransaction(
    TransactionsCompanion transaction, {
    NotificationService? notificationService,
  }) async {
    // Insert the transaction
    final id = await into(transactions).insert(transaction);

    // Show notification after successful insert
    if (notificationService != null) {
      // Extract transaction details for notification
      final amount = transaction.amount.value;
      final type = transaction.type.value; // 'income' or 'expense'
      final note = transaction.note.value;
      final category = transaction.category.value;

      // Determine notification content
      final typeCapitalized = type == 'income' ? 'Income' : 'Expense';
      final counterparty = note?.isNotEmpty == true ? note : category;

      await notificationService.showTransactionSaved(
        type: typeCapitalized,
        amount: amount,
        counterparty: counterparty,
      );
    }

    return id;
  }

  Future<bool> updateTransaction(Transaction transaction) {
    return update(transactions).replace(transaction);
  }

  Future<int> deleteTransaction(int id) {
    return (delete(transactions)..where((t) => t.id.equals(id))).go();
  }

  // Account queries
  Future<List<Account>> getAllAccounts() {
    return select(accounts).get();
  }

  Future<Account?> getMPesaAccount() async {
    final results = await (select(accounts)
          ..where((a) => a.type.equals('mpesa'))
          ..limit(1))
        .get();
    return results.isNotEmpty ? results.first : null;
  }

  // Category queries
  Future<List<Category>> getAllCategories() {
    return select(categories).get();
  }

  Future<List<Category>> getCategoriesByType(String type) {
    return (select(categories)..where((c) => c.type.equals(type))).get();
  }

  Future<int> insertCategory(CategoriesCompanion category) {
    return into(categories).insert(category);
  }

  Future<bool> updateCategory(Category category) {
    return update(categories).replace(category);
  }

  Future<int> deleteCategory(int id) {
    return (delete(categories)..where((c) => c.id.equals(id))).go();
  }

  // Budget queries
  Future<List<Budget>> getAllBudgets() {
    return select(budgets).get();
  }

  Future<int> insertBudget(BudgetsCompanion budget) {
    return into(budgets).insert(budget);
  }

  Future<bool> updateBudget(Budget budget) {
    return update(budgets).replace(budget);
  }

  Future<int> deleteBudget(int id) {
    return (delete(budgets)..where((b) => b.id.equals(id))).go();
  }

  // Loan queries
  Future<List<Loan>> getAllLoans() {
    return select(loans).get();
  }

  Future<List<Loan>> getActiveLoans() {
    return (select(loans)..where((l) => l.status.equals('active'))).get();
  }

  Future<Loan> getLoanById(int id) {
    return (select(loans)..where((l) => l.id.equals(id))).getSingle();
  }

  Future<int> insertLoan(LoansCompanion loan) {
    return into(loans).insert(loan);
  }

  Future<bool> updateLoan(Loan loan) {
    return update(loans).replace(loan);
  }

  Future<int> deleteLoan(int id) {
    return (delete(loans)..where((l) => l.id.equals(id))).go();
  }

  Future<void> deleteLoanWithTransactions(int loanId) async {
    await transaction(() async {
      await (delete(transactions)..where((t) => t.loanId.equals(loanId))).go();
      await (delete(loans)..where((l) => l.id.equals(loanId))).go();
    });
  }

  Future<Loan?> findActiveLoanByCounterpartyAndDirection(
    String counterpartyName,
    String direction,
  ) async {
    final matches = await (select(loans)
          ..where((l) => l.status.equals('active'))
          ..where((l) => l.direction.equals(direction))
          ..where((l) => l.counterpartyName.lower().equals(counterpartyName.toLowerCase()))
          ..limit(1))
        .get();
    return matches.isEmpty ? null : matches.first;
  }

  // Get all transactions related to a specific loan
  Future<List<Transaction>> getLoanTransactions(int loanId) {
    return (select(transactions)..where((t) => t.loanId.equals(loanId))).get();
  }

  // Calculate total paid toward a loan, including principal repayments and interest.
  Future<double> getTotalRepaidForLoan(int loanId) async {
    final loanTransactions = await (select(transactions)
          ..where((t) => t.loanId.equals(loanId))
          ..where((t) => t.category.isIn([
                'Loan Repayment Received',
                'Loan Repayment Made',
                'Interest Received',
                'Interest Paid',
              ])))
        .get();

    return loanTransactions.fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  Future<double> getTotalPrincipalRepaidForLoan(int loanId) async {
    final loanTransactions = await (select(transactions)
          ..where((t) => t.loanId.equals(loanId))
          ..where((t) => t.category.isIn([
                'Loan Repayment Received',
                'Loan Repayment Made',
              ])))
        .get();

    return loanTransactions.fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  // Get all transaction fees/costs for a period
  Future<List<Transaction>> getTransactionCostsForPeriod(
    DateTime startDate,
    DateTime endDate,
  ) {
    return (select(transactions)
          ..where((t) => t.timestamp.isBiggerOrEqualValue(startDate))
          ..where((t) => t.timestamp.isSmallerOrEqualValue(endDate))
          ..where((t) => t.fee.isBiggerThanValue(0.0)))
        .get();
  }

  // Get total fees for a period
  Future<double> getTotalFeesForPeriod(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final transactionsWithFees = await getTransactionCostsForPeriod(
      startDate,
      endDate,
    );

    return transactionsWithFees.fold<double>(0.0, (sum, t) => sum + t.fee);
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'smartpesa.sqlite'));
    return NativeDatabase(file);
  });
}
