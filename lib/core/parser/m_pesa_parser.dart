import 'package:smartpesa/data/models/parsed_transaction.dart';
import 'package:smartpesa/data/models/transaction_type.dart';

/// Result of parsing an M-Pesa SMS message.
class ParseResult {
  final bool success;
  final ParsedTransaction? transaction;
  final String? errorMessage;

  ParseResult.success(this.transaction) : success = true, errorMessage = null;

  ParseResult.failure(this.errorMessage) : success = false, transaction = null;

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
/// Tested against real M-Pesa message formats (2024-2026).
///
/// ```dart
/// final result = MPesaParser.parse(smsText);
/// if (result.success) {
///   print(result.transaction!.amount);
/// }
/// ```
class MPesaParser {
  MPesaParser._();

  // ─────────────────────────────────────────────────────────────
  // Core regex patterns
  // ─────────────────────────────────────────────────────────────

  /// Amount patterns covering all known M-Pesa formats:
  ///   • Ksh50.00        – standard long-form
  ///   • Ksh 50.00       – space after Ksh
  ///   • Ksh1,234.56     – thousands separator
  ///   • KSH.50          – short-form (My OneApp), e.g. "KSH.12000"
  ///   • Ksh.50          – mixed case short-form
  ///
  /// Group 1 is always the raw numeric string (may contain commas).
  static final _amountRe = RegExp(r'[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})');

  /// Confirmation/reference code.
  /// Handles both inline ("UG9QXAXODW Confirmed") and
  /// code on its own line followed by newline then "Confirmed".
  static final _refRe = RegExp(
    r'^([A-Z0-9]{8,12})\s*\n?\s*(?:Confirmed)',
    caseSensitive: true,
    multiLine: false,
  );

  /// New M-PESA balance (long-form): "New M-PESA balance is Ksh1,234.56"
  static final _newBalanceRe = RegExp(
    r'[Nn]ew\s+M-?PESA\s+balance\s+is\s+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Current M-PESA balance (Fuliza repayment & balance enquiry):
  /// "Your M-PESA balance is 1218.98"  ← note: no "Ksh" prefix sometimes!
  static final _currentBalanceRe = RegExp(
    r'[Yy]our\s+M-?PESA\s+balance\s+is\s+(?:[Kk][Ss][Hh]\.?\s*)?([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// General balance (tries new balance first, then current balance).
  static final _balanceRe = RegExp(
    r'(?:[Nn]ew|[Yy]our)\s+M-?PESA\s+balance\s+is\s+(?:[Kk][Ss][Hh]\.?\s*)?([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Transaction cost / fee:
  ///   "Transaction cost, Ksh10.00"
  ///   "Transaction cost Ksh0"
  ///   "Transaction fee Ksh10.00"
  static final _feeRe = RegExp(
    r'[Tt]ransaction\s+(?:cost|fee)[,\s]+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Fuliza access fee: "Access Fee charged Ksh 0.50"
  static final _accessFeeRe = RegExp(
    r'[Aa]ccess\s+[Ff]ee\s+charged\s+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Daily transaction limit remaining.
  /// Format: "Amount you can transact within the day is 499,950.00"
  /// Note: M-Pesa does NOT prefix this with "Ksh" in actual messages.
  static final _dailyLimitRe = RegExp(
    r'[Aa]mount\s+you\s+can\s+transact\s+within\s+the\s+day\s+is\s+([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Phone number patterns:
  ///   • 0758625343       – full local
  ///   • 0758***343       – masked local (My OneApp)
  ///   • +254758625343    – international
  ///   • +254758***343    – masked international
  static final _phoneRe = RegExp(r'(?:\+254|0)([17]\d{2}[\d*]{3}[\d*]{3,4})');

  /// Short date: "on 9/7/26 at 2:33 PM" or "on 30/06/2026 at 11:08 PM"
  static final _dateShortRe = RegExp(
    r'[Oo]n\s+(\d{1,2})/(\d{1,2})/(\d{2,4})\s+at\s+(\d{1,2}):(\d{2})\s*(AM|PM|am|pm)',
    caseSensitive: false,
  );

  /// Long date: "on 9th Jul 2026 at 2:33 pm"
  static final _dateLongRe = RegExp(
    r'[Oo]n\s+(\d{1,2})(?:st|nd|rd|th)\s+(\w{3})\s+(\d{4})\s+at\s+(\d{1,2}):(\d{2})\s*(am|pm|AM|PM)',
    caseSensitive: false,
  );

  /// Till number in Buy Goods messages.
  /// Handles: "till number 123456", "till 123456", "till #123456"
  static final _tillRe = RegExp(
    r'[Tt]ill\s*(?:[Nn]umber)?[:\s#]*(\d{4,8})',
    caseSensitive: false,
  );

  /// Paybill account number: "for account 254715485059"
  /// Account can contain alphanumeric + special chars: #_/-@.
  static final _accountRe = RegExp(
    r'for\s+account\s+([A-Za-z0-9\-/_#@.]+)',
    caseSensitive: false,
  );

  /// Total Fuliza outstanding balance:
  /// "Total Fuliza M-PESA outstanding amount is Ksh710.32"
  static final _fulizaOutstandingRe = RegExp(
    r'[Tt]otal\s+[Ff]uliza\s+M-?PESA\s+outstanding\s+amount\s+is\s+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Fuliza draw amount: "Fuliza M-PESA amount is Ksh 50.00"
  static final _fulizaAmountRe = RegExp(
    r'[Ff]uliza\s+M-?PESA\s+amount\s+is\s+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Fuliza available limit: "Available Fuliza M-PESA limit is Ksh 800.00"
  static final _fulizaLimitRe = RegExp(
    r'[Aa]vailable\s+[Ff]uliza\s+M-?PESA\s+limit\s+is\s+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
    caseSensitive: false,
  );

  /// Fuliza repayment amount:
  /// "Ksh 781.02 from your M-PESA has been used to fully pay"
  static final _fulizaRepaymentAmountRe = RegExp(
    r'[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})\s+from\s+your\s+M-?PESA\s+has\s+been\s+used',
    caseSensitive: false,
  );

  // ── Month name → number lookup ────────────────────────────────

  static const _months = {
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

  // ─────────────────────────────────────────────────────────────
  // Public API
  // ─────────────────────────────────────────────────────────────

  /// Parse a single M-Pesa SMS [messageText] into a [ParsedTransaction].
  ///
  /// Returns [ParseResult.success] with the transaction on success,
  /// or [ParseResult.failure] with a human-readable error on failure.
  static ParseResult parse(String messageText) {
    final text = messageText.trim();
    if (text.isEmpty) return ParseResult.failure('Empty message');

    if (!isMpesaMessage(text)) {
      return ParseResult.failure('Not a recognizable M-Pesa message');
    }

    // Normalise internal whitespace for easier matching while
    // preserving the original for rawMessage storage.
    final normalised = _normalise(text);
    final lower = normalised.toLowerCase();

    final type = _detectType(normalised, lower);
    if (type == null) {
      return ParseResult.failure('Could not determine transaction type');
    }

    if (type == TransactionType.balanceEnquiry) {
      return _parseBalanceEnquiry(normalised);
    }

    try {
      final amount = _extractAmount(normalised, lower, type);
      if (amount == null) {
        return ParseResult.failure('Could not extract transaction amount');
      }

      return ParseResult.success(
        ParsedTransaction(
          type: type,
          amount: amount,
          fee: _extractFee(normalised, lower),
          balance: _extractBalance(normalised),
          counterparty: _extractCounterparty(normalised, lower, type),
          phoneNumber: _extractPhone(normalised),
          confirmationCode: _extractRef(normalised),
          timestamp: _extractTimestamp(normalised),
          accountNumber: _extractString(normalised, _accountRe),
          tillNumber: _extractTillNumber(normalised, lower, type),
          fulizaAmount: _extractDouble(normalised, _fulizaAmountRe),
          fulizaOutstanding: _extractDouble(normalised, _fulizaOutstandingRe),
          fulizaLimit: _extractDouble(normalised, _fulizaLimitRe),
          dailyLimitRemaining: _extractDouble(normalised, _dailyLimitRe),
          mshwariBalance: null,
          kcbMpesaBalance: null,
          rawMessage: text,
          notes: _buildNotes(normalised, lower, type),
        ),
      );
    } catch (e, st) {
      return ParseResult.failure('Parse error: $e\n$st');
    }
  }

  /// Returns true if the message is likely from M-Pesa / Safaricom.
  static bool isMpesaMessage(String text) {
    final lower = text.toLowerCase();
    return lower.contains('m-pesa') ||
        lower.contains('mpesa') ||
        lower.contains('safaricom') ||
        lower.contains('m-shwari') ||
        lower.contains('fuliza') ||
        lower.contains('confirmed') ||
        // Handle "KSH." short-form prefix
        RegExp(r'ksh\.?\s*[\d,]', caseSensitive: false).hasMatch(lower);
  }

  /// Batch parse a list of SMS messages.
  static List<ParseResult> parseMultiple(List<String> messages) =>
      messages.map(parse).toList();

  // ─────────────────────────────────────────────────────────────
  // Normalisation
  // ─────────────────────────────────────────────────────────────

  /// Normalise the message text:
  ///   1. Collapse multiple whitespace (including newlines) to single space.
  ///   2. Preserve the "KSH." short-form prefix by NOT stripping it.
  ///
  /// This fixes messages where the confirmation code and "Confirmed" are
  /// on separate lines, e.g.:
  ///   "UGAQXB485T\n Confirmed. Ksh 781.02..."
  static String _normalise(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();

  // ─────────────────────────────────────────────────────────────
  // Type detection
  // ─────────────────────────────────────────────────────────────

  /// Detect the [TransactionType] from the normalised message.
  ///
  /// Priority order (most-specific first):
  ///   1. Balance enquiry
  ///   2. Reversal
  ///   3. Fuliza (draw / repayment)
  ///   4. M-Shwari
  ///   5. KCB M-Pesa
  ///   6. G.O.A.T
  ///   7. Merchant (Pochi, Lipa Na, Buy Goods, Paybill)
  ///   8. Airtime
  ///   9. ATM withdrawal
  ///  10. Bank transfer
  ///  11. Salary / Betting / Remittance
  ///  12. Request money
  ///  13. Core send / receive
  ///  14. Agent deposit / withdrawal
  ///  15. unknown (fallback)
  static TransactionType? _detectType(String text, String lower) {
    // ── 1. Balance enquiry ──────────────────────────────────────
    if (_hasAny(lower, [
          'balance enquiry',
          'your m-pesa balance is',
          // Short-form balance: "M-PESA Balance"
          'm-pesa balance',
        ]) &&
        !lower.contains('confirmed')) {
      return TransactionType.balanceEnquiry;
    }

    // ── 2. Reversal ─────────────────────────────────────────────
    if (_hasAny(lower, ['reversal', 'reversed', 'transaction reversal'])) {
      return TransactionType.reversal;
    }

    // ── 3. Fuliza ───────────────────────────────────────────────
    if (lower.contains('fuliza')) {
      // Fully paid outstanding → fulizaManualRepayment
      if (lower.contains('fully pay') || lower.contains('outstanding fuliza')) {
        return TransactionType.fulizaManualRepayment;
      }
      // Auto-repaid from M-Pesa balance
      if (lower.contains('repaid') ||
          (lower.contains('from your m-pesa') && lower.contains('been used'))) {
        return TransactionType.fulizaRepayment;
      }
      // Fuliza draw (amount is Ksh XX)
      if (lower.contains('fuliza m-pesa amount is')) {
        return TransactionType.fulizaDraw;
      }
      // Fallback Fuliza signal
      if (_hasAny(lower, ['outstanding amount is', 'access fee charged'])) {
        return TransactionType.fulizaDraw;
      }
    }

    // ── 4. M-Shwari ─────────────────────────────────────────────
    if (lower.contains('m-shwari') || lower.contains('mshwari')) {
      if (_hasAny(lower, ['lock savings', 'm-shwari lock'])) {
        return lower.contains('from m-pesa') || lower.contains('to lock')
            ? TransactionType.mshwariLockDeposit
            : TransactionType.mshwariLockWithdraw;
      }
      if (_hasAny(lower, ['repay', 'repayment'])) {
        return TransactionType.mshwariLoanRepayment;
      }
      if (lower.contains('loan')) return TransactionType.mshwariLoan;
      if (_hasAny(lower, ['from m-shwari', 'from mshwari'])) {
        return TransactionType.mshwariWithdraw;
      }
      return TransactionType.mshwariDeposit;
    }

    // ── 5. KCB M-Pesa ────────────────────────────────────────────
    if (_hasAny(lower, ['kcb m-pesa', 'kcb mpesa'])) {
      if (_hasAny(lower, ['repay', 'repayment'])) {
        return TransactionType.kcbMpesaLoanRepayment;
      }
      if (lower.contains('loan')) return TransactionType.kcbMpesaLoan;
      if (lower.contains('from kcb')) return TransactionType.kcbMpesaWithdraw;
      return TransactionType.kcbMpesaDeposit;
    }

    // ── 6. G.O.A.T ───────────────────────────────────────────────
    if (RegExp(
      r'g\.?o\.?a\.?t|m-pesa\s+goal',
      caseSensitive: false,
    ).hasMatch(text)) {
      return lower.contains('from m-pesa') || lower.contains('deposit')
          ? TransactionType.goatDeposit
          : TransactionType.goatWithdraw;
    }

    // ── 7. Merchant payments ─────────────────────────────────────

    // Pochi La Biashara
    if (lower.contains('pochi la biashara')) {
      return TransactionType.pochiLaBiashara;
    }

    // Lipa Na M-Pesa Online
    if (_hasAny(lower, [
      'lipa na m-pesa online',
      'm-pesa checkout',
      'online payment',
    ])) {
      return TransactionType.lipaNaMpesaOnline;
    }

    // Paybill — check BEFORE Buy Goods because short-form paybill
    // looks like "KSH.12000 paid to Unipros Pipeline, 3000431"
    // where the number after the comma is the paybill/till number,
    // NOT a phone number.
    //
    // Paybill signals: "for account", "pay bill", "paybill",
    // OR a numeric-only token after "NAME, NUMBER" that is 5-7 digits
    // (till/paybill numbers are typically 5-7 digits; phone numbers are 10).
    if (_hasAny(lower, ['for account', 'pay bill', 'paybill']) ||
        _isShortFormPaybill(text)) {
      return TransactionType.payBill;
    }

    // Buy Goods — explicit till keyword OR "paid to NAME" without account
    if ((_hasAny(lower, ['buy goods', 'till number', 'till ']) &&
            _hasAny(lower, ['paid', 'sent'])) ||
        (_matchesBuyGoodsPattern(text) && !lower.contains('for account'))) {
      return TransactionType.buyGoods;
    }

    // ── 8. Airtime ───────────────────────────────────────────────
    if (_hasAny(lower, ['airtime', 'airtime purchase'])) {
      return TransactionType.airtimePurchase;
    }

    // ── 9. ATM withdrawal ────────────────────────────────────────
    if (lower.contains('atm') && _hasAny(lower, ['withdraw', 'withdrawal'])) {
      return TransactionType.atmWithdrawal;
    }

    // ── 10. Bank transfer ─────────────────────────────────────────
    if (RegExp(
      r'transfer(?:red)?\s+(?:to|from)\s+'
      r'(?:kcb|equity|co-?op|absa|standard\s+chartered|dtb|i&m|ncba|stanbic|barclays|family\s+bank)',
      caseSensitive: false,
    ).hasMatch(text)) {
      return lower.contains('from') && lower.contains('bank')
          ? TransactionType.bankToMpesa
          : TransactionType.bankTransfer;
    }

    // ── 11. Salary / Betting / Remittance ────────────────────────
    if (_hasAny(lower, [
      'salary',
      'wage',
      'mshahara',
      'payment from employer',
    ])) {
      return TransactionType.salary;
    }
    if (_hasAny(lower, [
      'sportpesa',
      'betika',
      'odibets',
      'mozzart',
      '1xbet',
      'betway',
      'shabiki',
      'mcheza',
    ])) {
      return TransactionType.betting;
    }
    if (_hasAny(lower, [
      'remittance',
      'western union',
      'moneygram',
      'worldremit',
      'sendwave',
      'from abroad',
    ])) {
      return TransactionType.internationalRemittance;
    }

    // ── 12. Request money ─────────────────────────────────────────
    if (_hasAny(lower, ['request for money', 'money request'])) {
      return _hasAny(lower, ['sent', 'paid'])
          ? TransactionType.requestMoneyFulfillment
          : TransactionType.requestMoney;
    }

    // ── 13. Core send / receive ───────────────────────────────────
    //
    // Both long-form and short-form use "sent to" / "received from".
    // Short-form: "KSH.50 sent to TORY RUKWARO, 0758***343 via My OneApp"
    // Long-form:  "Ksh50.00 sent to TORY RUKWARO 0758625343 on 9/7/26"
    if (_hasAny(lower, ['sent to', 'you have sent', 'confirmed. ksh']) &&
        !_hasAny(lower, ['for account', 'pay bill', 'paybill', 'till'])) {
      // Could still be a paybill in short form — re-check
      if (!_isShortFormPaybill(text)) {
        return TransactionType.sendMoney;
      }
    }
    if (_hasAny(lower, ['received from', 'you have received'])) {
      return TransactionType.receiveMoney;
    }

    // ── 14. Agent transactions ────────────────────────────────────
    if (_hasAny(lower, [
      'withdrawn from',
      'withdraw from',
      'withdraw.*agent',
    ])) {
      return TransactionType.agentWithdrawal;
    }
    if (_hasAny(lower, [
      'you have deposited',
      'deposit.*agent',
      'give.*cash to',
      'deposited at agent',
    ])) {
      return TransactionType.agentDeposit;
    }

    // ── 15. Fallback ──────────────────────────────────────────────
    return isMpesaMessage(text) ? TransactionType.unknown : null;
  }

  // ─────────────────────────────────────────────────────────────
  // Short-form detection helpers
  // ─────────────────────────────────────────────────────────────

  /// Detect short-form Buy Goods pattern:
  /// "KSH.XXX paid to NAME" (without "for account")
  static bool _matchesBuyGoodsPattern(String text) => RegExp(
    r'[Kk][Ss][Hh]\.[\d,]+\s+(?:paid|sent)\s+to\s+',
    caseSensitive: false,
  ).hasMatch(text);

  /// Detect short-form Paybill:
  /// "KSH.12000 paid to Unipros Pipeline, 3000431 via My OneApp"
  ///
  /// The key signal is a 5-7 digit number (paybill/till) after "NAME, NUMBER".
  /// Phone numbers are always 10 digits (07XX or 01XX).
  static bool _isShortFormPaybill(String text) {
    // Pattern: "paid to NAME, DIGITS" where DIGITS is 4-8 digits (not a phone)
    final match = RegExp(
      r'(?:paid|sent)\s+to\s+[A-Za-z][A-Za-z0-9\s&\-]+,\s*(\d+)',
      caseSensitive: false,
    ).firstMatch(text);
    if (match == null) return false;
    final digits = match.group(1)!;
    // Paybill/till: 4–8 digits. Phone numbers: 10 digits.
    return digits.length >= 4 && digits.length <= 8;
  }

  // ─────────────────────────────────────────────────────────────
  // Amount extraction
  // ─────────────────────────────────────────────────────────────

  /// Extract the primary transaction amount for [type].
  static double? _extractAmount(
    String text,
    String lower,
    TransactionType type,
  ) {
    // ── Fuliza repayment ─────────────────────────────────────────
    if (type == TransactionType.fulizaRepayment ||
        type == TransactionType.fulizaManualRepayment) {
      final m = _fulizaRepaymentAmountRe.firstMatch(text);
      if (m != null) return _parseAmountStr(m.group(1));
    }

    // ── Fuliza draw ──────────────────────────────────────────────
    if (type == TransactionType.fulizaDraw) {
      final amount = _extractDouble(text, _fulizaAmountRe);
      if (amount != null) return amount;
    }

    // ── Reversal ─────────────────────────────────────────────────
    if (type == TransactionType.reversal) {
      final m = RegExp(
        r'(?:reversal\s+of|reversed)\s+[Kk][Ss][Hh]\.?\s*([\d,]+\.?\d{0,2})',
        caseSensitive: false,
      ).firstMatch(text);
      if (m != null) return _parseAmountStr(m.group(1));
    }

    // ── Action-verb proximity ────────────────────────────────────
    final actionAmount = _extractActionAmount(text, lower, type);
    if (actionAmount != null) return actionAmount;

    // ── Fallback: first Ksh amount before fee marker ─────────────
    final matches = _amountRe.allMatches(text).toList();
    if (matches.isEmpty) return null;

    // Find start of fee section to avoid picking up fee as amount
    final feeStart =
        _feeRe.firstMatch(text)?.start ??
        _accessFeeRe.firstMatch(text)?.start ??
        text.length;

    // Also exclude balance section
    final balStart = _balanceRe.firstMatch(text)?.start ?? text.length;
    final cutoff = feeStart < balStart ? feeStart : balStart;

    final beforeCutoff = matches.where((m) => m.start < cutoff).toList();
    final target = beforeCutoff.isNotEmpty ? beforeCutoff.first : matches.first;
    return _parseAmountStr(target.group(1));
  }

  /// Extract amount near the action verb for [type].
  static double? _extractActionAmount(
    String text,
    String lower,
    TransactionType type,
  ) {
    String verb;
    switch (type) {
      case TransactionType.sendMoney:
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
        verb = r'(?:repaid|repayment|paid|pay)';
        break;
      case TransactionType.bankTransfer:
      case TransactionType.bankToMpesa:
        verb = r'(?:transferred|transfer)';
        break;
      default:
        return null;
    }

    // "verb KshXXX" OR "KshXXX verb" (handles both long and short form)
    final pattern = RegExp(
      '${verb}s+[Kk][Ss][Hh]\\.?s*([\\d,]+\\.?\\d{0,2})|[Kk][Ss][Hh]\\.?s*([\\d,]+\\.?\\d{0,2})\\s+$verb',
      caseSensitive: false,
    );

    final m = pattern.firstMatch(text);
    if (m == null) return null;
    return _parseAmountStr(m.group(1) ?? m.group(2));
  }

  // ─────────────────────────────────────────────────────────────
  // Fee extraction
  // ─────────────────────────────────────────────────────────────

  /// Extract transaction fee.
  ///
  /// Priority:
  ///   1. "Transaction cost/fee KshXXX"  – long-form
  ///   2. "Access Fee charged KshXXX"    – Fuliza messages
  ///   3. 0.0 if not found
  static double _extractFee(String text, String lower) =>
      _extractDouble(text, _feeRe) ?? _extractDouble(text, _accessFeeRe) ?? 0.0;

  // ─────────────────────────────────────────────────────────────
  // Balance extraction
  // ─────────────────────────────────────────────────────────────

  /// Extract M-Pesa balance, checking both "New M-PESA balance is"
  /// and "Your M-PESA balance is" (used in Fuliza repayment messages).
  static double? _extractBalance(String text) =>
      _extractDouble(text, _newBalanceRe) ??
      _extractDouble(text, _currentBalanceRe);

  // ─────────────────────────────────────────────────────────────
  // Till number extraction
  // ─────────────────────────────────────────────────────────────

  /// Extract till number.
  ///
  /// For short-form paybill/Buy Goods ("paid to NAME, DIGITS"),
  /// the "DIGITS" token is the till/paybill number, not a phone.
  static String? _extractTillNumber(
    String text,
    String lower,
    TransactionType type,
  ) {
    // Explicit "till number XXXXXX" pattern
    final explicit = _extractString(text, _tillRe);
    if (explicit != null) return explicit;

    // Short-form: "paid to NAME, DIGITS via"
    if (type == TransactionType.buyGoods || type == TransactionType.payBill) {
      final m = RegExp(
        r'(?:paid|sent)\s+to\s+[A-Za-z][A-Za-z0-9\s&\-]+,\s*(\d{4,8})',
        caseSensitive: false,
      ).firstMatch(text);
      if (m != null) return m.group(1);
    }
    return null;
  }

  // ─────────────────────────────────────────────────────────────
  // Counterparty extraction
  // ─────────────────────────────────────────────────────────────

  static String? _extractCounterparty(
    String text,
    String lower,
    TransactionType type,
  ) {
    switch (type) {
      // ── Send / draw / request fulfillment ──────────────────────
      case TransactionType.sendMoney:
      case TransactionType.requestMoneyFulfillment:
        // Long-form: "sent Ksh50.00 to TORY RUKWARO 07586..."
        // Short-form: "KSH.50 sent to TORY RUKWARO, 0758***343"
        return _extractNameAfterSentTo(text);

      case TransactionType.fulizaDraw:
        return _extractNameAfterSentTo(text);

      // ── Receive ───────────────────────────────────────────────
      case TransactionType.receiveMoney:
      case TransactionType.internationalRemittance:
      case TransactionType.salary:
      case TransactionType.pochiLaBiashara:
        return _extractNameAfter(
          text,
          r'(?:received|receive[d]?)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+from\s+',
        );

      // ── Buy Goods ─────────────────────────────────────────────
      case TransactionType.buyGoods:
      case TransactionType.lipaNaMpesaOnline:
        // Long-form: "paid Ksh50.00 to MERCHANT TILL..."
        // Short-form: "KSH.12000 paid to Unipros Pipeline, 3000431"
        return _extractShortFormMerchant(text) ??
            _extractNameAfter(
              text,
              r'(?:paid|sent)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+(?:to|for)\s+',
            ) ??
            _extractNameAfter(
              text,
              r'[Kk][Ss][Hh]\.?\s*[\d,.]+\s+(?:paid|sent)\s+to\s+',
            );

      // ── Paybill ───────────────────────────────────────────────
      case TransactionType.payBill:
        // Short-form: "KSH.12000 paid to Unipros Pipeline, 3000431"
        return _extractShortFormMerchant(text) ??
            _extractNameAfter(
              text,
              r'(?:sent|paid)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+to\s+',
            );

      // ── Agent ─────────────────────────────────────────────────
      case TransactionType.agentWithdrawal:
        return _extractNameAfter(
          text,
          r'(?:withdrawn|withdraw)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+from\s+(?:agent\s+)?',
        );

      case TransactionType.agentDeposit:
        return _extractNameAfter(
          text,
          r'(?:deposited|deposit|give)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+(?:at|to|cash\s+to)\s+(?:agent\s+)?',
        );

      // ── ATM ───────────────────────────────────────────────────
      case TransactionType.atmWithdrawal:
        return _extractNameAfter(
          text,
          r'(?:withdrawn|withdraw)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+from\s+',
        );

      // ── Betting ───────────────────────────────────────────────
      case TransactionType.betting:
        return _extractNameAfter(text, r'(?:to|for)\s+');

      // ── Bank ──────────────────────────────────────────────────
      case TransactionType.bankTransfer:
      case TransactionType.bankToMpesa:
        return _extractNameAfter(text, r'(?:to|from)\s+');

      // ── Reversal ──────────────────────────────────────────────
      case TransactionType.reversal:
        final m = RegExp(
          r'(?:reversal\s+of|transaction)\s+([A-Z0-9]{7,12})',
          caseSensitive: false,
        ).firstMatch(text);
        return m?.group(1)?.trim();

      // ── Fixed counterparties ───────────────────────────────────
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

  /// Extract counterparty from "sent to NAME" patterns.
  ///
  /// Handles:
  ///   • Long-form:  "sent Ksh50.00 to TORY RUKWARO 0758625343"
  ///   • Short-form: "KSH.50 sent to TORY RUKWARO, 0758***343"
  static String? _extractNameAfterSentTo(String text) {
    // Long-form: verb + amount + to
    final longForm = _extractNameAfter(
      text,
      r'(?:sent|send)\s+[Kk][Ss][Hh]\.?\s*[\d,.]+\s+to\s+',
    );
    if (longForm != null) return longForm;

    // Short-form: amount + verb + to
    return _extractNameAfter(
      text,
      r'[Kk][Ss][Hh]\.?\s*[\d,.]+\s+(?:sent|send)\s+to\s+',
    );
  }

  /// Extract merchant name from short-form messages.
  ///
  /// Pattern: "paid to MERCHANT NAME, TILLNUMBER via"
  /// Returns the merchant name without the trailing number.
  static String? _extractShortFormMerchant(String text) {
    final m = RegExp(
      r"(?:paid|sent)\s+to\s+([A-Za-z][A-Za-z0-9\s&\-']+),\s*\d+",
      caseSensitive: false,
    ).firstMatch(text);
    return _cleanName(m?.group(1));
  }

  /// Extract a name/counterparty after [patternStr].
  ///
  /// Stops at known delimiters:
  ///   • 10-digit phone number
  ///   • Masked phone (07XX***XXX)
  ///   • International prefix +254
  ///   • Comma followed by digits (short-form till)
  ///   • "on DD/MM" or "on DDth"
  ///   • "via "
  ///   • "for account"
  ///   • ". New" / ". Transaction"
  ///   • End of string
  static String? _extractNameAfter(String text, String patternStr) {
    final pattern = RegExp(patternStr, caseSensitive: false);
    final match = pattern.firstMatch(text);
    if (match == null) return null;

    final rest = text.substring(match.end);

    // Stop at any of these delimiters
    final stopRe = RegExp(
      r'(?:'
      r'\s+(?:\+254|0[17]\d{2})' // phone start
      r'|,\s*\d{4,}' // comma + digits (till number)
      r'|\s+\d{10}' // full phone without prefix
      r'|\s+on\s+\d' // date "on 9/7"
      r'|\s+via\s' // "via My OneApp"
      r'|\s+for\s+account' // paybill account
      r'|\.\s*New' // ". New M-PESA balance"
      r'|\.\s*Transaction' // ". Transaction cost"
      r'|\.\s*Amount' // ". Amount you can"
      r'|\.\s*$' // end of sentence
      r'|$' // end of string
      r')',
      caseSensitive: false,
    );

    final stopMatch = stopRe.firstMatch(rest);
    if (stopMatch == null) {
      return _cleanName(rest.split(RegExp(r'\.\s')).first);
    }

    final name = rest.substring(0, stopMatch.start);
    return _cleanName(name);
  }

  /// Clean up an extracted counterparty name.
  static String? _cleanName(String? name) {
    if (name == null) return null;
    final cleaned = name
        .trim()
        .replaceAll(RegExp(r'\s+via\s+.*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*-\s*$'), '')
        .replaceAll(RegExp(r'[.,;:()\s]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  // ─────────────────────────────────────────────────────────────
  // Timestamp extraction
  // ─────────────────────────────────────────────────────────────

  /// Extract timestamp. Tries short format first, then long format.
  /// Falls back to [DateTime.now()] if neither matches.
  static DateTime _extractTimestamp(String text) {
    // Short format: "on 9/7/26 at 2:33 PM" or "on 30/06/2026 at 11:08 PM"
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

    // Long format: "on 9th Jul 2026 at 2:33 pm"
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
    var h = hour;
    final year = yearStr.length == 2
        ? 2000 + int.parse(yearStr)
        : int.parse(yearStr);

    if (period == 'PM' && h != 12) h += 12;
    if (period == 'AM' && h == 12) h = 0;

    // Sanity check
    if (day < 1 ||
        day > 31 ||
        month < 1 ||
        month > 12 ||
        h > 23 ||
        minute > 59) {
      return DateTime.now();
    }

    return DateTime(year, month, day, h, minute);
  }

  // ─────────────────────────────────────────────────────────────
  // Notes
  // ─────────────────────────────────────────────────────────────

  static String? _buildNotes(String text, String lower, TransactionType type) {
    final notes = <String>[];

    if (lower.contains('my oneapp') || lower.contains('via my oneapp')) {
      notes.add('Via My OneApp');
    }

    if (type == TransactionType.fulizaDraw) {
      final outstanding = _extractDouble(text, _fulizaOutstandingRe);
      if (outstanding != null && outstanding > 0) {
        notes.add('Outstanding Fuliza: Ksh${outstanding.toStringAsFixed(2)}');
      }
    }

    if (type == TransactionType.fulizaRepayment ||
        type == TransactionType.fulizaManualRepayment) {
      final limit = _extractDouble(text, _fulizaLimitRe);
      if (limit != null) {
        notes.add('Available Fuliza limit: Ksh${limit.toStringAsFixed(2)}');
      }
    }

    final limit = _extractDouble(text, _dailyLimitRe);
    if (limit != null) {
      notes.add('Daily limit remaining: Ksh${limit.toStringAsFixed(2)}');
    }

    return notes.isEmpty ? null : notes.join('. ');
  }

  // ─────────────────────────────────────────────────────────────
  // Balance enquiry
  // ─────────────────────────────────────────────────────────────

  static ParseResult _parseBalanceEnquiry(String text) {
    return ParseResult.success(
      ParsedTransaction(
        type: TransactionType.balanceEnquiry,
        amount: 0.0,
        fee: 0.0,
        balance: _extractBalance(text),
        confirmationCode: _extractRef(text),
        timestamp: _extractTimestamp(text),
        rawMessage: text,
        counterparty: 'Safaricom',
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Primitive helpers
  // ─────────────────────────────────────────────────────────────

  /// Extract the confirmation/reference code.
  ///
  /// Handles both:
  ///   • "UG9QXAXODW Confirmed"        (inline)
  ///   • "UGAQXB485T\n Confirmed"      (code on own line)
  static String? _extractRef(String text) => _refRe.firstMatch(text)?.group(1);

  /// Extract the M-Pesa phone number, preserving masked format.
  static String? _extractPhone(String text) {
    final m = _phoneRe.firstMatch(text);
    if (m == null) return null;
    return '0${m.group(1)}';
  }

  /// Extract a double from capture group 1 of [pattern].
  static double? _extractDouble(String text, RegExp pattern) {
    final m = pattern.firstMatch(text);
    if (m == null) return null;
    return _parseAmountStr(m.group(1));
  }

  /// Extract a string from capture group 1 of [pattern].
  static String? _extractString(String text, RegExp pattern) =>
      pattern.firstMatch(text)?.group(1)?.trim();

  /// Parse "1,234.56" → 1234.56.
  static double? _parseAmountStr(String? str) {
    if (str == null || str.isEmpty) return null;
    return double.tryParse(str.replaceAll(',', ''));
  }

  /// Returns true if [text] contains any of [keywords].
  /// Keywords with '.*' are treated as regex patterns.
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
