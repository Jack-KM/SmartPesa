import 'package:smartpesa/data/models/parsed_transaction.dart';
import 'package:smartpesa/data/models/transaction_type.dart';

/// Result of parsing an M-Pesa SMS message.
class ParseResult {
  final bool success;
  final ParsedTransaction? transaction;
  final String? errorMessage;

  const ParseResult.success(this.transaction)
      : success = true,
        errorMessage = null;

  const ParseResult.failure(this.errorMessage)
      : success = false,
        transaction = null;

  @override
  String toString() => success
      ? 'ParseResult.success($transaction)'
      : 'ParseResult.failure($errorMessage)';
}

/// Minimal, focused parser for Safaricom M-Pesa SMS messages.
///
/// Handles only the common transaction formats observed in real messages:
/// send money (long & short form), paybill, agent deposit (long & short form),
/// agent withdrawal, Fuliza draw, Fuliza repayment and airtime purchase.
///
/// Extend [_detectType] / [_build] when new formats need to be supported.
class MPesaParser {
  MPesaParser._();

  static final RegExp _amountRe = RegExp(r'K[Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})');

  static final RegExp _confirmationRe = RegExp(
    r'^([A-Z0-9]{8,14})\s*\n?\s*confirmed',
    caseSensitive: false,
  );

  static final RegExp _balanceRe = RegExp(
    r'(?:new|your)\s+m-?pesa\s+balance\s+is\s+(?:k?sh\.?\s*)?([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _feeRe = RegExp(
    r'transaction\s+cost,?\s*k?sh\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _accessFeeRe = RegExp(
    r'access\s+fee\s+charged\s+k?sh\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _fulizaAmountRe = RegExp(
    r'fuliza\s+m-?pesa\s+amount\s+is\s+k?sh\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _fulizaOutstandingRe = RegExp(
    r'total\s+fuliza\s+m-?pesa\s+outstanding\s+amount\s+is\s+k?sh\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _fulizaLimitRe = RegExp(
    r'available\s+fuliza\s+m-?pesa\s+limit\s+is\s+k?sh\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _dailyLimitRe = RegExp(
    r'amount\s+you\s+can\s+transact\s+within\s+the\s+day\s+is\s+([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  static final RegExp _phoneRe = RegExp(r'0\d{2,3}[\d*]{3,}');

  // More flexible date patterns to handle variations in M-Pesa messages
  static final RegExp _dateShortRe = RegExp(
    r'on\s+(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})(?:\s+at)?\s+(\d{1,2}):(\d{2})\s*(am|pm)?',
    caseSensitive: false,
  );

  static final RegExp _dateLongRe = RegExp(
    r'on\s+(\d{1,2})(?:st|nd|rd|th)?\s+(\w{3,9})\s+(\d{4})(?:\s+at)?\s+(\d{1,2}):(\d{2})\s*(am|pm)?',
    caseSensitive: false,
  );

  static const Map<String, int> _months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };

  /// Parse a single M-Pesa SMS [messageText] into a [ParsedTransaction].
  static ParseResult parse(String messageText) {
    final text = messageText.trim();
    if (text.isEmpty) return const ParseResult.failure('Empty message');
    if (!_isMpesaMessage(text)) {
      return const ParseResult.failure('Not a recognizable M-Pesa message');
    }

    final type = _detectType(text);
    if (type == null) {
      return const ParseResult.failure('Could not determine transaction type');
    }

    try {
      return ParseResult.success(_build(text, type));
    } catch (e) {
      return ParseResult.failure('Parse error: $e');
    }
  }

  /// Returns true if the message looks like an M-Pesa / Safaricom message.
  static bool _isMpesaMessage(String text) {
    final lower = text.toLowerCase();
    return lower.contains('confirmed') ||
        lower.contains('m-pesa') ||
        lower.contains('mpesa') ||
        lower.contains('fuliza') ||
        lower.contains('safaricom');
  }

  /// Parse a batch of messages.
  static List<ParseResult> parseMultiple(List<String> messages) =>
      messages.map(parse).toList();

  /// Identify the [TransactionType] for [text], or null if unsupported.
  ///
  /// Checks patterns in priority order to avoid misclassification.
  /// More specific patterns (with multiple keywords) are checked first.
  static TransactionType? _detectType(String text) {
    final lower = text.toLowerCase();

    // ── Fuliza (check first - highest priority to avoid confusion with "from") ──
    if (lower.contains('fully pay your outstanding fuliza') ||
        lower.contains('from your m-pesa has been used to fully pay')) {
      return TransactionType.fulizaRepayment;
    }
    if (lower.contains('fuliza m-pesa amount is')) {
      return TransactionType.fulizaDraw;
    }

    // ── Airtime ──
    if ((lower.contains('bought') || lower.contains('you bought')) &&
        lower.contains('airtime')) {
      return TransactionType.airtimePurchase;
    }

    // ── Withdrawals (check before deposits to prioritize "withdraw" keyword) ──
    if (lower.contains('withdraw') && lower.contains('from')) {
      return TransactionType.agentWithdrawal;
    }

    // ── Deposits (multiple patterns) ──
    if (lower.contains('give ksh') && lower.contains('cash to')) {
      return TransactionType.agentDeposit;
    }

    // ── Buy Goods vs Agent Deposit (both use "paid to") ──
    if (lower.contains('paid to') && !lower.contains('sent to')) {
      // Buy Goods: "paid to MERCHANT NAME." (simple name, period)
      // Agent Deposit: "paid to AGENT, TILL via My OneApp" (has comma AND via My OneApp)
      // Check for comma within the counterparty clause (before " on" date marker)
      final paidToPos = lower.indexOf('paid to');
      final onDatePos = lower.indexOf(' on ', paidToPos);
      final endPos = onDatePos > 0 ? onDatePos : lower.length;
      final paidToClause = lower.substring(paidToPos, endPos);

      if (lower.contains('via my oneapp') && paidToClause.contains(',')) {
        return TransactionType.agentDeposit;
      }
      return TransactionType.buyGoods;
    }

    // ── PayBill (more specific than send money) ──
    if (lower.contains('sent to') && lower.contains('for account')) {
      return TransactionType.payBill;
    }

    // ── Send Money (generic send) ──
    if (lower.contains('sent to')) {
      return TransactionType.sendMoney;
    }

    // ── Receive Money (checked last - very generic keyword) ──
    if (lower.contains('you have received') ||
        (lower.contains('received') && lower.contains('ksh'))) {
      return TransactionType.receiveMoney;
    }

    return null;
  }

  static ParsedTransaction _build(String text, TransactionType type) {
    final amount = _firstAmount(text) ?? 0.0;
    final fee = _extractFee(text);
    final balance = _extractBalance(text);
    final confirmationCode = _extractConfirmation(text);
    final timestamp = _extractTimestamp(text);
    final fulizaAmount = _extractDouble(text, _fulizaAmountRe);
    final fulizaOutstanding = _extractDouble(text, _fulizaOutstandingRe);
    final fulizaLimit = _extractDouble(text, _fulizaLimitRe);
    final dailyLimitRemaining = _extractDouble(text, _dailyLimitRe);
    final phoneNumber = _phoneRe.firstMatch(text)?.group(0);

    String? counterparty;
    String? accountNumber;
    String? tillNumber;
    String? notes;

    switch (type) {
      case TransactionType.sendMoney:
        counterparty = _extractSentCounterparty(text);
      case TransactionType.payBill:
        counterparty = _extractBetween(text, 'sent to ', ' for account');
        accountNumber = _extractAccount(text);
      case TransactionType.buyGoods:
        // Buy Goods uses "paid to MERCHANT" pattern
        final r = _extractPaidTo(text);
        counterparty = r.name;
        tillNumber = r.till;
      case TransactionType.agentDeposit:
        if (text.toLowerCase().contains('paid to')) {
          final r = _extractPaidTo(text);
          counterparty = r.name;
          tillNumber = r.till;
        } else {
          counterparty = _extractBetweenRegex(
            text,
            'cash to ',
            RegExp(r'new m-?pesa|you can now', caseSensitive: false),
          );
        }
      case TransactionType.agentWithdrawal:
        final whole = _extractBetweenRegex(
          text,
          'from ',
          RegExp(r'new m-?pesa|get a lipa', caseSensitive: false),
        );
        counterparty = whole;
        tillNumber = RegExp(r'^\d+').firstMatch(whole ?? '')?.group(0);
      case TransactionType.fulizaDraw:
        final parts = <String>[];
        if (fulizaOutstanding != null) {
          parts.add(
            'Outstanding Fuliza: Ksh${fulizaOutstanding.toStringAsFixed(2)}',
          );
        }
        final due = _extractDueDate(text);
        if (due != null) parts.add('Due: $due');
        notes = parts.isEmpty ? null : parts.join('. ');
      case TransactionType.fulizaRepayment:
      case TransactionType.airtimePurchase:
        break;
      case TransactionType.receiveMoney:
        counterparty = _extractReceivedCounterparty(text);
      default:
        break;
    }

    return ParsedTransaction(
      type: type,
      amount: amount,
      fee: fee,
      balance: balance,
      counterparty: _clean(counterparty),
      phoneNumber: phoneNumber,
      confirmationCode: confirmationCode,
      timestamp: timestamp,
      accountNumber: accountNumber,
      tillNumber: tillNumber,
      fulizaAmount: fulizaAmount,
      fulizaOutstanding: fulizaOutstanding,
      fulizaLimit: fulizaLimit,
      dailyLimitRemaining: dailyLimitRemaining,
      rawMessage: text,
      notes: notes,
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Extraction helpers
  // ─────────────────────────────────────────────────────────────

  static double? _firstAmount(String text) {
    final m = _amountRe.firstMatch(text);
    return m == null ? null : _parseAmount(m.group(1)!);
  }

  static double? _extractDouble(String text, RegExp re) {
    final m = re.firstMatch(text);
    return m == null ? null : _parseAmount(m.group(1)!);
  }

  static double _parseAmount(String raw) =>
      double.tryParse(raw.replaceAll(',', '')) ?? 0.0;

  static double _extractFee(String text) {
    final t = _extractDouble(text, _feeRe);
    if (t != null) return t;
    final a = _extractDouble(text, _accessFeeRe);
    return a ?? 0.0;
  }

  static double? _extractBalance(String text) {
    final m = _balanceRe.firstMatch(text);
    return m == null ? null : _parseAmount(m.group(1)!);
  }

  static String? _extractConfirmation(String text) =>
      _confirmationRe.firstMatch(text)?.group(1);

  static String? _extractAccount(String text) =>
      RegExp(r'for account\s+(\S+?)(?=\s+on|$)', caseSensitive: false)
          .firstMatch(text)
          ?.group(1);

  static String? _extractDueDate(String text) =>
      RegExp(r'due on\s+(\d{1,2}/\d{1,2}/\d{2,4})', caseSensitive: false)
          .firstMatch(text)
          ?.group(1);

  static String? _extractSentCounterparty(String text) {
    const marker = 'sent to ';
    final start = text.toLowerCase().indexOf(marker) + marker.length;
    if (start < marker.length) return null;
    final rest = text.substring(start);
    // Stop at: phone number, comma followed by digit/space, " for account", " on " (date marker), " via "
    final endMatch = RegExp(
      r'(?:\s+0\d{2,3}[\d*]{3,}|,\s*[\d\s]| for account| on \d| via )',
      caseSensitive: false,
    ).firstMatch(rest);
    final end = endMatch?.start ?? rest.length;
    return rest.substring(0, end);
  }

  static String? _extractReceivedCounterparty(String text) {
    const marker = 'from ';
    final start = text.toLowerCase().indexOf(marker) + marker.length;
    if (start < marker.length) return null;
    final rest = text.substring(start);
    // Stop at the date marker (" on DD/MM/YY at HH:MM" or " on 1st Jan 2024").
    // For receive messages, phone numbers are typically part of the counterparty string
    final endMatch = RegExp(
      r'\s+on\s+\d',
      caseSensitive: false,
    ).firstMatch(rest);
    final end = endMatch?.start ?? rest.length;
    return _clean(rest.substring(0, end));
  }

  static String? _extractBetween(
    String text,
    String startMarker,
    String endMarker,
  ) {
    final start = text.toLowerCase().indexOf(startMarker.toLowerCase()) +
        startMarker.length;
    if (start < startMarker.length) return null;
    final rest = text.substring(start);
    final end = rest.toLowerCase().indexOf(endMarker.toLowerCase());
    return rest.substring(0, end < 0 ? rest.length : end);
  }

  static String? _extractBetweenRegex(
    String text,
    String startMarker,
    RegExp endRe,
  ) {
    final start = text.toLowerCase().indexOf(startMarker.toLowerCase()) +
        startMarker.length;
    if (start < startMarker.length) return null;
    final rest = text.substring(start);
    final endMatch = endRe.firstMatch(rest);
    final end = endMatch?.start ?? rest.length;
    return rest.substring(0, end);
  }

  static ({String? name, String? till}) _extractPaidTo(String text) {
    const marker = 'paid to ';
    final start = text.toLowerCase().indexOf(marker) + marker.length;
    final rest = text.substring(start);

    // Find boundaries: period or " on" date marker
    final periodPos = rest.indexOf('.');
    final onDatePos = rest.toLowerCase().indexOf(' on ');

    // Determine the end of the counterparty clause
    final clauseEnd = [periodPos, onDatePos]
        .where((p) => p > 0)
        .fold<int?>(null, (min, p) => min == null || p < min ? p : min) ?? rest.length;

    // Check for comma within the counterparty clause (agent deposit with till)
    final comma = rest.indexOf(',');
    if (comma > 0 && comma < clauseEnd) {
      final name = rest.substring(0, comma);
      final tillMatch =
          RegExp(r'(\d{4,8})').firstMatch(rest.substring(comma + 1));
      return (name: _clean(name), till: tillMatch?.group(1));
    }

    // No comma in clause - extract name up to period or date marker
    return (name: _clean(rest.substring(0, clauseEnd)), till: null);
  }

  static String? _clean(String? value) {
    if (value == null) return null;
    final cleaned = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static DateTime _extractTimestamp(String text) {
    final short = _dateShortRe.firstMatch(text);
    if (short != null) {
      return _buildDateTime(
        day: int.parse(short.group(1)!),
        month: int.parse(short.group(2)!),
        yearStr: short.group(3)!,
        hour: int.parse(short.group(4)!),
        minute: int.parse(short.group(5)!),
        period: short.group(6)?.toUpperCase(),
      );
    }

    final long = _dateLongRe.firstMatch(text);
    if (long != null) {
      final monthStr = long.group(2)!.toLowerCase();
      // Try to match first 3 chars for abbreviated months, or full name
      final monthNum = _months[monthStr.substring(0, 3.clamp(0, monthStr.length))];
      if (monthNum != null) {
        return _buildDateTime(
          day: int.parse(long.group(1)!),
          month: monthNum,
          yearStr: long.group(3)!,
          hour: int.parse(long.group(4)!),
          minute: int.parse(long.group(5)!),
          period: long.group(6)?.toUpperCase(),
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
    String? period,
  }) {
    var h = hour;
    final year = yearStr.length == 2
        ? 2000 + int.parse(yearStr)
        : int.parse(yearStr);

    // Handle AM/PM if present, otherwise assume 24-hour format
    if (period != null) {
      if (period == 'PM' && h != 12) h += 12;
      if (period == 'AM' && h == 12) h = 0;
    }

    if (day < 1 || day > 31 || month < 1 || month > 12 || h > 23 || minute > 59) {
      return DateTime.now();
    }

    return DateTime(year, month, day, h, minute);
  }
}
