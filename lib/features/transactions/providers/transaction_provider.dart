import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';

/// Provider for the app database instance
final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() => database.close());
  return database;
});

/// Provider for all active (non-trashed) transactions.
final transactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final database = ref.watch(databaseProvider);
  return (database.select(database.transactions)
        ..where((t) => t.deletedAt.isNull()))
      .watch();
});

/// Provider for transactions currently in Trash.
final trashedTransactionsProvider = StreamProvider<List<Transaction>>((ref) {
  final database = ref.watch(databaseProvider);
  return database.watchTrashedTransactions();
});

/// Provider for all accounts
final accountsProvider = FutureProvider<List<Account>>((ref) {
  final database = ref.watch(databaseProvider);
  return database.getAllAccounts();
});

/// Provider for M-Pesa account
final mpesaAccountProvider = FutureProvider<Account?>((ref) {
  final database = ref.watch(databaseProvider);
  return database.getMPesaAccount();
});

/// Provider for all categories
final categoriesProvider = FutureProvider<List<Category>>((ref) {
  final database = ref.watch(databaseProvider);
  return database.getAllCategories();
});

/// Provider for categories by type (income/expense)
final categoriesByTypeProvider = FutureProvider.family<List<Category>, String>((ref, type) {
  final database = ref.watch(databaseProvider);
  return database.getCategoriesByType(type);
});
