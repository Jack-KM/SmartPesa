// lib/data/db/fuliza_repayments_table.dart
import 'package:drift/drift.dart';

class FulizaRepayments extends Table {
  IntColumn get id => integer().autoIncrement()();
  
  /// The M-Pesa confirmation code
  TextColumn get confirmationCode => text().withLength(min: 8, max: 12)();
  
  /// Amount repaid
  RealColumn get amount => real()();
  
  /// Outstanding balance after repayment
  RealColumn get outstandingAfter => real()();
  
  /// Available Fuliza limit after repayment
  RealColumn get availableLimit => real().nullable()();
  
  /// When the repayment happened
  DateTimeColumn get timestamp => dateTime()();
  
  /// The raw SMS message
  TextColumn get rawMessage => text()();
}
