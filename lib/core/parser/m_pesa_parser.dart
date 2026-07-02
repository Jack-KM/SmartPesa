import 'package:smartpesa/data/models/parsed_transaction.dart';
import 'package:smartpesa/data/models/transaction_type.dart';

/// Result of parsing an M-Pesa SMS message
class ParseResult {
  final bool success;
  final ParsedTransaction? transaction;
  final String? errorMessage;

  /// Success case
  ParseResult.success(this.transaction)
      : success = true,
        errorMessage = null;

  /// Failure case (malformed/unrecognized message)
  ParseResult.failure(this.errorMessage)
      : success = false,
        transaction = null;

  @override
  String toString() =>
      success ? 'ParseResult.success($transaction)' : 'ParseResult.failure($errorMessage)';
}

/// Comprehensive parser for Safaricom M-Pesa SMS messages.
///
/// Handles all current M-Pesa scenarios including:
/// - Core transfers (send, receive, withdraw, deposit)
/// - Merchant payments (Buy Goods, Paybill, Pochi la Biashara, Online)
/// - Financial products (M-Shwari, KCB M-Pesa, Fuliza)
/// - ATM withdrawals, bank transfers, airtime
/// - Reversals, salary, betting, international remittance
/// - Balance enquiries and more
///
/// Usage:
/// ```dart
/// final result = MPesaParser.parse(smsText);
/// if (result.success) {
///   print(result.transaction!.amount);
/// }
/// ```
class MPesaParser {
  // ─── Core Amount Patterns ───

  /// Matches "Ksh1,234.56" or "Ksh500" - the standard M-Pesa amount format
  static final _amountPattern = RegExp(
    r'Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Matches amounts that might appear without the "Ksh" prefix in some contexts
  static final _bareAmountPattern = RegExp(
    r'(?:amount|sum|total)\s+(?:of\s+)?Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  // ─── Fee/Cost Patterns ───

  /// Matches transaction cost with various formats
  /// Handles: "Transaction cost, Ksh10.00", "Transaction cost Ksh0.00", "Transaction cost: Ksh15.00"
  static final _costPattern = RegExp(
    r'Transaction cost[,:\s]*Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Alternative cost patterns (some older messages)
  static final _altCostPattern = RegExp(
    r'(?:cost|fee|charge)[,:\s]+Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  // ─── Balance Patterns ───

  /// Matches "New M-PESA balance is Ksh1,234.56" (various capitalizations)
  static final _newBalancePattern = RegExp(
    r'(?:new\s+)?M-?PESA\s+balance\s+(?:is\s+)?Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Matches M-Shwari balance
  static final _mshwariBalancePattern = RegExp(
    r'M-?Shwari\s+(?:account\s+)?balance\s+(?:is\s+)?Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Matches KCB M-Pesa balance
  static final _kcbBalancePattern = RegExp(
    r'KCB\s+M-?PESA\s+(?:account\s+)?balance\s+(?:is\s+)?Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  // ─── Identity Patterns ───

  /// Kenyan phone number patterns (07XX, 01XX, +2547XX, +2541XX)
  static final _phonePattern = RegExp(
    r'(?:\+254|0)([17]\d{8})',
  );

  /// Confirmation code pattern (e.g., "S12345ABCD", "XXX123XXX", "QL8ABC123DE")
  static final _confirmationCodePattern = RegExp(
    r'\b([A-Z0-9]{7,12})\b',
  );

  /// Till number pattern (typically 6 digits, sometimes shown as "Till Number 123456")
  static final _tillNumberPattern = RegExp(
    r'(?:till\s*(?:number)?[:\s#]*)(\d{4,8})',
    caseSensitive: false,
  );

  /// Paybill account number pattern
  static final _accountNumberPattern = RegExp(
    r'for\s+account\s+([A-Za-z0-9\-/_#@.]+)',
    caseSensitive: false,
  );

  // ─── Timestamp Pattern ───

  /// Matches "on 30/6/26 at 11:08 PM" or "on 30/06/2026 at 11:08 PM"
  static final _timestampPattern = RegExp(
    r'on\s+(\d{1,2})/(\d{1,2})/(\d{2,4})\s+at\s+(\d{1,2}):(\d{2})\s*(AM|PM)',
    caseSensitive: false,
  );

  // ─── Fuliza Patterns ───

  /// Matches Fuliza amount used in a transaction
  static final _fulizaAmountPattern = RegExp(
    r'Fuliza\s+M-?PESA\s+(?:amount\s+)?(?:is\s+)?Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Matches outstanding Fuliza balance
  static final _fulizaOutstandingPattern = RegExp(
    r'(?:outstanding\s+)?Fuliza\s+M-?PESA\s+(?:balance\s+)?(?:is\s+)?Ksh([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  // ─── Daily Limit Pattern ───

  /// Matches "Amount you can transact within the day is 299,000.00"
  static final _dailyLimitPattern = RegExp(
    r'Amount you can transact within the day is\s+(?:Ksh)?([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  // ─── M-Shwari Specific Patterns ───

  static final _mshwariDepositPattern = RegExp(
    r'(?:from\s+M-?PESA\s+to\s+M-?Shwari|to\s+M-?Shwari\s+account)',
    caseSensitive: false,
  );

  static final _mshwariWithdrawPattern = RegExp(
    r'(?:from\s+M-?Shwari\s+(?:account\s+)?to\s+M-?PESA)',
    caseSensitive: false,
  );

  static final _mshwariLoanPattern = RegExp(
    r'(?:M-?Shwari\s+loan|loan\s+(?:from\s+)?M-?Shwari)',
    caseSensitive: false,
  );

  static final _mshwariRepaymentPattern = RegExp(
    r'(?:M-?Shwari\s+loan\s+repayment|repay\s+(?:your\s+)?M-?Shwari)',
    caseSensitive: false,
  );

  static final _mshwariLockPattern = RegExp(
    r'(?:Lock\s+Savings?\s+Account|M-?Shwari\s+Lock)',
    caseSensitive: false,
  );

  // ─── KCB M-Pesa Specific Patterns ───

  static final _kcbDepositPattern = RegExp(
    r'(?:from\s+M-?PESA\s+to\s+KCB\s+M-?PESA|to\s+KCB\s+M-?PESA)',
    caseSensitive: false,
  );

  static final _kcbWithdrawPattern = RegExp(
    r'(?:from\s+KCB\s+M-?PESA\s+to\s+M-?PESA)',
    caseSensitive: false,
  );

  static final _kcbLoanPattern = RegExp(
    r'(?:KCB\s+M-?PESA\s+loan|loan\s+(?:from\s+)?KCB\s+M-?PESA)',
    caseSensitive: false,
  );

  // ─── Transaction Type Detection Keywords ───

  /// Reversal indicators
  static final _reversalPattern = RegExp(
    r'(?:reversal|reversed|transaction\s+reversal)',
    caseSensitive: false,
  );

  /// Salary payment indicators
  static final _salaryPattern = RegExp(
    r'(?:salary|wage|payment\s+from\s+employer|mshahara)',
    caseSensitive: false,
  );

  /// Betting/gaming indicators
  static final _bettingPattern = RegExp(
    r'(?:bet|betting|sportpesa|betika|odibets|mozzart|1xbet|betway|shabiki|mcheza)',
    caseSensitive: false,
  );

  /// ATM withdrawal indicators
  static final _atmPattern = RegExp(
    r'(?:ATM|atm)\s*(?:\w+\s*)?(?:withdraw|withdrawal)',
  );

  /// Pochi la Biashara indicator
  static final _pochiPattern = RegExp(
    r'Pochi\s+la\s+Biashara',
    caseSensitive: false,
  );

  /// Lipa na M-Pesa Online indicator
  static final _onlinePattern = RegExp(
    r'(?:Lipa\s+na\s+M-?PESA\s+Online|online\s+payment|M-?PESA\s+Checkout)',
    caseSensitive: false,
  );

  /// Bank transfer indicators
  static final _bankTransferPattern = RegExp(
    r'(?:transferred?\s+(?:to|from)\s+(?:KCB|Equity|Co-?op|Absa|Standard\s+Chartered|DTB|I\&M|NCBA|Stanbic|Barclays))',
    caseSensitive: false,
  );

  /// Balance enquiry indicators
  static final _balanceEnquiryPattern = RegExp(
    r'(?:balance\s+enquiry|Your\s+M-?PESA\s+balance\s+is)',
    caseSensitive: false,
  );

  /// Airtime purchase indicators
  static final _airtimePattern = RegExp(
    r'(?:bought|purchase[d]?)\s+.*airtime|airtime\s+(?:for|purchase)',
    caseSensitive: false,
  );

  /// Request money indicators
  static final _requestMoneyPattern = RegExp(
    r'(?:request\s+(?:for\s+)?money|money\s+request)',
    caseSensitive: false,
  );

  /// G.O.A.T (Goal Oriented Account Tracker) indicators
  static final _goatPattern = RegExp(
    r'(?:G\.?O\.?A\.?T|M-?PESA\s+Goal)',
    caseSensitive: false,
  );

  // ─── Name/Counterparty Extraction Patterns ───

  /// Pattern for send money recipient (handles mixed case, names with numbers/hyphens)
  static final _sendToPattern = RegExp(
    r"(?:sent|send)\s+(?:Ksh[\d,]+\.?\d*\s+)?to\s+([A-Za-z0-9\s\-'&.]+?)(?:\s+(?:\d{4}\*+\d+|\d{10}|\+254\d{9}|on\s+\d{1,2}/\d{1,2}/\d{2,4}|\(|\d{1,2}:\d{2}\s*(?:AM|PM)|$))",
    caseSensitive: false,
  );

  /// Pattern for receive money sender
  static final _receiveFromPattern = RegExp(
    r"(?:received|receive[d]?)\s+(?:Ksh[\d,]+\.?\d*\s+)?from\s+([A-Za-z0-9\s\-'&.]+?)(?:\s+(?:\d{4}\*+\d+|\d{10}|\+254\d{9}|on\s+\d{1,2}/\d{1,2}/\d{2,4}|\(|Pochi|\d{1,2}:\d{2}\s*(?:AM|PM)|$))",
    caseSensitive: false,
  );

  /// Pattern for buy goods merchant
  static final _buyGoodsPattern = RegExp(
    r"(?:paid|sent)\s+(?:Ksh[\d,]+\.?\d*\s+)?(?:to|for)\s+([A-Za-z0-9\s\-'&.,()]+?)(?:\s+(?:on\s+\d{1,2}/\d{1,2}/\d{2,4}|\d{1,2}:\d{2}\s*(?:AM|PM)|Till|till|\.\s*New|\.\s*Transaction|$))",
    caseSensitive: false,
  );

  /// Pattern for paybill organization
  static final _payBillPattern = RegExp(
    r"(?:sent|paid)\s+(?:Ksh[\d,]+\.?\d*\s+)?to\s+([A-Za-z0-9\s\-'&.,()]+?)(?:\s+(?:\(|Pay\s*Bill|for\s+account|on\s+\d{1,2}/\d{1,2}/\d{2,4}|$))",
    caseSensitive: false,
  );

  /// Pattern for withdrawal from agent
  static final _withdrawFromPattern = RegExp(
    r"(?:withdrawn|withdraw)\s+(?:Ksh[\d,]+\.?\d*\s+)?from\s+(?:agent\s+)?([A-Za-z0-9\s\-'&.,()]+?)(?:\s+(?:\d{6,}|on\s+\d{1,2}/\d{1,2}/\d{2,4}|\d{1,2}:\d{2}\s*(?:AM|PM)|$))",
    caseSensitive: false,
  );

  /// Pattern for deposit at agent
  static final _depositAtPattern = RegExp(
    r"(?:deposited|deposit)\s+(?:Ksh[\d,]+\.?\d*\s+)?(?:at|to)\s+(?:agent\s+)?([A-Za-z0-9\s\-'&.,()]+?)(?:\s+(?:\d{6,}|on\s+\d{1,2}/\d{1,2}/\d{2,4}|\d{1,2}:\d{2}\s*(?:AM|PM)|$))",
    caseSensitive: false,
  );

  /// Pattern for ATM withdrawal
  static final _atmWithdrawPattern = RegExp(
    r'(?:withdrawn|withdraw)\s+(?:Ksh[\d,]+\.?\d*\s+)?from\s+([A-Za-z\s]+)\s*(?:ATM|atm)',
    caseSensitive: false,
  );

  /// Pattern for airtime recipient
  static final _airtimeForPattern = RegExp(
    r'airtime\s+(?:(?:for|to)\s+)?(?:\()?((?:\+254|0)?[17]\d{8})(?:\))?',
    caseSensitive: false,
  );

  /// Pattern for bank transfer destination
  static final _bankNamePattern = RegExp(
    r'(?:to|from)\s+(KCB\s+M-?PESA|Equity\s+Bank|Co-?op\s+Bank|Absa\s+Bank|KCB\s+Bank|Standard\s+Chartered|DTB|I\&M\s+Bank|NCBA\s+Bank|Stanbic\s+Bank|Family\s+Bank|Barclays\s+Bank)',
    caseSensitive: false,
  );

  // ─── Public API ───

  /// Parse an M-Pesa SMS message into a structured transaction.
  ///
  /// Returns [ParseResult.success] with a [ParsedTransaction] if the message
  /// is recognized and successfully parsed.
  ///
  /// Returns [ParseResult.failure] with an error message if:
  /// - The message is empty
  /// - The message is not a recognizable M-Pesa message
  /// - Required fields (amount, type) cannot be extracted
  ///
  /// Example:
  /// ```dart
  /// final result = MPesaParser.parse(smsText);
  /// if (result.success) {
  ///   print('Amount: ${result.transaction!.amount}');
  /// }
  /// ```
  static ParseResult parse(String messageText) {
    // ─── Input validation ───
    if (messageText.trim().isEmpty) {
      return ParseResult.failure('Empty message');
    }

    final text = messageText.trim();

    // ─── Detect transaction type ───
    final type = _detectMessageType(text);
    if (type == null) {
      return ParseResult.failure(
        'Unrecognized message format. This does not appear to be a valid M-Pesa SMS.',
      );
    }

    // Balance enquiry is a special case - no amount needed
    if (type == TransactionType.balanceEnquiry) {
      return _parseBalanceEnquiry(text);
    }

    try {
      // ─── Extract primary amount ───
      final amount = _extractPrimaryAmount(text, type);
      if (amount == null) {
        return ParseResult.failure(
          'Could not extract transaction amount. The message may be malformed or uses an unrecognized format.',
        );
      }

      // ─── Extract all fields ───
      final fee = _extractFee(text);
      final balance = _extractBalance(text);
      final confirmationCode = _extractConfirmationCode(text);
      final timestamp = _extractTimestamp(text);
      final counterparty = _extractCounterparty(text, type);
      final phoneNumber = _extractPhoneNumber(text);
      final accountNumber = _extractAccountNumber(text);
      final tillNumber = _extractTillNumber(text);
      final fulizaAmount = _extractFulizaAmount(text);
      final fulizaOutstanding = _extractFulizaOutstanding(text);
      final dailyLimitRemaining = _extractDailyLimit(text);
      final mshwariBalance = _extractMshwariBalance(text);
      final kcbMpesaBalance = _extractKcbMpesaBalance(text);
      final notes = _extractNotes(text, type);

      return ParseResult.success(
        ParsedTransaction(
          type: type,
          amount: amount,
          fee: fee,
          balance: balance,
          counterparty: _cleanCounterparty(counterparty),
          phoneNumber: phoneNumber,
          confirmationCode: confirmationCode,
          timestamp: timestamp,
          accountNumber: accountNumber,
          tillNumber: tillNumber,
          fulizaAmount: fulizaAmount,
          fulizaOutstanding: fulizaOutstanding,
          dailyLimitRemaining: dailyLimitRemaining,
          mshwariBalance: mshwariBalance,
          kcbMpesaBalance: kcbMpesaBalance,
          rawMessage: text,
          notes: notes,
        ),
      );
    } catch (e, stackTrace) {
      return ParseResult.failure(
        'Parse error: ${e.toString()}\nStack trace: $stackTrace',
      );
    }
  }

  // ─── Transaction Type Detection ───

  /// Detect the transaction type from message content.
  ///
  /// Uses a priority-based approach where more specific patterns are checked
  /// before general ones to avoid misclassification.
  static TransactionType? _detectMessageType(String text) {
    final lower = text.toLowerCase();

    // ─── Check for non-transaction types first ───

    // Balance enquiry (no transaction)
    if (_balanceEnquiryPattern.hasMatch(text)) {
      return TransactionType.balanceEnquiry;
    }

    // ─── Check reversals early (they reference other transactions) ───
    if (_reversalPattern.hasMatch(text)) {
      return TransactionType.reversal;
    }

    // ─── Check financial products (very specific patterns) ───

    // M-Shwari Lock Savings
    if (_mshwariLockPattern.hasMatch(text)) {
      if (lower.contains('from m-pesa') || lower.contains('to lock')) {
        return TransactionType.mshwariLockDeposit;
      }
      if (lower.contains('to m-pesa') || lower.contains('from lock')) {
        return TransactionType.mshwariLockWithdraw;
      }
      return TransactionType.mshwariDeposit; // fallback
    }

    // M-Shwari (check before general patterns)
    if (_mshwariDepositPattern.hasMatch(text) ||
        (lower.contains('m-shwari') && lower.contains('from m-pesa'))) {
      return TransactionType.mshwariDeposit;
    }
    if (_mshwariWithdrawPattern.hasMatch(text) ||
        (lower.contains('m-shwari') && lower.contains('to m-pesa'))) {
      return TransactionType.mshwariWithdraw;
    }
    if (_mshwariRepaymentPattern.hasMatch(text) ||
        (lower.contains('m-shwari') && lower.contains('repay'))) {
      return TransactionType.mshwariLoanRepayment;
    }
    if (_mshwariLoanPattern.hasMatch(text) ||
        (lower.contains('m-shwari') && lower.contains('loan'))) {
      return TransactionType.mshwariLoan;
    }

    // KCB M-Pesa
    if (_kcbDepositPattern.hasMatch(text)) {
      return TransactionType.kcbMpesaDeposit;
    }
    if (_kcbWithdrawPattern.hasMatch(text)) {
      return TransactionType.kcbMpesaWithdraw;
    }
    if (_kcbLoanPattern.hasMatch(text) ||
        (lower.contains('kcb') && lower.contains('loan'))) {
      return TransactionType.kcbMpesaLoan;
    }

    // Fuliza (check before general send/receive)
    if (lower.contains('fuliza')) {
      if (lower.contains('outstanding') &&
          (lower.contains('repay') || lower.contains('paid'))) {
        return TransactionType.fulizaManualRepayment;
      }
      if (lower.contains('repaid') ||
          (lower.contains('received') && lower.contains('fuliza'))) {
        return TransactionType.fulizaRepayment;
      }
      if (lower.contains('sent') || lower.contains('paid') || lower.contains('amount')) {
        return TransactionType.fulizaDraw;
      }
    }

    // G.O.A.T
    if (_goatPattern.hasMatch(text)) {
      if (lower.contains('from m-pesa') || lower.contains('deposit')) {
        return TransactionType.goatDeposit;
      }
      if (lower.contains('to m-pesa') || lower.contains('withdraw')) {
        return TransactionType.goatWithdraw;
      }
    }

    // ─── Check merchant payments (specific before general) ───

    // Pochi la Biashara
    if (_pochiPattern.hasMatch(text)) {
      return TransactionType.pochiLaBiashara;
    }

    // Lipa na M-Pesa Online
    if (_onlinePattern.hasMatch(text)) {
      return TransactionType.lipaNaMpesaOnline;
    }

    // Buy Goods (Till) - check before general "sent to"
    if (((lower.contains('paid') && lower.contains(' to ')) ||
         (lower.contains('sent') && lower.contains(' to '))) &&
        (lower.contains('till') || _tillNumberPattern.hasMatch(text))) {
      return TransactionType.buyGoods;
    }

    // Buy Goods newer format
    if (lower.contains('buy goods') || lower.contains('buy goods online')) {
      return TransactionType.buyGoods;
    }

    // Buy Goods - Ksh amount paid to merchant (without till mention)
    // Must not have "for account" (that's PayBill)
    if (RegExp(r'Ksh[\d,]+\.?\d*\s+paid\s+to\s+[A-Z]', caseSensitive: false).hasMatch(text) &&
        !lower.contains('for account')) {
      return TransactionType.buyGoods;
    }

    // Paybill
    if (lower.contains('for account') ||
        lower.contains('pay bill') ||
        lower.contains('paybill')) {
      return TransactionType.payBill;
    }

    // ─── Check airtime ───
    if (_airtimePattern.hasMatch(text)) {
      return TransactionType.airtimePurchase;
    }

    // ─── Check ATM withdrawal ───
    if (_atmPattern.hasMatch(text) ||
        (lower.contains('withdraw') && lower.contains('atm'))) {
      return TransactionType.atmWithdrawal;
    }

    // ─── Check bank transfers ───
    if (_bankTransferPattern.hasMatch(text)) {
      if (lower.contains('from') && lower.contains('bank')) {
        return TransactionType.bankToMpesa;
      }
      return TransactionType.bankTransfer;
    }

    // ─── Check salary ───
    if (_salaryPattern.hasMatch(text)) {
      return TransactionType.salary;
    }

    // ─── Check betting ───
    if (_bettingPattern.hasMatch(text)) {
      return TransactionType.betting;
    }

    // ─── Check international remittance ───
    if (lower.contains('remittance') ||
        lower.contains('western union') ||
        lower.contains('moneygram') ||
        lower.contains('worldremit') ||
        lower.contains('sendwave') ||
        (lower.contains('from abroad') && lower.contains('receive'))) {
      return TransactionType.internationalRemittance;
    }

    // ─── Check request money ───
    if (_requestMoneyPattern.hasMatch(text)) {
      if (lower.contains('sent') || lower.contains('paid')) {
        return TransactionType.requestMoneyFulfillment;
      }
      return TransactionType.requestMoney;
    }

    // ─── Core M-Pesa transfers ───

    // Send money
    if (lower.contains('you have sent') ||
        lower.contains('sent to') ||
        (lower.contains('confirmed') && lower.contains('sent') && !lower.contains('received'))) {
      return TransactionType.sendMoney;
    }

    // Receive money
    if (lower.contains('you have received') ||
        lower.contains('received from') ||
        (lower.contains('confirmed') && lower.contains('received'))) {
      return TransactionType.receiveMoney;
    }

    // Agent withdrawal
    if (lower.contains('withdrawn from') ||
        (lower.contains('withdraw') && lower.contains('agent'))) {
      return TransactionType.agentWithdrawal;
    }

    // Agent deposit
    if (lower.contains('you have deposited') ||
        (lower.contains('deposit') && lower.contains('agent'))) {
      return TransactionType.agentDeposit;
    }

    // ─── Fallback ───

    // If message contains M-PESA indicators but we couldn't classify it
    if (lower.contains('m-pesa') ||
        lower.contains('mpesa') ||
        lower.contains('m-pesa') ||
        lower.contains('safaricom') ||
        _amountPattern.hasMatch(text)) {
      return TransactionType.unknown;
    }

    return null;
  }

  // ─── Amount Extraction ───

  /// Extract the primary transaction amount.
  ///
  /// This is context-aware: for sent/received transactions, it finds the
  /// amount associated with the action (not the fee or balance).
  ///
  /// Uses multiple strategies:
  /// 1. Look for "sent/received/withdrawn/paid KshXXX" pattern
  /// 2. Fallback to first Ksh amount that appears before "Transaction cost"
  /// 3. For reversals, look for "reversal of KshXXX"
  static double? _extractPrimaryAmount(String text, TransactionType type) {
    // Strategy 1: Type-specific amount extraction
    final typeSpecificAmount = _extractTypeSpecificAmount(text, type);
    if (typeSpecificAmount != null) return typeSpecificAmount;

    // Strategy 2: Find all Ksh amounts and pick the right one
    final matches = _amountPattern.allMatches(text).toList();
    if (matches.isEmpty) return null;

    // Find "Transaction cost" position
    final costMatch = _costPattern.firstMatch(text);
    final costPosition = costMatch?.start ?? -1;

    // Filter amounts that appear before "Transaction cost"
    final amountsBeforeCost = matches.where((m) {
      if (costPosition < 0) return true; // No cost mentioned, all valid
      return m.start < costPosition;
    }).toList();

    if (amountsBeforeCost.isEmpty) {
      // If all amounts are after "Transaction cost", message is likely malformed
      // But let's try the first match anyway as a fallback
      final firstStr = matches.first.group(1)?.replaceAll(',', '');
      return double.tryParse(firstStr ?? '');
    }

    // Return the first amount before Transaction cost (usually the main amount)
    final amountStr = amountsBeforeCost.first.group(1)?.replaceAll(',', '');
    if (amountStr == null || amountStr.isEmpty) return null;

    return double.tryParse(amountStr);
  }

  /// Extract amount using type-specific patterns for better accuracy
  static double? _extractTypeSpecificAmount(String text, TransactionType type) {
    RegExp? pattern;

    switch (type) {
      case TransactionType.sendMoney:
      case TransactionType.fulizaDraw:
        // "sent Ksh1,000.00 to" or "You have sent Ksh1,000.00"
        pattern = RegExp(
          r'(?:sent|send)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.receiveMoney:
      case TransactionType.pochiLaBiashara:
      case TransactionType.salary:
        // "received Ksh2,500.00 from" or "You have received Ksh2,500.00"
        pattern = RegExp(
          r'(?:received|receive[d]?)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.agentWithdrawal:
      case TransactionType.atmWithdrawal:
        // "withdrawn Ksh5,000.00 from" or "withdraw Ksh2,000.00"
        pattern = RegExp(
          r'(?:withdrawn|withdraw)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.agentDeposit:
        // "deposited Ksh3,000.00 at"
        pattern = RegExp(
          r'(?:deposited|deposit)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.buyGoods:
      case TransactionType.lipaNaMpesaOnline:
        // "paid Ksh500.00 to" or "Ksh500.00 paid to" or "sent Ksh500.00 to"
        pattern = RegExp(
          r'(?:paid|sent)\s+Ksh([\d,]+\.?\d{0,2})|Ksh([\d,]+\.?\d{0,2})\s+(?:paid|sent)',
          caseSensitive: false,
        );
        break;

      case TransactionType.payBill:
        // "sent Ksh1,000.00 to SAFARICOM" or "Ksh1,000.00 sent to"
        pattern = RegExp(
          r'(?:sent|paid)\s+Ksh([\d,]+\.?\d{0,2})|Ksh([\d,]+\.?\d{0,2})\s+(?:sent|paid)',
          caseSensitive: false,
        );
        break;

      case TransactionType.airtimePurchase:
        // "bought Ksh100.00 of airtime" or "Ksh100.00 of airtime"
        pattern = RegExp(
          r'(?:bought|purchase[d]?)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.reversal:
        // "reversal of Ksh1,000.00" or "reversed Ksh1,000.00"
        pattern = RegExp(
          r'(?:reversal\s+of|reversed)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.mshwariDeposit:
      case TransactionType.kcbMpesaDeposit:
      case TransactionType.goatDeposit:
      case TransactionType.mshwariLockDeposit:
        // "Ksh1,000.00 moved from M-PESA" or "Ksh1,000.00 transferred"
        pattern = RegExp(
          r'Ksh([\d,]+\.?\d{0,2})\s+(?:moved|transferred|transferred?|sent)',
          caseSensitive: false,
        );
        break;

      case TransactionType.mshwariWithdraw:
      case TransactionType.kcbMpesaWithdraw:
      case TransactionType.goatWithdraw:
      case TransactionType.mshwariLockWithdraw:
        // "Ksh1,000.00 moved from M-Shwari" or "Ksh1,000.00 transferred"
        pattern = RegExp(
          r'Ksh([\d,]+\.?\d{0,2})\s+(?:moved|transferred|transferred?)',
          caseSensitive: false,
        );
        break;

      case TransactionType.mshwariLoan:
        // "M-Shwari loan of Ksh2,000.00" or "Ksh2,000.00 M-Shwari loan"
        pattern = RegExp(
          r'(?:loan\s+(?:of\s+)?Ksh|Ksh)([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.kcbMpesaLoan:
        pattern = RegExp(
          r'(?:loan\s+(?:of\s+)?Ksh|Ksh)([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.bankTransfer:
      case TransactionType.bankToMpesa:
        // "Ksh5,000.00 transferred to KCB"
        pattern = RegExp(
          r'Ksh([\d,]+\.?\d{0,2})\s+(?:transferred|transfer)',
          caseSensitive: false,
        );
        break;

      case TransactionType.betting:
        // "Ksh500.00 paid to SPORTPESA" or "sent Ksh500.00 to"
        pattern = RegExp(
          r'(?:sent|paid)\s+Ksh([\d,]+\.?\d{0,2})|Ksh([\d,]+\.?\d{0,2})\s+(?:sent|paid)',
          caseSensitive: false,
        );
        break;

      case TransactionType.internationalRemittance:
        pattern = RegExp(
          r'(?:received|receive[d]?)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.requestMoney:
        // Amount requested
        pattern = RegExp(
          r'(?:request(?:ing|ed)?\s+(?:for\s+)?Ksh|Ksh)([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.requestMoneyFulfillment:
        pattern = RegExp(
          r'(?:sent|paid)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      case TransactionType.fulizaRepayment:
      case TransactionType.fulizaManualRepayment:
        // "Fuliza M-PESA outstanding balance of Ksh500.00" or repaid amount
        pattern = RegExp(
          r'(?:repaid|repayment|paid)\s+Ksh([\d,]+\.?\d{0,2})|Ksh([\d,]+\.?\d{0,2})\s+(?:repaid|paid)',
          caseSensitive: false,
        );
        break;

      case TransactionType.mshwariLoanRepayment:
      case TransactionType.kcbMpesaLoanRepayment:
        pattern = RegExp(
          r'(?:repaid|repayment|paid)\s+Ksh([\d,]+\.?\d{0,2})',
          caseSensitive: false,
        );
        break;

      default:
        return null;
    }


    final match = pattern.firstMatch(text);
    if (match == null) return null;

    // Some patterns have two capture groups (alternation), try both
    final amountStr = (match.group(1) ?? match.group(2))?.replaceAll(',', '');
    if (amountStr == null || amountStr.isEmpty) return null;

    return double.tryParse(amountStr);
  }

  // ─── Fee Extraction ───

  /// Extract transaction fee, returning 0.0 if not found (free transactions)
  static double _extractFee(String text) {
    // Primary pattern: "Transaction cost, Ksh10.00"
    var match = _costPattern.firstMatch(text);

    // Fallback: alternative cost patterns
    if (match == null) {
      match = _altCostPattern.firstMatch(text);
    }

    if (match == null) return 0.0;

    final feeStr = match.group(1)?.replaceAll(',', '');
    if (feeStr == null || feeStr.isEmpty) return 0.0;

    return double.tryParse(feeStr) ?? 0.0;
  }

  // ─── Balance Extraction ───

  /// Extract M-Pesa balance
  static double? _extractBalance(String text) {
    final match = _newBalancePattern.firstMatch(text);
    if (match == null) return null;

    final balanceStr = match.group(1)?.replaceAll(',', '');
    if (balanceStr == null || balanceStr.isEmpty) return null;

    return double.tryParse(balanceStr);
  }

  /// Extract M-Shwari balance
  static double? _extractMshwariBalance(String text) {
    final match = _mshwariBalancePattern.firstMatch(text);
    if (match == null) return null;

    final balanceStr = match.group(1)?.replaceAll(',', '');
    if (balanceStr == null || balanceStr.isEmpty) return null;

    return double.tryParse(balanceStr);
  }

  /// Extract KCB M-Pesa balance
  static double? _extractKcbMpesaBalance(String text) {
    final match = _kcbBalancePattern.firstMatch(text);
    if (match == null) return null;

    final balanceStr = match.group(1)?.replaceAll(',', '');
    if (balanceStr == null || balanceStr.isEmpty) return null;

    return double.tryParse(balanceStr);
  }

  // ─── Counterparty Extraction ───

  /// Extract the counterparty based on transaction type
  static String? _extractCounterparty(String text, TransactionType type) {
    switch (type) {
      case TransactionType.sendMoney:
      case TransactionType.fulizaDraw:
      case TransactionType.requestMoneyFulfillment:
        final match = _sendToPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.receiveMoney:
      case TransactionType.internationalRemittance:
      case TransactionType.salary:
        final match = _receiveFromPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.buyGoods:
      case TransactionType.lipaNaMpesaOnline:
        // Try "paid to X" or "sent to X" pattern
        var match = _buyGoodsPattern.firstMatch(text);
        if (match == null) {
          // Try alternative: "KshXXX paid to MERCHANT NAME"
          match = RegExp(
            r"Ksh[\d,]+\.?\d*\s+paid\s+to\s+([A-Za-z0-9\s\-'&.,()]+?)(?:\s+on\s+\d{1,2}/|\s+\d{1,2}:\d{2}|\.\s*New|\s*$)",
            caseSensitive: false,
          ).firstMatch(text);
        }
        return match?.group(1)?.trim();

      case TransactionType.payBill:
        final match = _payBillPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.agentWithdrawal:
        final match = _withdrawFromPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.agentDeposit:
        final match = _depositAtPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.atmWithdrawal:
        final match = _atmWithdrawPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.airtimePurchase:
        final match = _airtimeForPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.bankTransfer:
      case TransactionType.bankToMpesa:
        final match = _bankNamePattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.reversal:
        // Try to extract original transaction reference
        final refMatch = RegExp(
          r'(?:reversal\s+of|transaction)\s+([A-Z0-9]{7,12})',
          caseSensitive: false,
        ).firstMatch(text);
        return refMatch?.group(1)?.trim();

      case TransactionType.pochiLaBiashara:
        final match = _receiveFromPattern.firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.betting:
        final match = RegExp(
          r'(?:to|for)\s+([A-Za-z]+(?:\s*[A-Za-z]+)*)',
          caseSensitive: false,
        ).firstMatch(text);
        return match?.group(1)?.trim();

      case TransactionType.mshwariDeposit:
        return 'M-Shwari Account';

      case TransactionType.mshwariWithdraw:
        return 'M-Shwari Account';

      case TransactionType.mshwariLoan:
        return 'M-Shwari Loan';

      case TransactionType.mshwariLoanRepayment:
        return 'M-Shwari Loan';

      case TransactionType.mshwariLockDeposit:
      case TransactionType.mshwariLockWithdraw:
        return 'M-Shwari Lock Savings';

      case TransactionType.kcbMpesaDeposit:
        return 'KCB M-Pesa Account';

      case TransactionType.kcbMpesaWithdraw:
        return 'KCB M-Pesa Account';

      case TransactionType.kcbMpesaLoan:
        return 'KCB M-Pesa Loan';

      case TransactionType.kcbMpesaLoanRepayment:
        return 'KCB M-Pesa Loan';

      case TransactionType.fulizaRepayment:
      case TransactionType.fulizaManualRepayment:
        return 'Fuliza M-Pesa';

      case TransactionType.goatDeposit:
      case TransactionType.goatWithdraw:
        return 'M-Pesa G.O.A.T';

      case TransactionType.requestMoney:
        final match = RegExp(
          r"from\s+([A-Za-z0-9\s\-'&.]+?)(?:\s+(?:\d{10}|\+254|on\s+\d{1,2}/|$))",
          caseSensitive: false,
        ).firstMatch(text);
        return match?.group(1)?.trim();

      default:
        return null;
    }
  }

  /// Clean up extracted counterparty name
  static String? _cleanCounterparty(String? name) {
    if (name == null) return null;

    return name
        .trim()
        // Remove "via Service" suffixes
        .replaceAll(RegExp(r'\s+via\s+.*$', caseSensitive: false), '')
        // Remove trailing " -" or " -" before other text got removed
        .replaceAll(RegExp(r'\s*-\s*$'), '')
        // Remove trailing punctuation
        .replaceAll(RegExp(r'[.,;:()]+$'), '')
        .trim()
        // Normalize multiple spaces
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  // ─── Phone Number Extraction ───

  /// Extract Kenyan phone number from message
  static String? _extractPhoneNumber(String text) {
    final match = _phonePattern.firstMatch(text);
    if (match == null) return null;

    // Return in standard format
    final digits = match.group(1);
    if (digits == null) return null;

    return '0$digits';
  }

  // ─── Confirmation Code Extraction ───

  /// Extract M-Pesa confirmation code
  /// Usually appears at the start of the message, e.g. "S12345ABCD Confirmed."
  static String? _extractConfirmationCode(String text) {
    // First word before "Confirmed" or "confirmed"
    final confirmedMatch = RegExp(
      r'^\s*([A-Z0-9]{7,12})\s+(?:Confirmed|confirmed)',
    ).firstMatch(text);

    if (confirmedMatch != null) {
      return confirmedMatch.group(1);
    }

    // Fallback to general pattern
    final match = _confirmationCodePattern.firstMatch(text);
    return match?.group(1);
  }

  // ─── Till Number Extraction ───

  /// Extract till number for Buy Goods transactions
  static String? _extractTillNumber(String text) {
    final match = _tillNumberPattern.firstMatch(text);
    return match?.group(1);
  }

  // ─── Account Number Extraction ───

  /// Extract paybill account number
  static String? _extractAccountNumber(String text) {
    final match = _accountNumberPattern.firstMatch(text);
    return match?.group(1)?.trim();
  }

  // ─── Fuliza Extraction ───

  /// Extract Fuliza amount used
  static double? _extractFulizaAmount(String text) {
    final match = _fulizaAmountPattern.firstMatch(text);
    if (match == null) return null;

    final amountStr = match.group(1)?.replaceAll(',', '');
    if (amountStr == null || amountStr.isEmpty) return null;

    return double.tryParse(amountStr);
  }

  /// Extract outstanding Fuliza balance
  static double? _extractFulizaOutstanding(String text) {
    final match = _fulizaOutstandingPattern.firstMatch(text);
    if (match == null) return null;

    final amountStr = match.group(1)?.replaceAll(',', '');
    if (amountStr == null || amountStr.isEmpty) return null;

    return double.tryParse(amountStr);
  }

  // ─── Daily Limit Extraction ───

  /// Extract remaining daily transaction limit
  static double? _extractDailyLimit(String text) {
    final match = _dailyLimitPattern.firstMatch(text);
    if (match == null) return null;

    final limitStr = match.group(1)?.replaceAll(',', '');
    if (limitStr == null || limitStr.isEmpty) return null;

    return double.tryParse(limitStr);
  }

  // ─── Timestamp Extraction ───

  /// Extract timestamp from message.
  ///
  /// M-Pesa messages use DD/MM/YY format (Kenyan format).
  /// Falls back to current time if no timestamp found.
  static DateTime _extractTimestamp(String text) {
    final match = _timestampPattern.firstMatch(text);
    if (match == null) {
      return DateTime.now();
    }

    try {
      final day = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final yearStr = match.group(3)!;
      var hour = int.parse(match.group(4)!);
      final minute = int.parse(match.group(5)!);
      final period = match.group(6)!.toUpperCase();

      // Handle 2-digit vs 4-digit year
      final year = yearStr.length == 2 ? 2000 + int.parse(yearStr) : int.parse(yearStr);

      // Convert 12-hour to 24-hour format
      if (period == 'PM' && hour != 12) {
        hour += 12;
      } else if (period == 'AM' && hour == 12) {
        hour = 0;
      }

      // Validate ranges
      if (day < 1 || day > 31 || month < 1 || month > 12 || hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        return DateTime.now();
      }

      return DateTime(year, month, day, hour, minute);
    } catch (e) {
      return DateTime.now();
    }
  }

  // ─── Notes Extraction ───

  /// Extract additional notes from message
  static String? _extractNotes(String text, TransactionType type) {
    final notes = <String>[];

    // Check for Fuliza usage
    if (type == TransactionType.fulizaDraw) {
      final outstanding = _extractFulizaOutstanding(text);
      if (outstanding != null && outstanding > 0) {
        notes.add('Outstanding Fuliza balance: Ksh${outstanding.toStringAsFixed(2)}');
      }
    }

    // Check for daily limit info
    final limit = _extractDailyLimit(text);
    if (limit != null) {
      notes.add('Daily limit remaining: Ksh${limit.toStringAsFixed(2)}');
    }

    // Check for promotional messages
    if (text.toLowerCase().contains('dial *334#') ||
        text.toLowerCase().contains('to move money')) {
      notes.add('Promotional: *334# service mentioned');
    }

    if (text.toLowerCase().contains('pochi la biashara')) {
      notes.add('Pochi la Biashara transaction');
    }

    return notes.isEmpty ? null : notes.join('. ');
  }

  // ─── Balance Enquiry Parser ───

  /// Special parser for balance enquiry messages
  static ParseResult _parseBalanceEnquiry(String text) {
    final balance = _extractBalance(text);
    final confirmationCode = _extractConfirmationCode(text);
    final timestamp = _extractTimestamp(text);

    return ParseResult.success(
      ParsedTransaction(
        type: TransactionType.balanceEnquiry,
        amount: 0.0,
        fee: 0.0,
        balance: balance,
        confirmationCode: confirmationCode,
        timestamp: timestamp,
        rawMessage: text,
        counterparty: 'Safaricom',
      ),
    );
  }

  // ─── Utility Methods ───

  /// Check if a message appears to be an M-Pesa message
  static bool isMpesaMessage(String text) {
    if (text.trim().isEmpty) return false;

    final lower = text.toLowerCase();
    return lower.contains('m-pesa') ||
        lower.contains('mpesa') ||
        lower.contains('safaricom') ||
        lower.contains('m-shwari') ||
        lower.contains('fuliza') ||
        lower.contains('confirmed') ||
        _amountPattern.hasMatch(text);
  }

  /// Batch parse multiple messages
  static List<ParseResult> parseMultiple(List<String> messages) {
    return messages.map((msg) => parse(msg)).toList();
  }

  /// Get statistics about a batch of parse results
  static Map<String, dynamic> getStatistics(List<ParseResult> results) {
    final successful = results.where((r) => r.success).toList();
    final failed = results.where((r) => !r.success).toList();

    final typeCounts = <String, int>{};
    for (final result in successful) {
      final typeName = result.transaction!.type.label;
      typeCounts[typeName] = (typeCounts[typeName] ?? 0) + 1;
    }

    final totalAmount = successful.fold<double>(
      0,
      (sum, r) => sum + r.transaction!.amount,
    );

    final totalFees = successful.fold<double>(
      0,
      (sum, r) => sum + r.transaction!.fee,
    );

    return {
      'totalMessages': results.length,
      'successful': successful.length,
      'failed': failed.length,
      'successRate': results.isEmpty ? 0 : successful.length / results.length,
      'totalAmount': totalAmount,
      'totalFees': totalFees,
      'typeDistribution': typeCounts,
      'errors': failed.map((r) => r.errorMessage).toList(),
    };
  }
}
