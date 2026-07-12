import 'transaction_type.dart';

/// Parsed M-Pesa transaction data
class ParsedTransaction {
  final TransactionType type;
  final double amount;
  final double fee;
  final double? balance;
  final String? counterparty;
  final String? phoneNumber;
  final String? confirmationCode;
  final DateTime timestamp;
  final String? accountNumber;
  final String? tillNumber;
  final double? fulizaAmount;
  final double? fulizaOutstanding;
  final double? dailyLimitRemaining;
  final double? mshwariBalance;
  final double? kcbMpesaBalance;
  final String rawMessage;
  final String? notes;

  const ParsedTransaction({
    required this.type,
    required this.amount,
    required this.fee,
    this.balance,
    this.counterparty,
    this.phoneNumber,
    this.confirmationCode,
    required this.timestamp,
    this.accountNumber,
    this.tillNumber,
    this.fulizaAmount,
    this.fulizaOutstanding,
    this.dailyLimitRemaining,
    this.mshwariBalance,
    this.kcbMpesaBalance,
    required this.rawMessage,
    this.notes,
  });
}
