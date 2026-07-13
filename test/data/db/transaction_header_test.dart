import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartpesa/data/db/database.dart';

void main() {
  group('Transactions schema (header/description/transferKey)', () {
    late AppDatabase database;

    setUp(() {
      database = AppDatabase.forTestingInternal(NativeDatabase.memory());
    });

    tearDown(() => database.close());

    test('schema version is 8 with new columns', () async {
      expect(database.schemaVersion, 9);

      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 100,
          fee: 0,
          category: 'Transfer',
          type: 'expense',
          timestamp: DateTime(2024, 1, 1),
          accountId: 1,
          header: const Value('To: Equity'),
          description: const Value('Rent top-up'),
          transferKey: const Value('T123'),
        ),
      );

      final txns = await database.getAllTransactions();
      expect(txns, hasLength(1));

      final txn = txns.first;
      expect(txn.header, 'To: Equity');
      expect(txn.description, 'Rent top-up');
      expect(txn.transferKey, 'T123');

      // copyWith round-trip
      final updated = txn.copyWith(
        header: 'From: M-Pesa',
        description: const Value(null),
      );
      expect(updated.header, 'From: M-Pesa');
      expect(updated.description, equals(null));
    });

    test('default header is empty string, description/transferKey nullable', () async {
      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: 50,
          fee: 0,
          category: 'Food & Dining',
          type: 'expense',
          timestamp: DateTime(2024, 2, 2),
          accountId: 1,
        ),
      );
      final txn = (await database.getAllTransactions()).first;
      expect(txn.header, isEmpty);
      expect(txn.description, equals(null));
      expect(txn.transferKey, equals(null));
    });
  });
}
