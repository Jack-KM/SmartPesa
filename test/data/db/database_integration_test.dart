import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartpesa/data/db/database.dart';

/// Integration test to verify all parsed fields (especially fee and balance)
/// are properly saved to the database.
/// This guards against the known bug where fee and balance were silently dropped.
void main() {
  late AppDatabase database;

  setUp(() {
    // Create in-memory database for testing
    database = AppDatabase.forTestingInternal(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  group('Transaction insert integration', () {
    test('fee field is saved to database and not dropped', () async {
      // Insert a transaction with a fee
      final transactionId = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 500.0,
          fee: 10.0, // This was silently dropped in the past bug
          category: 'Transport',
          type: 'expense',
          timestamp: DateTime(2026, 7, 1, 10, 30),
          accountId: 1,
        ),
      );

      // Retrieve the transaction
      final transaction = await database.getTransactionById(transactionId);

      // Assert fee was saved correctly
      expect(transaction.fee, 10.0);
      expect(transaction.fee, isNotNull);
    });

    test('balance field is saved to database and not dropped', () async {
      // Insert a transaction with a balance
      final transactionId = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 500.0,
          fee: 10.0,
          category: 'Transport',
          type: 'expense',
          timestamp: DateTime(2026, 7, 1, 10, 30),
          accountId: 1,
          balance: const Value(2490.0), // This was silently dropped in the past bug
        ),
      );

      // Retrieve the transaction
      final transaction = await database.getTransactionById(transactionId);

      // Assert balance was saved correctly
      expect(transaction.balance, 2490.0);
      expect(transaction.balance, isNotNull);
    });

    test('all parsed M-Pesa fields are saved to database', () async {
      // Simulate a complete M-Pesa transaction with all fields
      final transactionId = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 1234.56,
          fee: 25.0,
          category: 'Shopping',
          type: 'expense',
          timestamp: DateTime(2026, 7, 1, 14, 45),
          accountId: 1,
          note: const Value('JANE DOE'),
          balance: const Value(5678.90),
          isLoanRelated: const Value(false),
        ),
      );

      // Retrieve the transaction
      final transaction = await database.getTransactionById(transactionId);

      // Assert all fields are present and correct
      expect(transaction.id, transactionId);
      expect(transaction.amount, 1234.56);
      expect(transaction.fee, 25.0, reason: 'Fee must not be null or dropped');
      expect(transaction.category, 'Shopping');
      expect(transaction.type, 'expense');
      expect(transaction.timestamp, DateTime(2026, 7, 1, 14, 45));
      expect(transaction.accountId, 1);
      expect(transaction.note, 'JANE DOE');
      expect(transaction.balance, 5678.90, reason: 'Balance must not be null or dropped');
      expect(transaction.isLoanRelated, false);
    });

    test('fee can be zero but never null', () async {
      // Insert a transaction with zero fee (e.g., receiving money)
      final transactionId = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 1000.0,
          fee: 0.0, // Zero is valid, null is not
          category: 'Income',
          type: 'income',
          timestamp: DateTime(2026, 7, 1, 11, 0),
          accountId: 1,
        ),
      );

      // Retrieve the transaction
      final transaction = await database.getTransactionById(transactionId);

      // Assert fee is zero but not null
      expect(transaction.fee, 0.0);
      expect(transaction.fee, isA<double>());
    });

    test('balance can be null for non-M-Pesa transactions', () async {
      // Insert a transaction without balance (e.g., manual entry, cash transaction)
      final transactionId = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 200.0,
          fee: 0.0,
          category: 'Food',
          type: 'expense',
          timestamp: DateTime(2026, 7, 1, 12, 30),
          accountId: 1,
          balance: const Value.absent(), // Balance is optional
        ),
      );

      // Retrieve the transaction
      final transaction = await database.getTransactionById(transactionId);

      // Assert balance can be null
      expect(transaction.balance, isNull);
    });

    test('multiple transactions preserve fee and balance independently', () async {
      // Insert multiple transactions
      final id1 = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 100.0,
          fee: 5.0,
          category: 'Transport',
          type: 'expense',
          timestamp: DateTime(2026, 7, 1, 9, 0),
          accountId: 1,
          balance: const Value(1000.0),
        ),
      );

      final id2 = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 200.0,
          fee: 10.0,
          category: 'Shopping',
          type: 'expense',
          timestamp: DateTime(2026, 7, 1, 10, 0),
          accountId: 1,
          balance: const Value(890.0),
        ),
      );

      final id3 = await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 500.0,
          fee: 0.0,
          category: 'Income',
          type: 'income',
          timestamp: DateTime(2026, 7, 1, 11, 0),
          accountId: 1,
          balance: const Value(1390.0),
        ),
      );

      // Retrieve all transactions
      final tx1 = await database.getTransactionById(id1);
      final tx2 = await database.getTransactionById(id2);
      final tx3 = await database.getTransactionById(id3);

      // Assert each transaction has its own fee and balance
      expect(tx1.fee, 5.0);
      expect(tx1.balance, 1000.0);

      expect(tx2.fee, 10.0);
      expect(tx2.balance, 890.0);

      expect(tx3.fee, 0.0);
      expect(tx3.balance, 1390.0);
    });
  });
}
