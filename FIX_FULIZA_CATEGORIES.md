Fixing Fuliza Categories and Adding Color-Coded Categories
Problem Summary
Fuliza repayment recorded as expense - Users shouldn't have to manually select a category
No color coding - Categories need default colors with option to change
Insufficient default categories - Need more categories for a proper budget app
Solution
1. Update Your Database Schema (lib/data/db/tables.dart)
Add a color column to the Categories table:

dart

class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  TextColumn get icon => text().withDefault('category')();
  TextColumn get type => text().withDefault('expense')(); // 'income' or 'expense'
  IntColumn get color => integer().nullable()(); // NEW: Color as ARGB int
}
2. Update Your Database Migration (lib/data/db/database.dart)
Bump the schema version and add the migration:

dart

@override
int get schemaVersion => 4; // Bumped from 3 to 4

@override
MigrationStrategy get migration => MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();

        // Insert default M-Pesa account
        await into(accounts).insert(
          AccountsCompanion.insert(
            name: 'M-Pesa',
            type: 'mpesa',
          ),
        );

        // Insert default categories with colors
        await _insertDefaultCategories();
      },
      onUpgrade: (Migrator m, int from, int to) async {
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
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );

Future<void> _insertDefaultCategories() async {
  final defaultCategories = [
    // ═══════════════════════════════════════════════════════════
    // EXPENSE CATEGORIES
    // ═══════════════════════════════════════════════════════════
    
    // Essential Expenses
    ('Food & Groceries', 'shopping_cart', 'expense', 0xFF4CAF50), // Green
    ('Dining Out', 'restaurant', 'expense', 0xFFFF9800), // Orange
    ('Transport', 'directions_bus', 'expense', 0xFF2196F3), // Blue
    ('Fuel', 'local_gas_station', 'expense', 0xFF795548), // Brown
    ('Bills & Utilities', 'receipt_long', 'expense', 0xFFFF5722), // Deep Orange
    ('Rent', 'home', 'expense', 0xFF9C27B0), // Purple
    ('Internet & Airtime', 'wifi', 'expense', 0xFF00BCD4), // Cyan
    
    // Personal & Lifestyle
    ('Shopping', 'store', 'expense', 0xFFE91E63), // Pink
    ('Entertainment', 'movie_filter', 'expense', 0xFF673AB7), // Deep Purple
    ('Healthcare', 'local_hospital', 'expense', 0xFFF44336), // Red
    ('Personal Care', 'face', 'expense', 0xFFFF4081), // Pink Accent
    ('Education', 'school', 'expense', 0xFF3F51B5), // Indigo
    ('Gifts & Donations', 'card_giftcard', 'expense', 0xFFFFC107), // Amber
    
    // Financial
    ('Loan Repayment', 'payments', 'expense', 0xFF607D8B), // Blue Grey
    ('Insurance', 'security', 'expense', 0xFF455A64), // Dark Blue Grey
    ('Savings', 'savings', 'expense', 0xFF009688), // Teal
    ('Investment', 'trending_up', 'expense', 0xFF4CAF50), // Green
    
    // Fuliza Categories (Built-in)
    ('Fuliza Repayment', 'bolt', 'expense', 0xFFFF6F00), // Amber Dark
    ('Fuliza Auto-Repayment', 'flash_on', 'expense', 0xFFFF8F00), // Amber
    ('Fuliza Access Fee', 'receipt', 'expense', 0xFFFFA000), // Amber Light
    
    // Other
    ('Other Expenses', 'more_horiz', 'expense', 0xFF9E9E9E), // Grey
    
    // ═══════════════════════════════════════════════════════════
    // INCOME CATEGORIES
    // ═══════════════════════════════════════════════════════════
    
    ('Salary', 'payments', 'income', 0xFF4CAF50), // Green
    ('Business', 'business', 'income', 0xFF2196F3), // Blue
    ('Freelance', 'work', 'income', 0xFF00BCD4), // Cyan
    ('Investment Returns', 'trending_up', 'income', 0xFF673AB7), // Deep Purple
    ('Rental Income', 'home', 'income', 0xFF9C27B0), // Purple
    ('Gifts Received', 'card_giftcard', 'income', 0xFFFFC107), // Amber
    ('Refunds', 'undo', 'income', 0xFFFF9800), // Orange
    ('Side Hustle', 'attach_money', 'income', 0xFF4CAF50), // Green
    ('Loan Received', 'account_balance', 'income', 0xFF795548), // Brown
    ('Interest Earned', 'savings', 'income', 0xFF009688), // Teal
    ('Other Income', 'more_horiz', 'income', 0xFF9E9E9E), // Grey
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
      final defaultColor = category.type == 'income' ? 0xFF4CAF50 : 0xFF2196F3;
      await (update(categories)..where((c) => c.id.equals(category.id)))
          .write(CategoriesCompanion(color: Value(defaultColor)));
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
3. Update AddTransactionScreen to Auto-Select Fuliza Category
Update lib/features/transactions/screens/add_transaction_screen.dart:

dart

// In the _pasteFromClipboard method, after parsing:

// Auto-select Fuliza category if it's a Fuliza transaction
if (isFuliza) {
  String? fulizaCategoryName;
  
  if (parsed.type == TransactionType.fulizaRepayment ||
      parsed.type == TransactionType.fulizaManualRepayment) {
    fulizaCategoryName = 'Fuliza Repayment';
  } else if (parsed.type == TransactionType.fulizaDraw) {
    // For Fuliza draws, use the underlying transaction category
    // Don't auto-select, let user choose
    fulizaCategoryName = null;
  }
  
  if (fulizaCategoryName != null) {
    // Find the Fuliza category in the database
    final categories = await ref.read(categoriesProvider.future);
    final fulizaCategory = categories.where((c) => c.name == fulizaCategoryName).firstOrNull;
    
    if (fulizaCategory != null) {
      setState(() {
        _selectedCategoryId = fulizaCategory.id;
      });
    }
  }
}
4. Run the Migration
Bash

flutter pub get
flutter pub run build_runner build --delete-conflicting-outputs
5. Test the Changes
Fresh install: All categories should be created with colors
Existing install: Migration should add colors and new categories
Fuliza repayment: Should auto-select "Fuliza Repayment" category
Category colors: Should be visible in dropdowns and throughout the app
Benefits
✅ Fuliza repayments auto-categorized - No manual selection needed
✅ Color-coded categories - Visual distinction, easier to scan
✅ More default categories - Better coverage for budgeting
✅ User can still change colors - Flexibility maintained
✅ Backward compatible - Existing categories get default colors

Category Color Scheme
Green (0xFF4CAF50): Food, Salary, Investment
Blue (0xFF2196F3): Transport, Business
Orange (0xFFFF9800): Dining Out, Refunds
Purple (0xFF9C27B0): Rent, Rental Income
Red (0xFFF44336): Healthcare
Amber (0xFFFF6F00-0xFFFFA000): Fuliza categories
Grey (0xFF9E9E9E): Other categories
