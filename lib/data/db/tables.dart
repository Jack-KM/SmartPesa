import 'package:drift/drift.dart';

/// Accounts table (M-Pesa, bank, cash, etc.)
class Accounts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get type => text().withLength(min: 1, max: 50)(); // mpesa, bank, cash
  RealColumn get initialBalance => real().withDefault(const Constant(0.0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Transactions table
class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();

  // Core transaction fields
  RealColumn get amount => real()();
  RealColumn get fee => real()(); // Transaction cost - never null, can be 0.0
  TextColumn get category => text().withLength(min: 1, max: 50)();
  TextColumn get type => text().withLength(min: 1, max: 20)(); // income or expense
  DateTimeColumn get timestamp => dateTime()();

  // Relationships
  IntColumn get accountId => integer().references(Accounts, #id)();

  // Optional fields
  TextColumn get note => text().nullable()(); // Parser-only metadata (M-Pesa ref, tags). Not user-edited.
  RealColumn get balance => real().nullable()(); // M-Pesa balance after transaction

  // Human-friendly display fields
  TextColumn get header => text().withDefault(const Constant(''))(); // Counterparty / payee (e.g. "KPLC PREPAID", "Tory Thomas")

  TextColumn get description => text().nullable()(); // Free-text user description

  // Links the two legs of an account-to-account transfer (source + destination)
  TextColumn get transferKey => text().nullable()();

  // Loan tracking
  BoolColumn get isLoanRelated => boolean().withDefault(const Constant(false))();
  IntColumn get loanId => integer().nullable()();

  // Soft-delete (trash). Null = active. When set, the transaction lives in
  // Trash and is permanently removed after the retention period (3 days).
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

/// Categories table
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get icon => text().withLength(min: 1, max: 50)(); // Material icon name
  TextColumn get type => text().withLength(min: 1, max: 20)(); // income or expense
  IntColumn get color => integer().nullable()(); // Color as ARGB int (e.g. 0xFF4CAF50)
}

/// Budgets table - monthly spending limits per category
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get category => text().withLength(min: 1, max: 50)();
  RealColumn get monthlyLimit => real()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Display name (for multi-category budgets). Falls back to [category].
  TextColumn get name => text().nullable()();

  /// Budget icon name (Material icon key). Null => falls back to a category icon.
  TextColumn get icon => text().nullable()();

  /// Comma-separated category names this budget groups.
  /// Null/empty => falls back to the single [category].
  TextColumn get categories => text().nullable()();
}

/// Loans table - track money borrowed and lent
class Loans extends Table {
  IntColumn get id => integer().autoIncrement()();

  // Loan details
  TextColumn get counterpartyName => text().withLength(min: 1, max: 100)();
  RealColumn get principalAmount => real()();
  TextColumn get direction => text().withLength(min: 1, max: 20)(); // 'borrowed' or 'lent'
  RealColumn get interestAmount => real().withDefault(const Constant(0.0))(); // Flat interest amount

  // Dates and status
  DateTimeColumn get startDate => dateTime()();
  TextColumn get status => text().withLength(min: 1, max: 20)(); // 'active' or 'settled'
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Category rules for automatic categorization of transactions based on keywords/counterparties.
/// Inspired by Cashew's AssociatedTitles & Keywords engine.
class CategoryRules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get keyword => text().withLength(min: 1, max: 100)();
  TextColumn get categoryName => text().withLength(min: 1, max: 50)();
  BoolColumn get isExactMatch => boolean().withDefault(const Constant(false))();
  IntColumn get priority => integer().withDefault(const Constant(0))();
  BoolColumn get isAutoLearned => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}
