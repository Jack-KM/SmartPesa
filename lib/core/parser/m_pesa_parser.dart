import 'package:smartpesa/data/models/parsed_transaction.dart';
import 'package:smartpesa/data/models/transaction_type.dart';

/// Result of parsing an M-Pesa SMS message.
class ParseResult {
  final bool success;
  final ParsedTransaction? transaction;
  final String? errorMessage;

  ParseResult.success(this.transaction)
      : success = true,
        errorMessage = null;

  ParseResult.failure(this.errorMessage)
      : success = false,
        transaction = null;

  @override
  String toString() => success
      ? 'ParseResult.success($transaction)'
      : 'ParseResult.failure($errorMessage)';
}

/// Comprehensive parser for Safaricom M-Pesa SMS messages.
///
/// Handles long-form (traditional SMS) and short-form (My OneApp) formats,
/// including Fuliza, M-Shwari, KCB M-Pesa, Buy Goods, Paybill, airtime,
/// agent transactions, reversals, salary, betting, and balance enquiries.
///
/// ```dart
/// final result = MPesaParser.parse(smsText);
/// if (result.success) {
///   print(result.transaction!.amount);
/// }
/// ```
class MPesaParser {
  MPesaParser._();

  // ── Core regex patterns ──────────────────────────────────────

  /// Amount: Ksh50.00, Ksh 50.00, KSH.50, Ksh1,234.56
  static final _amountRe = RegExp(
    r'Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Confirmation code: first word of the message (10 alphanumeric chars)
  static final _refRe = RegExp(r'^([A-Z0-9]{8,12})\s', caseSensitive: true);

  /// Balance: "New M-PESA balance is Ksh1,234.56"
  static final _balanceRe = RegExp(
    r'(?:new\s+)?M-?PESA\s+balance\s+(?:is\s+)?Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Transaction fee: "Transaction cost, Ksh10.00" or "Transaction cost Ksh0"
  static final _feeRe = RegExp(
    r'(?:transaction\s+cost|transaction\s+fee)[,\s]*Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Access fee (Fuliza): "Access Fee charged Ksh 0.50"
  static final _accessFeeRe = RegExp(
    r'access\s+fee\s+charged\s+Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Daily limit remaining
  static final _dailyLimitRe = RegExp(
    r'(?:amount\s+you\s+can\s+transact\s+within\s+the\s+day\s+is|daily\s+limit)[:\s]*(?:Ksh)?([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Phone number: 07XX, 01XX, +2547XX, +2541XX, masked 0758***343
  static final _phoneRe = RegExp(
    r'(?:\+254|0)([17]\d{2}[\d*]{3}[\d*]{3})',
  );

  /// Date format 1: "on 9/7/26 at 2:33 PM" or "on 30/06/2026 at 11:08 PM"
  static final _dateShortRe = RegExp(
    r'on\s+(\d{1,2})/(\d{1,2})/(\d{2,4})\s+at\s+(\d{1,2}):(\d{2})\s*(AM|PM)',
    caseSensitive: false,
  );

  /// Date format 2: "on 9th Jul 2026 at 2:33 pm" or "on 7th Jul 2026 at 11:57 am"
  static final _dateLongRe = RegExp(
    r'on\s+(\d{1,2})(?:st|nd|rd|th)\s+(\w{3})\s+(\d{4})\s+at\s+(\d{1,2}):(\d{2})\s*(am|pm)',
    caseSensitive: false,
  );

  /// Till number
  static final _tillRe = RegExp(
    r'(?:till\s*(?:number)?|till)[:\s#]*(\d{4,8})',
    caseSensitive: false,
  );

  /// Paybill account number: "for account 254715485059"
  static final _accountRe = RegExp(
    r'for\s+account\s+([A-Za-z0-9\-/_#@.]+)',
    caseSensitive: false,
  );

  /// Fuliza outstanding: "Total Fuliza M-PESA outstanding amount is Ksh710.32"
  static final _fulizaOutstandingRe = RegExp(
    r'(?:total\s+)?fuliza\s+M-?PESA\s+(?:outstanding\s+(?:amount\s+)?)?(?:is\s+)?Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Fuliza amount: "Fuliza M-PESA amount is Ksh 50.00"
  static final _fulizaAmountRe = RegExp(
    r'fuliza\s+M-?PESA\s+amount\s+is\s+Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  // ── Month name lookup for long date format ──

  static const _months = {
    'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,
    'may': 5, 'jun': 6, 'jul': 7, 'aug': 8,
    'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  };

  // ── Public API ───────────────────────────────────────────────

  /// Parse an M-Pesa SMS message into a [ParsedTransaction].
  static ParseResult parse(String messageText) {
    final text = messageText.trim();
    if (text.isEmpty) return ParseResult.failure('Empty message');

    // Must look like an M-Pesa message
    if (!isMpesaMessage(text)) {
      return ParseResult.failure('Not a recognizable M-Pesa message');
    }

    final lower = text.toLowerCase();

    // Detect transaction type
    final type = _detectType(text, lower);
    if (type == null) {
      return ParseResult.failure('Could not determine transaction type');
    }

    // Balance enquiry is a special case
    if (type == TransactionType.balanceEnquiry) {
      return _parseBalanceEnquiry(text);
    }

    try {
      final amount = _extractAmount(text, lower, type);
      if (amount == null) {
        return ParseResult.failure('Could not extract transaction amount');
      }

      return ParseResult.success(ParsedTransaction(
        type: type,
        amount: amount,
        fee: _extractFee(text, lower),
        balance: _extractDouble(text, _balanceRe),
        counterparty: _extractCounterparty(text, lower, type),
        phoneNumber: _extractPhone(text),
        confirmationCode: _extractRef(text),
        timestamp: _extractTimestamp(text),
        accountNumber: _extractString(text, _accountRe),
        tillNumber: _extractString(text, _tillRe),
        fulizaAmount: _extractDouble(text, _fulizaAmountRe),
        fulizaOutstanding: _extractFulizaOutstanding(text, lower),
        dailyLimitRemaining: _extractDouble(text, _dailyLimitRe),
        mshwariBalance: null,
        kcbMpesaBalance: null,
        rawMessage: text,
        notes: _buildNotes(text, lower, type),
      ));
    } catch (e) {
      return ParseResult.failure('Parse error: $e');
    }
  }

  /// Check if a message appears to be from M-Pesa.
  static bool isMpesaMessage(String text) {
    final lower = text.toLowerCase();
    return lower.contains('m-pesa') ||
        lower.contains('mpesa') ||
        lower.contains('safaricom') ||
        lower.contains('m-shwari') ||
        lower.contains('fuliza') ||
        lower.contains('confirmed') ||
        lower.contains('ksh');
  }

  /// Batch parse multiple messages.
  static List<ParseResult> parseMultiple(List<String> messages) {
    return messages.map(parse).toList();
  }

  // ── Type Detection ───────────────────────────────────────────

  /// Detect the transaction type using keyword priority.
  /// More specific patterns are checked before general ones.
  static TransactionType? _detectType(String text, String lower) {
    // ── Non-transaction ──
    if (_hasAny(lower, ['balance enquiry', 'your m-pesa balance is', 'your m-pesa balance'])) {
      return TransactionType.balanceEnquiry;
    }

    // ── Reversal ──
    if (_hasAny(lower, ['reversal', 'reversed', 'transaction reversal'])) {
      return TransactionType.reversal;
    }

    // ── Fuliza (check before send/receive) ──
    if (lower.contains('fuliza')) {
      if (_hasAny(lower, ['outstanding']) && _hasAny(lower, ['repay', 'paid'])) {
        return TransactionType.fulizaManualRepayment;
      }
      if (_hasAny(lower, ['repaid']) || (lower.contains('received') && lower.contains('fuliza'))) {
        return TransactionType.fulizaRepayment;
      }
      if (_hasAny(lower, ['sent', 'paid', 'amount is', 'amount sent'])) {
        return TransactionType.fulizaDraw;
      }
    }

    // ── M-Shwari ──
    if (lower.contains('m-shwari') || lower.contains('mshwari')) {
      if (_hasAny(lower, ['lock savings', 'm-shwari lock'])) {
        return lower.contains('from m-pesa') || lower.contains('to lock')
            ? TransactionType.mshwariLockDeposit
            : TransactionType.mshwariLockWithdraw;
      }
      if (_hasAny(lower, ['repay', 'repayment'])) return TransactionType.mshwariLoanRepayment;
      if (lower.contains('loan')) return TransactionType.mshwariLoan;
      if (_hasAny(lower, ['from m-shwari', 'from mshwari'])) return TransactionType.mshwariWithdraw;
      return TransactionType.mshwariDeposit;
    }

    // ── KCB M-Pesa ──
    if (_hasAny(lower, ['kcb m-pesa', 'kcb mpesa'])) {
      if (_hasAny(lower, ['repay', 'repayment'])) return TransactionType.kcbMpesaLoanRepayment;
      if (lower.contains('loan')) return TransactionType.kcbMpesaLoan;
      if (_hasAny(lower, ['from kcb'])) return TransactionType.kcbMpesaWithdraw;
      return TransactionType.kcbMpesaDeposit;
    }

    // ── G.O.A.T ──
    if (RegExp(r'g\.?o\.?a\.?t|m-pesa\s+goal', caseSensitive: false).hasMatch(text)) {
      return lower.contains('from m-pesa') || lower.contains('deposit')
          ? TransactionType.goatDeposit
          : TransactionType.goatWithdraw;
    }

    // ── Merchant payments ──
    if (_hasAny(lower, ['pochi la biashara'])) return TransactionType.pochiLaBiashara;
    if (_hasAny(lower, ['lipa na m-pesa online', 'm-pesa checkout', 'online payment'])) {
      return TransactionType.lipaNaMpesaOnline;
    }

    // Buy Goods / Till
    if (_hasAny(lower, ['buy goods', 'till number', 'till ']) &&
        _hasAny(lower, ['paid', 'sent'])) {
      return TransactionType.buyGoods;
    }
    // "KshXXX paid to NAME" without "for account" = Buy Goods
    if (RegExp(r'Ksh[\d,.]+\s+paid\s+to\s+', caseSensitive: false).hasMatch(text) &&
        !lower.contains('for account')) {
      return TransactionType.buyGoods;
    }

    // Paybill
    if (_hasAny(lower, ['for account', 'pay bill', 'paybill'])) {
      return TransactionType.payBill;
    }

    // ── Airtime ──
    if (_hasAny(lower, ['airtime', 'bought.*airtime', 'airtime purchase'])) {
      return TransactionType.airtimePurchase;
    }

    // ── ATM ──
    if (lower.contains('atm') && _hasAny(lower, ['withdraw', 'withdrawal'])) {
      return TransactionType.atmWithdrawal;
    }

    // ── Bank transfer ──
    if (RegExp(r'transfer(?:red)?\s+(?:to|from)\s+(?:kcb|equity|co-?op|absa|standard\s+chartered|dtb|i&m|ncba|stanbic|barclays|family\s+bank)', caseSensitive: false).hasMatch(text)) {
      return lower.contains('from') && lower.contains('bank')
          ? TransactionType.bankToMpesa
          : TransactionType.bankTransfer;
    }

    // ── Salary ──
    if (_hasAny(lower, ['salary', 'wage', 'mshahara', 'payment from employer'])) {
      return TransactionType.salary;
    }

    // ── Betting ──
    if (_hasAny(lower, ['sportpesa', 'betika', 'odibets', 'mozzart', '1xbet', 'betway', 'shabiki', 'mcheza'])) {
      return TransactionType.betting;
    }

    // ── International remittance ──
    if (_hasAny(lower, ['remittance', 'western union', 'moneygram', 'worldremit', 'sendwave', 'from abroad'])) {
      return TransactionType.internationalRemittance;
    }

    // ── Request money ──
    if (_hasAny(lower, ['request for money', 'money request'])) {
      return _hasAny(lower, ['sent', 'paid'])
          ? TransactionType.requestMoneyFulfillment
          : TransactionType.requestMoney;
    }

    // ── Core transfers ──
    if (_hasAny(lower, ['you have sent', 'sent to', 'confirmed.*sent'])) {
      if (!lower.contains('received')) return TransactionType.sendMoney;
    }
    if (_hasAny(lower, ['you have received', 'received from', 'confirmed.*received'])) {
      return TransactionType.receiveMoney;
    }

    // ── Agent transactions ──
    if (_hasAny(lower, ['withdrawn from', 'withdraw.*agent'])) return TransactionType.agentWithdrawal;
    if (_hasAny(lower, ['you have deposited', 'deposit.*agent', 'give.*cash to'])) return TransactionType.agentDeposit;

    // ── Fallback ──
    if (isMpesaMessage(text)) return TransactionType.unknown;
    return null;
  }

  // ── Amount Extraction ────────────────────────────────────────

  /// Extract the primary transaction amount.
  static double? _extractAmount(String text, String lower, TransactionType type) {
    // Fuliza: "Fuliza M-PESA amount is Ksh 50.00"
    if (type == TransactionType.fulizaDraw ||
        type == TransactionType.fulizaRepayment ||
        type == TransactionType.fulizaManualRepayment) {
      final fulizaAmount = _extractDouble(text, _fulizaAmountRe);
      if (fulizaAmount != null) return fulizaAmount;
    }

    // Reversal: "reversal of Ksh1,000.00"
    if (type == TransactionType.reversal) {
      final match = RegExp(
        r'(?:reversal\s+of|reversed)\s+Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
        caseSensitive: false,
      ).firstMatch(text);
      if (match != null) return _parseAmountStr(match.group(1));
    }

    // Type-specific: look for amount near the action verb
    final actionAmount = _extractActionAmount(text, lower, type);
    if (actionAmount != null) return actionAmount;

    // Fallback: first Ksh amount before "Transaction cost" / "Access Fee"
    final matches = _amountRe.allMatches(text).toList();
    if (matches.isEmpty) return null;

    final costPos = _feeRe.firstMatch(text)?.start ??
        _accessFeeRe.firstMatch(text)?.start ??
        -1;

    final beforeCost = matches.where((m) => costPos < 0 || m.start < costPos).toList();
    final target = beforeCost.isNotEmpty ? beforeCost.first : matches.first;
    return _parseAmountStr(target.group(1));
  }

  /// Extract amount near the action verb for the given type.
  static double? _extractActionAmount(String text, String lower, TransactionType type) {
    // Build the verb pattern based on type
    String verb;
    switch (type) {
      case TransactionType.sendMoney:
      case TransactionType.fulizaDraw:
      case TransactionType.requestMoneyFulfillment:
      case TransactionType.payBill:
      case TransactionType.betting:
        verb = r'(?:sent|send|paid)';
        break;
      case TransactionType.receiveMoney:
      case TransactionType.salary:
      case TransactionType.internationalRemittance:
      case TransactionType.pochiLaBiashara:
        verb = r'(?:received|receive[d]?)';
        break;
      case TransactionType.agentWithdrawal:
      case TransactionType.atmWithdrawal:
        verb = r'(?:withdrawn|withdraw)';
        break;
      case TransactionType.agentDeposit:
        verb = r'(?:deposited|deposit|give)';
        break;
      case TransactionType.buyGoods:
      case TransactionType.lipaNaMpesaOnline:
        verb = r'(?:paid|sent)';
        break;
      case TransactionType.airtimePurchase:
        verb = r'(?:bought|purchase[d]?)';
        break;
      case TransactionType.mshwariLoanRepayment:
      case TransactionType.kcbMpesaLoanRepayment:
        verb = r'(?:repaid|repayment|paid)';
        break;
      case TransactionType.bankTransfer:
      case TransactionType.bankToMpesa:
        verb = r'(?:transferred|transfer)';
        break;
      default:
        return null;
    }

    // "verb KshXXX" or "KshXXX verb"
    final pattern = RegExp(
      verb + r'\s+Ksh\s*\.?\s*([\d,]+\.?\d{0,2})|Ksh\s*\.?\s*([\d,]+\.?\d{0,2})\s+' + verb,
      caseSensitive: false,
    );

    final match = pattern.firstMatch(text);
    if (match == null) return null;
    return _parseAmountStr(match.group(1) ?? match.group(2));
  }

  // ── Fee Extraction ───────────────────────────────────────────

  /// Extract transaction fee. Checks "Transaction cost" first,
  /// then "Access Fee" (Fuliza format).
  static double _extractFee(String text, String lower) {
    return _extractDouble(text, _feeRe) ??
        _extractDouble(text, _accessFeeRe) ??
        0.0;
  }

  // ── Counterparty Extraction ──────────────────────────────────

  static String? _extractCounterparty(String text, String lower, TransactionType type) {
    switch (type) {
      case TransactionType.sendMoney:
      case TransactionType.fulizaDraw:
      case TransactionType.requestMoneyFulfillment:
        return _extractNameAfter(text, r'(?:sent|send)\s+Ksh\s*\.?\s*[\d,.]+\s+to\s+');

      case TransactionType.receiveMoney:
      case TransactionType.internationalRemittance:
      case TransactionType.salary:
      case TransactionType.pochiLaBiashara:
        return _extractNameAfter(text, r'(?:received|receive[d]?)\s+Ksh\s*\.?\s*[\d,.]+\s+from\s+');

      case TransactionType.buyGoods:
      case TransactionType.lipaNaMpesaOnline:
        return _extractNameAfter(text, r'(?:paid|sent)\s+Ksh\s*\.?\s*[\d,.]+\s+(?:to|for)\s+') ??
            _extractNameAfter(text, r'Ksh\s*\.?\s*[\d,.]+\s+paid\s+to\s+');

      case TransactionType.payBill:
        return _extractNameAfter(text, r'(?:sent|paid)\s+Ksh\s*\.?\s*[\d,.]+\s+to\s+');

      case TransactionType.agentWithdrawal:
        return _extractNameAfter(text, r'(?:withdrawn|withdraw)\s+Ksh\s*\.?\s*[\d,.]+\s+from\s+(?:agent\s+)?');

      case TransactionType.agentDeposit:
        return _extractNameAfter(text, r'(?:deposited|deposit|give)\s+Ksh\s*\.?\s*[\d,.]+\s+(?:at|to|cash\s+to)\s+(?:agent\s+)?');

      case TransactionType.atmWithdrawal:
        return _extractNameAfter(text, r'(?:withdrawn|withdraw)\s+Ksh\s*\.?\s*[\d,.]+\s+from\s+');

      case TransactionType.betting:
        return _extractNameAfter(text, r'(?:to|for)\s+');

      case TransactionType.bankTransfer:
      case TransactionType.bankToMpesa:
        return _extractNameAfter(text, r'(?:to|from)\s+');

      case TransactionType.reversal:
        final refMatch = RegExp(r'(?:reversal\s+of|transaction)\s+([A-Z0-9]{7,12})', caseSensitive: false).firstMatch(text);
        return refMatch?.group(1)?.trim();

      // Financial products have fixed counterparties
      case TransactionType.mshwariDeposit:
      case TransactionType.mshwariWithdraw:
        return 'M-Shwari Account';
      case TransactionType.mshwariLoan:
      case TransactionType.mshwariLoanRepayment:
        return 'M-Shwari Loan';
      case TransactionType.mshwariLockDeposit:
      case TransactionType.mshwariLockWithdraw:
        return 'M-Shwari Lock Savings';
      case TransactionType.kcbMpesaDeposit:
      case TransactionType.kcbMpesaWithdraw:
        return 'KCB M-Pesa Account';
      case TransactionType.kcbMpesaLoan:
      case TransactionType.kcbMpesaLoanRepayment:
        return 'KCB M-Pesa Loan';
      case TransactionType.fulizaRepayment:
      case TransactionType.fulizaManualRepayment:
        return 'Fuliza M-Pesa';
      case TransactionType.goatDeposit:
      case TransactionType.goatWithdraw:
        return 'M-Pesa G.O.A.T';

      default:
        return null;
    }
  }

  /// Extract a name/counterparty after a regex pattern.
  /// Stops at known delimiters: phone number, date, "on", "via", end of line.
  static String? _extractNameAfter(String text, String patternStr) {
    final pattern = RegExp(patternStr, caseSensitive: false);
    final match = pattern.firstMatch(text);
    if (match == null) return null;

    final rest = text.substring(match.end);

    // Take everything up to the first delimiter
    final nameMatch = RegExp(
      r"^([A-Za-z0-9][A-Za-z0-9\s\-'&.,()]*?)(?:\s+(?:\d{3}[\d*]{3}[\d*]{3,4}|\d{10}|\+254|on\s+\d|via\s|for\s+account|\.\s*New|\.\s*Transaction|\.\s*$|\(|$))",
    ).firstMatch(rest);

    if (nameMatch == null) {
      // Fallback: take everything up to end or period
      final fallback = rest.split(RegExp(r'\.\s|on\s+\d|via\s')).first.trim();
      return _cleanName(fallback);
    }

    return _cleanName(nameMatch.group(1));
  }

  /// Clean up a counterparty name.
  static String? _cleanName(String? name) {
    if (name == null) return null;
    final cleaned = name
        .trim()
        .replaceAll(RegExp(r'\s+via\s+.*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*-\s*$'), '')
        .replaceAll(RegExp(r'[.,;:()]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  // ── Timestamp Extraction ─────────────────────────────────────

  /// Extract timestamp. Handles both DD/M/YY and DDth Mon YYYY formats.
  static DateTime _extractTimestamp(String text) {
    // Try short format: "on 9/7/26 at 2:33 PM"
    final short = _dateShortRe.firstMatch(text);
    if (short != null) {
      return _buildDateTime(
        day: int.parse(short.group(1)!),
        month: int.parse(short.group(2)!),
        yearStr: short.group(3)!,
        hour: int.parse(short.group(4)!),
        minute: int.parse(short.group(5)!),
        period: short.group(6)!.toUpperCase(),
      );
    }

    // Try long format: "on 9th Jul 2026 at 2:33 pm"
    final long = _dateLongRe.firstMatch(text);
    if (long != null) {
      final monthNum = _months[long.group(2)!.toLowerCase()];
      if (monthNum != null) {
        return _buildDateTime(
          day: int.parse(long.group(1)!),
          month: monthNum,
          yearStr: long.group(3)!,
          hour: int.parse(long.group(4)!),
          minute: int.parse(long.group(5)!),
          period: long.group(6)!.toUpperCase(),
        );
      }
    }

    return DateTime.now();
  }

  static DateTime _buildDateTime({
    required int day,
    required int month,
    required String yearStr,
    required int hour,
    required int minute,
    required String period,
  }) {
    final year = yearStr.length == 2 ? 2000 + int.parse(yearStr) : int.parse(yearStr);

    if (period == 'PM' && hour != 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;

    if (day < 1 || day > 31 || month < 1 || month > 12 || hour > 23 || minute > 59) {
      return DateTime.now();
    }

    return DateTime(year, month, day, hour, minute);
  }

  // ── Fuliza Outstanding ───────────────────────────────────────

  /// Extract outstanding Fuliza, skipping the "amount is" match
  /// which is the transaction amount, not the outstanding balance.
  static double? _extractFulizaOutstanding(String text, String lower) {
    // Look for "outstanding amount is KshXXX" or "outstanding ... KshXXX"
    final match = RegExp(
      r'outstanding\s+(?:amount\s+is\s+)?Ksh\s*\.?\s*([\d,]+\.?\d{0,2})',
      caseSensitive: false,
    ).firstMatch(text);
    if (match != null) return _parseAmountStr(match.group(1));
    return null;
  }

  // ── Notes ────────────────────────────────────────────────────

  static String? _buildNotes(String text, String lower, TransactionType type) {
    final notes = <String>[];

    // Source app
    if (lower.contains('my oneapp') || lower.contains('via my oneapp')) {
      notes.add('Via My OneApp');
    }

    // Fuliza usage
    if (type == TransactionType.fulizaDraw) {
      final outstanding = _extractFulizaOutstanding(text, lower);
      if (outstanding != null && outstanding > 0) {
        notes.add('Outstanding Fuliza: Ksh${outstanding.toStringAsFixed(2)}');
      }
    }

    // Daily limit
    final limit = _extractDouble(text, _dailyLimitRe);
    if (limit != null) {
      notes.add('Daily limit remaining: Ksh${limit.toStringAsFixed(2)}');
    }

    return notes.isEmpty ? null : notes.join('. ');
  }

  // ── Balance Enquiry ──────────────────────────────────────────

  static ParseResult _parseBalanceEnquiry(String text) {
    return ParseResult.success(ParsedTransaction(
      type: TransactionType.balanceEnquiry,
      amount: 0.0,
      fee: 0.0,
      balance: _extractDouble(text, _balanceRe),
      confirmationCode: _extractRef(text),
      timestamp: _extractTimestamp(text),
      rawMessage: text,
      counterparty: 'Safaricom',
    ));
  }

  // ── Helpers ──────────────────────────────────────────────────

  /// Extract the confirmation/reference code (first word, 8-12 alphanumeric).
  static String? _extractRef(String text) {
    return _refRe.firstMatch(text)?.group(1);
  }

  /// Extract phone number, handling masked format (0758***343).
  static String? _extractPhone(String text) {
    final match = _phoneRe.firstMatch(text);
    if (match == null) return null;
    final digits = match.group(1);
    if (digits == null) return null;
    return '0$digits';
  }

  /// Extract a double from the first capture group of a regex.
  static double? _extractDouble(String text, RegExp pattern) {
    final match = pattern.firstMatch(text);
    if (match == null) return null;
    return _parseAmountStr(match.group(1));
  }

  /// Extract a string from the first capture group of a regex.
  static String? _extractString(String text, RegExp pattern) {
    return pattern.firstMatch(text)?.group(1)?.trim();
  }

  /// Parse an amount string like "1,234.56" into a double.
  static double? _parseAmountStr(String? str) {
    if (str == null || str.isEmpty) return null;
    return double.tryParse(str.replaceAll(',', ''));
  }

  /// Check if [text] contains any of the [keywords].
  static bool _hasAny(String text, List<String> keywords) {
    for (final kw in keywords) {
      if (kw.contains('.*')) {
        if (RegExp(kw, caseSensitive: false).hasMatch(text)) return true;
      } else {
        if (text.contains(kw)) return true;
      }
    }
    return false;
  }
}
