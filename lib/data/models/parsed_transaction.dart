import 'transaction_type.dart';

/// Represents a parsed M-Pesa transaction with all extractable fields.
///
/// This model contains comprehensive information extracted from M-Pesa SMS
/// messages, suitable for budget tracking and financial analysis.
class ParsedTransaction {
  /// The transaction type (e.g., sendMoney, buyGoods, fulizaDraw)
  final TransactionType type;

  /// The main transaction amount in KES
  final double amount;

  /// Transaction fee/charge in KES (0.0 if free)
  final double fee;

  /// New M-Pesa balance after transaction (null if not found)
  final double? balance;

  /// The other party involved in the transaction:
  /// - For sendMoney: recipient name
  /// - For receiveMoney: sender name
  /// - For buyGoods: merchant name
  /// - For payBill: organization name
  /// - For airtime: phone number
  /// - For bankTransfer: bank name
  /// etc.
  final String? counterparty;

  /// Phone number of the counterparty (if extractable)
  /// Format: 07XXXXXXXX or 01XXXXXXXX or +254XXXXXXXXX
  final String? phoneNumber;

  /// M-Pesa confirmation code (e.g., "S12345ABCD", "XXX123XXX")
  final String? confirmationCode;

  /// Transaction timestamp (falls back to current time if not in message)
  final DateTime timestamp;

  /// For Paybill: the account number paid to
  final String? accountNumber;

  /// For Buy Goods: the till number
  final String? tillNumber;

  /// For Fuliza transactions: the Fuliza amount used
  final double? fulizaAmount;

  /// Outstanding Fuliza balance after this transaction
  final double? fulizaOutstanding;

  /// Available Fuliza limit after this transaction
  final double? fulizaLimit;

  /// Daily transaction limit remaining (from "Amount you can transact" messages)
  final double? dailyLimitRemaining;

  /// M-Shwari balance (if mentioned in message)
  final double? mshwariBalance;

  /// KCB M-Pesa balance (if mentioned in message)
  final double? kcbMpesaBalance;

  /// The original raw SMS text (useful for debugging/manual review)
  final String rawMessage;

  /// Additional notes or description from the message
  final String? notes;

  /// Whether this transaction was completed using Fuliza overdraft
  bool get isFulizaTransaction => fulizaAmount != null && fulizaAmount! > 0;

  /// Net change to M-Pesa balance
  double get netBalanceChange {
    switch (type.budgetCategory) {
      case 'Income':
        return amount;
      case 'Expense':
      case 'Withdrawal':
        return -(amount + fee);
      case 'Transfer':
        // Transfers within own accounts don't change net M-Pesa
        // but fees still apply
        return -fee;
      case 'Loan/Credit':
        // Receiving loan increases balance
        if (type == TransactionType.fulizaDraw) return 0; // Fuliza is temporary
        return amount;
      case 'Loan Repayment':
        return -(amount + fee);
      default:
        return 0;
    }
  }

  const ParsedTransaction({
    required this.type,
    required this.amount,
    required this.fee,
    required this.timestamp,
    required this.rawMessage,
    this.balance,
    this.counterparty,
    this.phoneNumber,
    this.confirmationCode,
    this.accountNumber,
    this.tillNumber,
    this.fulizaAmount,
    this.fulizaOutstanding,
    this.fulizaLimit,
    this.dailyLimitRemaining,
    this.mshwariBalance,
    this.kcbMpesaBalance,
    this.notes,
  });

  /// Create a copy with updated fields
  ParsedTransaction copyWith({
    TransactionType? type,
    double? amount,
    double? fee,
    double? balance,
    String? counterparty,
    String? phoneNumber,
    String? confirmationCode,
    DateTime? timestamp,
    String? accountNumber,
    String? tillNumber,
    double? fulizaAmount,
    double? fulizaOutstanding,
    double? dailyLimitRemaining,
    double? mshwariBalance,
    double? kcbMpesaBalance,
    String? rawMessage,
    String? notes,
  }) {
    return ParsedTransaction(
      type: type ?? this.type,
      amount: amount ?? this.amount,
      fee: fee ?? this.fee,
      balance: balance ?? this.balance,
      counterparty: counterparty ?? this.counterparty,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      confirmationCode: confirmationCode ?? this.confirmationCode,
      timestamp: timestamp ?? this.timestamp,
      accountNumber: accountNumber ?? this.accountNumber,
      tillNumber: tillNumber ?? this.tillNumber,
       fulizaAmount: fulizaAmount ?? this.fulizaAmount,
       fulizaOutstanding: fulizaOutstanding ?? this.fulizaOutstanding,
       fulizaLimit: fulizaLimit ?? this.fulizaLimit,
       dailyLimitRemaining: dailyLimitRemaining ?? this.dailyLimitRemaining,
      mshwariBalance: mshwariBalance ?? this.mshwariBalance,
      kcbMpesaBalance: kcbMpesaBalance ?? this.kcbMpesaBalance,
      rawMessage: rawMessage ?? this.rawMessage,
      notes: notes ?? this.notes,
    );
  }

  @override
  String toString() {
    return 'ParsedTransaction(type: ${type.label}, amount: Ksh${amount.toStringAsFixed(2)}, '
        'fee: Ksh${fee.toStringAsFixed(2)}, counterparty: $counterparty, '
        'confirmationCode: $confirmationCode)';
  }

  /// Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'type': type.name,
      'amount': amount,
      'fee': fee,
      'balance': balance,
      'counterparty': counterparty,
      'phoneNumber': phoneNumber,
      'confirmationCode': confirmationCode,
      'timestamp': timestamp.toIso8601String(),
      'accountNumber': accountNumber,
      'tillNumber': tillNumber,
      'fulizaAmount': fulizaAmount,
      'fulizaOutstanding': fulizaOutstanding,
      'fulizaLimit': fulizaLimit,
      'dailyLimitRemaining': dailyLimitRemaining,
      'mshwariBalance': mshwariBalance,
      'kcbMpesaBalance': kcbMpesaBalance,
      'rawMessage': rawMessage,
      'notes': notes,
      'budgetCategory': type.budgetCategory,
      'isFulizaTransaction': isFulizaTransaction,
    };
  }
}
