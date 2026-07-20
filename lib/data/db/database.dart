import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:smartpesa/data/db/tables.dart';
import 'package:smartpesa/data/db/fuliza_repayments_table.dart';

part 'database.g.dart';

/// Derived, always-accurate summary of a loan computed from its linked
/// transactions (the single source of truth). The stored [Loan.principalAmount]
/// is only a seed and is never used for display.
class LoanSummary {
  /// Total disbursed: sum of "Loan Given" + "Loan Received" transactions.
  final double disbursed;

  /// Total repaid: principal repayments + interest + overpayment + advance.
  final double repaid;

  /// Net balance = disbursed - repaid.
  /// Positive  => still owed by the borrower to the lender.
  /// Negative  => overpaid; the lender now owes the borrower |balance|.
  final double balance;

  const LoanSummary({
    required this.disbursed,
    required this.repaid,
    required this.balance,
  });

  /// Whether the loan is fully settled (no outstanding balance, allowing
  /// for floating point rounding).
  bool get isSettled => balance <= 0.005;

  /// Outstanding amount still owed by the borrower (0 when overpaid).
  double get outstanding => balance > 0 ? balance : 0.0;

  /// Amount the lender owes the borrower due to overpayment (0 otherwise).
  double get overpaid => balance < 0 ? -balance : 0.0;
}

@DriftDatabase(
  tables: [Accounts, Transactions, Categories, Budgets, Loans, FulizaRepayments, CategoryRules],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  // Test constructor for in-memory database
  AppDatabase.forTestingInternal(super.e);

  @override
  int get schemaVersion => 11;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();

        // Insert default accounts (M-Pesa green, Airtel orange, Cash blue)
        await _insertDefaultAccounts();

        // Insert default categories
        await _insertDefaultCategories();
        // Insert Fuliza + additional default categories
        await _insertFulizaCategories();
        await _insertAdditionalCategories();
        // Insert smart auto-categorization rules
        await _insertDefaultCategoryRules();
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
        if (from < 7) {
          // Add CategoryRules table and pre-seed smart Kenyan M-Pesa keyword rules
          await m.createTable(categoryRules);
          await _insertDefaultCategoryRules();
        }
        if (from < 8) {
          // Add human-friendly display fields + transfer linking to transactions.
          await m.addColumn(transactions, transactions.header);
          await m.addColumn(transactions, transactions.description);
          await m.addColumn(transactions, transactions.transferKey);
        }
        if (from < 9) {
          // Seed Airtel + Cash defaults for existing users (idempotent).
          await _insertDefaultAccountIfMissing('Airtel', 'airtel');
          await _insertDefaultAccountIfMissing('Cash', 'cash');
        }
        if (from < 10) {
          // Add soft-delete (trash) support to transactions.
          await m.addColumn(transactions, transactions.deletedAt);
        }
        if (from < 11) {
          // Add index on note column for faster M-Pesa ref code lookups
          // (duplicate detection during auto-capture).
          await customStatement(
            'CREATE INDEX IF NOT EXISTS idx_transactions_note ON transactions(note)',
          );
        }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _insertDefaultAccounts() async {
    const defaults = [
      ('M-Pesa', 'mpesa'),
      ('Airtel', 'airtel'),
      ('Cash', 'cash'),
    ];
    for (final (name, type) in defaults) {
      await into(accounts).insert(
        AccountsCompanion.insert(name: name, type: type),
      );
    }
  }

  /// Inserts a default account only if one with the same name doesn't already
  /// exist (used by migrations so existing users aren't doubled up).
  Future<void> _insertDefaultAccountIfMissing(String name, String type) async {
    final existing = await (select(accounts)
          ..where((a) => a.name.equals(name)))
        .getSingleOrNull();
    if (existing == null) {
      await into(accounts).insert(
        AccountsCompanion.insert(name: name, type: type),
      );
    }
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
      ('Transfer', 'swap_horiz', 'expense', 0xFF607D8B),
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
      ('Loan Overpayment - Unallocated', 'help_outline', 'income'),
      ('Advance Payment', 'schedule', 'income'),
    ];

    for (final (name, icon, type) in loanCategories) {
      final existing = await (select(categories)
            ..where((c) => c.name.equals(name)))
          .getSingleOrNull();

      if (existing == null) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            name: name,
            icon: icon,
            type: type,
          ),
        );
      }
    }
  }

  // Transaction queries
  /// All active (non-trashed) transactions, newest first.
  Future<List<Transaction>> getAllTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.timestamp)]))
        .get();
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

  /// Hard-deletes a transaction immediately (not recoverable).
  /// Prefer [trashTransaction] for user-initiated deletes.
  Future<int> deleteTransaction(int id) {
    return (delete(transactions)..where((t) => t.id.equals(id))).go();
  }

  /// Soft-deletes a transaction by moving it to Trash.
  /// It is permanently removed after the retention period (see [purgeTrashedTransactions]).
  Future<int> trashTransaction(int id) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      TransactionsCompanion(
        deletedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Restores a trashed transaction back to active.
  Future<int> restoreTransaction(int id) {
    return (update(transactions)..where((t) => t.id.equals(id))).write(
      const TransactionsCompanion(
        deletedAt: Value.absent(),
      ),
    );
  }

  /// Permanently deletes transactions that have been in Trash longer than
  /// [retention] (default 3 days).
  Future<int> purgeTrashedTransactions({
    Duration retention = const Duration(days: 3),
  }) {
    final cutoff = DateTime.now().subtract(retention);
    return (delete(transactions)
          ..where((t) => t.deletedAt.isNotNull())
          ..where((t) => t.deletedAt.isSmallerThanValue(cutoff)))
        .go();
  }

  /// Permanently deletes a single trashed transaction immediately.
  Future<int> permanentlyDeleteTransaction(int id) {
    return (delete(transactions)..where((t) => t.id.equals(id))).go();
  }

  /// All trashed transactions, oldest (closest to auto-delete) first.
  Future<List<Transaction>> getTrashedTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNotNull())
          ..orderBy([(t) => OrderingTerm.asc(t.deletedAt)]))
        .get();
  }

  /// Reactive stream of trashed transactions.
  Stream<List<Transaction>> watchTrashedTransactions() {
    return (select(transactions)
          ..where((t) => t.deletedAt.isNotNull())
          ..orderBy([(t) => OrderingTerm.asc(t.deletedAt)]))
        .watch();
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

  /// Check if a transaction with a given M-Pesa reference code exists.
  /// Used for duplicate detection during auto-capture.
  Future<bool> transactionExistsWithRef(String refCode) async {
    final tag = '[Ref:$refCode]';
    final results = await (select(transactions)
          ..where((t) => t.note.like('%$tag%'))
          ..limit(1))
        .get();
    return results.isNotEmpty;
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

  // Get all transactions related to a specific loan (excluding trashed)
  Future<List<Transaction>> getLoanTransactions(int loanId) {
    return (select(transactions)
          ..where((t) => t.loanId.equals(loanId))
          ..where((t) => t.deletedAt.isNull()))
        .get();
  }

  // Calculate total paid toward a loan, including principal repayments and interest.
  Future<double> getTotalRepaidForLoan(int loanId) async {
    final loanTransactions = await (select(transactions)
          ..where((t) => t.loanId.equals(loanId))
          ..where((t) => t.deletedAt.isNull())
          ..where((t) => t.category.isIn([
                'Loan Repayment Received',
                'Loan Repayment Made',
                'Interest Received',
                'Interest Paid',
                'Loan Overpayment - Unallocated',
                'Advance Payment',
              ])))
        .get();

    return loanTransactions.fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  /// Compute a loan's summary purely from its linked transactions.
  /// This is the single source of truth for display: it sums disbursements
  /// ("Loan Given"/"Loan Received") and subtracts everything repaid
  /// (repayments, interest, overpayment, advance). The resulting [LoanSummary]
  /// correctly handles overpayment by reporting a negative balance, which the
  /// UI interprets as the lender now owing the borrower.
  Future<LoanSummary> getLoanSummary(int loanId) async {
    final loanTransactions = await (select(transactions)
          ..where((t) => t.loanId.equals(loanId))
          ..where((t) => t.deletedAt.isNull()))
        .get();

    final disbursed = loanTransactions
        .where((t) =>
            t.category == 'Loan Given' || t.category == 'Loan Received')
        .fold<double>(0.0, (sum, t) => sum + t.amount);

    final repaid = loanTransactions
        .where((t) => const {
              'Loan Repayment Received',
              'Loan Repayment Made',
              'Interest Received',
              'Interest Paid',
              'Loan Overpayment - Unallocated',
              'Advance Payment',
            }.contains(t.category))
        .fold<double>(0.0, (sum, t) => sum + t.amount);

    return LoanSummary(
      disbursed: disbursed,
      repaid: repaid,
      balance: disbursed - repaid,
    );
  }

  Future<double> getTotalPrincipalRepaidForLoan(int loanId) async {
    final loanTransactions = await (select(transactions)
          ..where((t) => t.loanId.equals(loanId))
          ..where((t) => t.deletedAt.isNull())
          ..where((t) => t.category.isIn([
                'Loan Repayment Received',
                'Loan Repayment Made',
              ])))
        .get();

    return loanTransactions.fold<double>(0.0, (sum, t) => sum + t.amount);
  }

  // Get all transaction fees/costs for a period (excluding trashed)
  Future<List<Transaction>> getTransactionCostsForPeriod(
    DateTime startDate,
    DateTime endDate,
  ) {
    return (select(transactions)
          ..where((t) => t.timestamp.isBiggerOrEqualValue(startDate))
          ..where((t) => t.timestamp.isSmallerOrEqualValue(endDate))
          ..where((t) => t.fee.isBiggerThanValue(0.0))
          ..where((t) => t.deletedAt.isNull()))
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

  // ─────────────────────────────────────────────────────────────
  // AUTO-CATEGORIES & RULES ENGINE (Inspired by Cashew)
  // ─────────────────────────────────────────────────────────────

  Future<void> _insertDefaultCategoryRules() async {
    final defaultRules = [
      // Groceries & Food
      ('NAIVAS', 'Food & Dining', false, 50),
      ('CARREFOUR', 'Food & Dining', false, 50),
      ('QUICKMART', 'Food & Dining', false, 50),
      ('CHANDARANA', 'Food & Dining', false, 50),
      ('CLEANSHELF', 'Food & Dining', false, 50),
      ('KFC', 'Food & Dining', false, 50),
      ('JAVA HOUSE', 'Food & Dining', false, 50),
      ('ARTCAFFE', 'Food & Dining', false, 50),
      ('GALITO', 'Food & Dining', false, 50),
      ('DOMINO', 'Food & Dining', false, 50),
      ('CHICKEN INN', 'Food & Dining', false, 50),
      ('PIZZA INN', 'Food & Dining', false, 50),
      ('SUPERMARKET', 'Food & Dining', false, 30),
      ('GROCERY', 'Food & Dining', false, 30),
      ('BUTCHERY', 'Food & Dining', false, 30),
      ('BAKERY', 'Food & Dining', false, 30),

      // Bills & Utilities
      ('KPLC', 'Bills & Utilities', false, 60),
      ('KENYA POWER', 'Bills & Utilities', false, 60),
      ('ZUKU', 'Bills & Utilities', false, 60),
      ('SAFARICOM HOME', 'Bills & Utilities', false, 60),
      ('JTL', 'Bills & Utilities', false, 60),
      ('FAIBER', 'Bills & Utilities', false, 50),
      ('NAIROBI WATER', 'Bills & Utilities', false, 60),
      ('DSTV', 'Bills & Utilities', false, 60),
      ('GOTV', 'Bills & Utilities', false, 60),
      ('STARTIMES', 'Bills & Utilities', false, 60),
      ('CANAL+', 'Bills & Utilities', false, 60),
      ('WATER', 'Bills & Utilities', false, 20),
      ('ELECTRICITY', 'Bills & Utilities', false, 40),

      // Transport & Fuel
      ('UBER', 'Transport', false, 60),
      ('BOLT', 'Transport', false, 60),
      ('LITTLE CAB', 'Transport', false, 60),
      ('YANGO', 'Transport', false, 60),
      ('SWVL', 'Transport', false, 60),
      ('EXPRESSWAY', 'Transport', false, 60),
      ('MATATU', 'Transport', false, 50),
      ('SACCO', 'Transport', false, 30),
      ('PARKING', 'Transport', false, 40),
      ('SGR', 'Transport', false, 60),
      ('SHELL', 'Fuel', false, 60),
      ('TOTAL', 'Fuel', false, 60),
      ('RUBIS', 'Fuel', false, 60),
      ('OLA ENERGY', 'Fuel', false, 60),
      ('ENGEN', 'Fuel', false, 60),
      ('PETROL', 'Fuel', false, 50),
      ('DIESEL', 'Fuel', false, 50),

      // Healthcare & Pharmacy
      ('GOODLIFE', 'Healthcare', false, 60),
      ('MYDAWA', 'Healthcare', false, 60),
      ('AGAKHAN', 'Healthcare', false, 60),
      ('MP SHAH', 'Healthcare', false, 60),
      ('NAIROBI HOSPITAL', 'Healthcare', false, 60),
      ('AVENUE HOSPITAL', 'Healthcare', false, 60),
      ('GERTRUDE', 'Healthcare', false, 60),
      ('CHEMIST', 'Healthcare', false, 50),
      ('PHARMACY', 'Healthcare', false, 50),
      ('CLINIC', 'Healthcare', false, 40),
      ('HOSPITAL', 'Healthcare', false, 40),

      // Airtime & Internet
      ('AIRTIME', 'Internet & Airtime', false, 70),
      ('SAFARICOM AIRTIME', 'Internet & Airtime', false, 70),
      ('AIRTEL', 'Internet & Airtime', false, 50),
      ('TELKOM', 'Internet & Airtime', false, 50),
      ('BUNDLE', 'Internet & Airtime', false, 50),

      // Entertainment & Shopping
      ('NETFLIX', 'Entertainment', false, 60),
      ('SHOWMAX', 'Entertainment', false, 60),
      ('SPOTIFY', 'Entertainment', false, 60),
      ('CINEMA', 'Entertainment', false, 50),
      ('IMAX', 'Entertainment', false, 60),
      ('JUMIA', 'Shopping', false, 60),
      ('KILIMALL', 'Shopping', false, 60),
      ('MINISO', 'Shopping', false, 60),
      ('MR PRICE', 'Shopping', false, 60),
      ('WOOLWORTHS', 'Shopping', false, 60),

      // Income & Salary
      ('SALARY', 'Salary', false, 70),
      ('PAYROLL', 'Salary', false, 70),
      ('WAGES', 'Salary', false, 70),
      ('STIPEND', 'Salary', false, 60),
      ('DIVIDEND', 'Investment Returns', false, 60),
      ('INTEREST EARNED', 'Interest Earned', false, 70),
    ];

    for (final (keyword, categoryName, isExact, priority) in defaultRules) {
      final existing = await (select(categoryRules)
            ..where((r) => r.keyword.lower().equals(keyword.toLowerCase())))
          .getSingleOrNull();

      if (existing == null) {
        await into(categoryRules).insert(
          CategoryRulesCompanion.insert(
            keyword: keyword,
            categoryName: categoryName,
            isExactMatch: Value(isExact),
            priority: Value(priority),
            isAutoLearned: const Value(false),
          ),
        );
      }
    }
  }

  Future<List<CategoryRule>> getAllCategoryRules() {
    return (select(categoryRules)
          ..orderBy([
            (r) => OrderingTerm.desc(r.priority),
            (r) => OrderingTerm.desc(r.createdAt),
          ]))
        .get();
  }

  Future<List<CategoryRule>> getCategoryRulesByCategory(String categoryName) {
    return (select(categoryRules)
          ..where((r) => r.categoryName.equals(categoryName))
          ..orderBy([(r) => OrderingTerm.desc(r.priority)]))
        .get();
  }

  Future<int> insertCategoryRule(CategoryRulesCompanion rule) {
    return into(categoryRules).insert(rule);
  }

  Future<bool> updateCategoryRule(CategoryRule rule) {
    return update(categoryRules).replace(rule);
  }

  Future<int> deleteCategoryRule(int id) {
    return (delete(categoryRules)..where((r) => r.id.equals(id))).go();
  }

  Future<int> deleteCategoryRulesByCategory(String categoryName) {
    return (delete(categoryRules)..where((r) => r.categoryName.equals(categoryName))).go();
  }

  /// Finds the best matching category rule for a transaction text (counterparty, notes, etc.)
  /// Matches exact keywords first, then substring contains, ranked by priority and length.
  Future<CategoryRule?> findMatchingCategoryRule(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final lowerText = trimmed.toLowerCase();

    final allRules = await getAllCategoryRules();
    
    // 1. Check exact matches first
    for (final rule in allRules) {
      if (rule.isExactMatch && rule.keyword.trim().toLowerCase() == lowerText) {
        return rule;
      }
    }

    // 2. Check substring / keyword matches
    // Sort candidates by priority desc, then keyword length desc (most specific wins)
    final candidates = allRules.where((rule) {
      if (rule.isExactMatch) return false;
      final kw = rule.keyword.trim().toLowerCase();
      return kw.isNotEmpty && lowerText.contains(kw);
    }).toList();

    candidates.sort((a, b) {
      final pCmp = b.priority.compareTo(a.priority);
      if (pCmp != 0) return pCmp;
      return b.keyword.length.compareTo(a.keyword.length);
    });

    return candidates.isNotEmpty ? candidates.first : null;
  }

  /// Cleans up duplicate category rules keeping the highest priority / newest rule
  Future<int> cleanDuplicateCategoryRules() async {
    final allRules = await getAllCategoryRules();
    final seen = <String, CategoryRule>{};
    int removedCount = 0;

    for (final rule in allRules) {
      final key = '${rule.keyword.trim().toLowerCase()}_${rule.isExactMatch}';
      if (seen.containsKey(key)) {
        // Remove duplicate
        await deleteCategoryRule(rule.id);
        removedCount++;
      } else {
        seen[key] = rule;
      }
    }
    return removedCount;
  }

  /// Scans all past transactions and auto-categorizes them using existing rules and smart keyword matching.
  /// Returns the number of transactions successfully categorized.
  Future<int> applyRulesToPastTransactions() async {
    final allTxns = await getAllTransactions();
    final allRules = await getAllCategoryRules();
    int updatedCount = 0;

    for (final tx in allTxns) {
      // Check if candidate for auto-categorization (Other Expenses, Other Income, or uncategorized)
      if (tx.category == 'Other Expenses' ||
          tx.category == 'Other Income' ||
          tx.category.isEmpty ||
          tx.category == 'General') {
        final textToSearch = '${tx.note ?? ''} ${tx.category}'.trim();
        if (textToSearch.isEmpty) continue;
        final lowerText = textToSearch.toLowerCase();

        CategoryRule? bestMatch;
        for (final rule in allRules) {
          final kw = rule.keyword.trim().toLowerCase();
          if (kw.isNotEmpty && lowerText.contains(kw)) {
            if (bestMatch == null ||
                rule.priority > bestMatch.priority ||
                (rule.priority == bestMatch.priority && kw.length > bestMatch.keyword.length)) {
              bestMatch = rule;
            }
          }
        }

        if (bestMatch != null && bestMatch.categoryName != tx.category) {
          await updateTransaction(
            tx.copyWith(category: bestMatch.categoryName),
          );
          updatedCount++;
        }
      }
    }
    return updatedCount;
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'smartpesa.sqlite'));
    return NativeDatabase(file);
  });
}
