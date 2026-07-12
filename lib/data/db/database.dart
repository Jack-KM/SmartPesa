import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:smartpesa/data/db/tables.dart';
import 'package:smartpesa/data/db/fuliza_repayments_table.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [Accounts, Transactions, Categories, Budgets, Loans, FulizaRepayments],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  // Test constructor for in-memory database
  AppDatabase.forTestingInternal(super.e);

  @override
  int get schemaVersion => 6;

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
        // Insert Fuliza + additional default categories
        await _insertFulizaCategories();
        await _insertAdditionalCategories();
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
        if (from < 4) {
          // Add color column to categories
          await m.addColumn(categories, categories.color);

          // Update existing categories with default colors
          await _updateExistingCategoriesWithColors();

          // Add new Fuliza categories
          await _insertFulizaCategories();

          // Add more default categories
          await _insertAdditionalCategories();
        }
        if (from < 5) {
          // Add name, icon and categories columns to budgets
          await m.addColumn(budgets, budgets.name);
          await m.addColumn(budgets, budgets.icon);
          await m.addColumn(budgets, budgets.categories);

          // Backfill existing single-category budgets
          final existing = await select(budgets).get();
          for (final budget in existing) {
            await (update(budgets)..where((b) => b.id.equals(budget.id))).write(
              BudgetsCompanion(
                name: Value(budget.category),
                categories: Value(budget.category),
              ),
            );
          }
        }
        if (from < 6) {
          // Add FulizaRepayments table so Fuliza loan repayments are tracked
          // separately from regular transactions (prevents double-entry).
          await m.createTable(fulizaRepayments);
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _insertDefaultCategories() async {
    final defaultCategories = [
      // Expense categories
      ('Food & Dining', 'restaurant', 'expense', 0xFF4CAF50),
      ('Transport', 'directions_bus', 'expense', 0xFF2196F3),
      ('Shopping', 'shopping_cart', 'expense', 0xFFE91E63),
      ('Bills & Utilities', 'receipt_long', 'expense', 0xFFFF5722),
      ('Entertainment', 'movie', 'expense', 0xFF673AB7),
      ('Healthcare', 'local_hospital', 'expense', 0xFFF44336),
      ('Education', 'school', 'expense', 0xFF3F51B5),
      ('Personal Care', 'face', 'expense', 0xFFFF4081),
      ('Other Expenses', 'more_horiz', 'expense', 0xFF9E9E9E),

      // Income categories
      ('Salary', 'payments', 'income', 0xFF4CAF50),
      ('Business', 'business', 'income', 0xFF2196F3),
      ('Gifts', 'card_giftcard', 'income', 0xFFFFC107),
      ('Other Income', 'attach_money', 'income', 0xFF9E9E9E),

      // Loan categories
      ('Loan Given', 'arrow_upward', 'expense', 0xFF607D8B),
      ('Loan Received', 'arrow_downward', 'income', 0xFF795548),
      ('Loan Repayment Received', 'arrow_downward', 'income', 0xFF4CAF50),
      ('Loan Repayment Made', 'arrow_upward', 'expense', 0xFFFF6F00),
      ('Interest Received', 'trending_up', 'income', 0xFF009688),
      ('Interest Paid', 'trending_down', 'expense', 0xFF455A64),
    ];

    for (final (name, icon, type, color) in defaultCategories) {
      await into(categories).insert(
        CategoriesCompanion.insert(
          name: name,
          icon: icon,
          type: type,
          color: Value(color),
        ),
      );
    }
  }

  Future<void> _updateExistingCategoriesWithColors() async {
    final existingCategories = await select(categories).get();

    for (final category in existingCategories) {
      if (category.color == null) {
        final defaultColor =
            category.type == 'income' ? 0xFF4CAF50 : 0xFF2196F3;
        await (update(categories)..where((c) => c.id.equals(category.id))).write(
          CategoriesCompanion(color: Value(defaultColor)),
        );
      }
    }
  }

  Future<void> _insertFulizaCategories() async {
    final fulizaCategories = [
      ('Fuliza Repayment', 'bolt', 'expense', 0xFFFF6F00),
      ('Fuliza Auto-Repayment', 'flash_on', 'expense', 0xFFFF8F00),
      ('Fuliza Access Fee', 'receipt', 'expense', 0xFFFFA000),
    ];

    for (final (name, icon, type, color) in fulizaCategories) {
      final existing = await (select(categories)
            ..where((c) => c.name.equals(name)))
          .getSingleOrNull();

      if (existing == null) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            name: name,
            icon: icon,
            type: type,
            color: Value(color),
          ),
        );
      }
    }
  }

  Future<void> _insertAdditionalCategories() async {
    final additionalCategories = [
      ('Fuel', 'local_gas_station', 'expense', 0xFF795548),
      ('Internet & Airtime', 'wifi', 'expense', 0xFF00BCD4),
      ('Insurance', 'security', 'expense', 0xFF455A64),
      ('Savings', 'savings', 'expense', 0xFF009688),
      ('Investment', 'trending_up', 'expense', 0xFF4CAF50),
      ('Rent', 'home', 'expense', 0xFF9C27B0),
      ('Freelance', 'work', 'income', 0xFF00BCD4),
      ('Investment Returns', 'trending_up', 'income', 0xFF673AB7),
      ('Rental Income', 'home', 'income', 0xFF9C27B0),
      ('Refunds', 'undo', 'income', 0xFFFF9800),
      ('Side Hustle', 'attach_money', 'income', 0xFF4CAF50),
      ('Loan Received', 'account_balance', 'income', 0xFF795548),
      ('Interest Earned', 'savings', 'income', 0xFF009688),
      ('Dining Out', 'restaurant', 'expense', 0xFFFF9800),
      ('Gifts & Donations', 'card_giftcard', 'expense', 0xFFFFC107),
    ];

    for (final (name, icon, type, color) in additionalCategories) {
      final existing = await (select(categories)
            ..where((c) => c.name.equals(name)))
          .getSingleOrNull();

      if (existing == null) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            name: name,
            icon: icon,
            type: type,
            color: Value(color),
          ),
        );
      }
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
    TransactionsCompanion transaction,
  ) async {
    // Insert the transaction
    final id = await into(transactions).insert(transaction);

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

  // Fuliza repayments (tracked separately from transactions)
  Future<int> insertFulizaRepayment(FulizaRepaymentsCompanion repayment) {
    return into(fulizaRepayments).insert(repayment);
  }

  Future<List<FulizaRepayment>> getAllFulizaRepayments() {
    return select(fulizaRepayments).get();
  }

  Future<List<FulizaRepayment>> getFulizaRepaymentsForPeriod(
    DateTime start,
    DateTime end,
  ) {
    return (select(fulizaRepayments)
          ..where((r) => r.timestamp.isBiggerOrEqualValue(start))
          ..where((r) => r.timestamp.isSmallerOrEqualValue(end)))
        .get();
  }

  Future<FulizaRepayment?> getLatestFulizaRepayment() {
    return (select(fulizaRepayments)
          ..orderBy([(r) => OrderingTerm.desc(r.timestamp)])
          ..limit(1))
        .getSingleOrNull();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'smartpesa.sqlite'));
    return NativeDatabase(file);
  });
}
