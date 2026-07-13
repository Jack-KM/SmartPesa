import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/core/parser/m_pesa_parser.dart';
import 'package:smartpesa/data/models/parsed_transaction.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/data/models/transaction_type.dart';
import 'package:smartpesa/features/loans/providers/loans_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final Transaction? transaction;
  final bool autoPaste;

  const AddTransactionScreen({
    super.key,
    this.transaction,
    this.autoPaste = false,
  });

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _feeController = TextEditingController(text: '0.00');
  final _noteController = TextEditingController();
  final _balanceController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _transactionType = 'expense';

  final _selectedCategoryIdNotifier = ValueNotifier<int?>(null);
  int? get _selectedCategoryId => _selectedCategoryIdNotifier.value;
  set _selectedCategoryId(int? val) => _selectedCategoryIdNotifier.value = val;

  final _selectedAccountIdNotifier = ValueNotifier<int?>(null);
  int? get _selectedAccountId => _selectedAccountIdNotifier.value;
  set _selectedAccountId(int? val) => _selectedAccountIdNotifier.value = val;

  final _selectedLoanIdNotifier = ValueNotifier<int?>(null);
  int? get _selectedLoanId => _selectedLoanIdNotifier.value;
  set _selectedLoanId(int? val) => _selectedLoanIdNotifier.value = val;

  // M-Pesa confirmation code for duplicate detection
  String? _parsedRef;
  bool _isFuliza = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.transaction;
    if (tx != null) {
      _amountController.text = tx.amount.toStringAsFixed(2);
      _feeController.text = tx.fee.toStringAsFixed(2);
      _noteController.text = tx.note ?? '';
      if (tx.balance != null) {
        _balanceController.text = tx.balance!.toStringAsFixed(2);
      }
      _transactionType = tx.type;
      _selectedDate = tx.timestamp;
      _selectedTime = TimeOfDay.fromDateTime(tx.timestamp);
      _selectedAccountId = tx.accountId;
      _selectedLoanId = tx.loanId;

      // Extract ref from existing note if present
      final note = tx.note ?? '';
      final refMatch = RegExp(r'\[Ref:([A-Z0-9]{8,12})\]').firstMatch(note);
      if (refMatch != null) _parsedRef = refMatch.group(1);
    }

    if (widget.autoPaste && tx == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _pasteFromClipboard(),
      );
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _feeController.dispose();
    _noteController.dispose();
    _balanceController.dispose();
    _selectedCategoryIdNotifier.dispose();
    _selectedAccountIdNotifier.dispose();
    _selectedLoanIdNotifier.dispose();
    super.dispose();
  }

  // ──────────────────────────────────────────────────
  // CLIPBOARD PASTE WITH DUPLICATE DETECTION
  // ──────────────────────────────────────────────────

  Future<void> _pasteFromClipboard() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;

      if (text == null || text.isEmpty) {
        _showSnackBar('Clipboard is empty');
        return;
      }

      final parseResult = MPesaParser.parse(text);

      if (!parseResult.success) {
        _showSnackBar(
          parseResult.errorMessage ?? 'Could not parse M-Pesa message',
          color: AppColors.warning,
        );
        return;
      }

      final parsed = parseResult.transaction!;

      // ── Detect Fuliza ──
      final isFuliza =
          parsed.type == TransactionType.fulizaDraw ||
          parsed.type == TransactionType.fulizaRepayment ||
          parsed.type == TransactionType.fulizaManualRepayment;

      // ── Smart Fuliza handling ──
      // If this is a Fuliza message and a transaction with the same ref
      // already exists, update it with Fuliza info instead of creating
      // a duplicate.
      if (isFuliza && parsed.confirmationCode != null) {
        if (parsed.type == TransactionType.fulizaRepayment ||
            parsed.type == TransactionType.fulizaManualRepayment) {
          // Repayments are recorded in the dedicated FulizaRepayments table
          // (not as transactions) to avoid double-entry.
          final handled = await _handleFulizaRepayment(parsed);
          if (handled) return;
        } else {
          final handled = await _handleFulizaUpdate(parsed);
          if (handled) return; // Fuliza was applied to existing transaction
        }
      }

      // ── Duplicate detection for non-Fuliza messages ──
      if (!isFuliza && parsed.confirmationCode != null) {
        final isDuplicate = await _checkDuplicate(parsed.confirmationCode!);
        if (isDuplicate && mounted) {
          final shouldContinue = await _showDuplicateDialog(
            parsed.confirmationCode!,
          );
          if (shouldContinue != true) return;
        }
      }

      // ── Fill the form ──
      setState(() {
        _amountController.text = parsed.amount.toStringAsFixed(2);
        _feeController.text = parsed.fee.toStringAsFixed(2);
        _parsedRef = parsed.confirmationCode;
        _isFuliza = isFuliza;

        // Build note from counterparty + ref + Fuliza tags
        final noteParts = <String>[];
        if (parsed.counterparty != null && parsed.counterparty!.isNotEmpty) {
          noteParts.add(parsed.counterparty!);
        }
        if (parsed.confirmationCode != null) {
          noteParts.add('[Ref:${parsed.confirmationCode}]');
        }
        if (isFuliza) {
          // Store Fuliza access fee and amount as tags for the Fuliza screen
          noteParts.add('[FulizaFee:${parsed.fee.toStringAsFixed(2)}]');
          noteParts.add('[FulizaAmount:${parsed.amount.toStringAsFixed(2)}]');
          if (parsed.fulizaOutstanding != null) {
            noteParts.add(
              '[FulizaOutstanding:${parsed.fulizaOutstanding!.toStringAsFixed(2)}]',
            );
          }
          // Mark as repayment if it's a repayment type
          if (parsed.type == TransactionType.fulizaRepayment ||
              parsed.type == TransactionType.fulizaManualRepayment) {
            noteParts.add('[FulizaRepayment:true]');
          }
        }
        _noteController.text = noteParts.join(' • ');

        if (parsed.balance != null) {
          _balanceController.text = parsed.balance!.toStringAsFixed(2);
        }

        _transactionType = parsed.type.budgetCategory == 'Income'
            ? 'income'
            : 'expense';
        _selectedCategoryId = null;
        _selectedDate = parsed.timestamp;
        _selectedTime = TimeOfDay.fromDateTime(parsed.timestamp);
      });

      // ── Auto-select Fuliza category for repayments ──
      if (isFuliza &&
          (parsed.type == TransactionType.fulizaRepayment ||
              parsed.type == TransactionType.fulizaManualRepayment)) {
        final allCategories = await ref.read(categoriesProvider.future);
        Category? fulizaCategory;
        for (final c in allCategories) {
          if (c.name == 'Fuliza Repayment') {
            fulizaCategory = c;
            break;
          }
        }
        if (fulizaCategory != null && mounted) {
          setState(() {
            _selectedCategoryId = fulizaCategory!.id;
          });
        }
      }

      if (mounted) {
        _showSnackBar(
          isFuliza
              ? 'Fuliza transaction parsed — fill in category and save'
              : 'M-Pesa transaction parsed successfully',
          color: AppColors.success,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Error: $e', color: AppColors.error);
      }
    }
  }

  /// Handle Fuliza message when a transaction with the same ref already exists.
  ///
  /// Returns `true` if the Fuliza info was applied to an existing transaction
  /// (caller should NOT open the add transaction form).
  /// Returns `false` if no existing transaction was found (caller should
  /// proceed with normal form filling).
  Future<bool> _handleFulizaUpdate(ParsedTransaction parsed) async {
    final refCode = parsed.confirmationCode!;

    try {
      final database = ref.read(databaseProvider);
      final allTransactions = await database.getAllTransactions();

      // Find existing transaction with the same ref
      final existingIndex = allTransactions.indexWhere((tx) {
        final note = tx.note ?? '';
        return note.contains('[Ref:$refCode]');
      });

      if (existingIndex == -1) return false; // No existing transaction

      final existing = allTransactions[existingIndex];
      final existingNote = existing.note ?? '';

      // Check if Fuliza is already recorded
      if (existingNote.contains('[FulizaFee:')) {
        if (mounted) {
          _showSnackBar(
            'Fuliza info already recorded for ref $refCode',
            color: AppColors.warning,
          );
          Navigator.of(context).pop();
        }
        return true;
      }

      // Update the existing transaction's note with Fuliza info
      final fulizaTags = <String>[
        '[FulizaFee:${parsed.fee.toStringAsFixed(2)}]',
        '[FulizaAmount:${parsed.amount.toStringAsFixed(2)}]',
      ];
      if (parsed.fulizaOutstanding != null) {
        fulizaTags.add(
          '[FulizaOutstanding:${parsed.fulizaOutstanding!.toStringAsFixed(2)}]',
        );
      }

      final updatedNote = existingNote.isEmpty
          ? fulizaTags.join(' • ')
          : '$existingNote • ${fulizaTags.join(' • ')}';

      await database.updateTransaction(
        existing.copyWith(note: drift.Value(updatedNote)),
      );

      // Create a separate transaction for the Fuliza access fee so it is
      // tracked as a real expense (it is no longer just a note tag).
      if (parsed.fee > 0) {
        final categories = await database.getAllCategories();
        final accessFeeCategory = _findCategoryByName(categories, 'Fuliza Access Fee');
        final accounts = await database.getAllAccounts();
        final mpesaAccount = accounts.firstWhere(
          (a) => a.type == 'mpesa',
          orElse: () => accounts.first,
        );
        if (accessFeeCategory != null) {
          await database.insertTransaction(
            TransactionsCompanion.insert(
              amount: parsed.fee,
              fee: 0.0,
              category: accessFeeCategory.name,
              type: 'expense',
              timestamp: parsed.timestamp,
              accountId: mpesaAccount.id,
              note: drift.Value('Fuliza access fee for $refCode'),
            ),
          );
        }
      }

      if (mounted) {
        _showSnackBar(
          'Fuliza info added + access fee recorded (Ksh ${parsed.fee.toStringAsFixed(2)})',
          color: AppColors.success,
        );
        Navigator.of(context).pop();
      }
      return true;
    } catch (e) {
      return false; // Fall through to normal form filling
    }
  }

  /// Handle a Fuliza repayment message by storing it in the dedicated
  /// [FulizaRepayments] table. It is a loan repayment, not a normal
  /// transaction/expense, so it must not be recorded as a transaction.
  ///
  /// Returns `true` if the repayment was recorded (or already exists) so the
  /// caller does not open the add-transaction form.
  Future<bool> _handleFulizaRepayment(ParsedTransaction parsed) async {
    final refCode = parsed.confirmationCode!;

    try {
      final database = ref.read(databaseProvider);

      // Avoid double-recording the same confirmation code.
      final existingRepayments = await database.getAllFulizaRepayments();
      if (existingRepayments.any((r) => r.confirmationCode == refCode)) {
        if (mounted) {
          _showSnackBar(
            'Fuliza repayment already recorded',
            color: AppColors.warning,
          );
          Navigator.of(context).pop();
        }
        return true;
      }

      await database.insertFulizaRepayment(
        FulizaRepaymentsCompanion.insert(
          confirmationCode: refCode,
          amount: parsed.amount,
          outstandingAfter: parsed.fulizaOutstanding ?? 0.0,
          availableLimit: drift.Value(parsed.fulizaLimit),
          timestamp: parsed.timestamp,
          rawMessage: parsed.rawMessage,
        ),
      );

      if (mounted) {
        _showSnackBar(
          'Fuliza repayment recorded (Ksh ${parsed.amount.toStringAsFixed(2)})',
          color: AppColors.success,
        );
        Navigator.of(context).pop();
      }
      return true;
    } catch (e) {
      return false; // Fall through to normal form filling
    }
  }

  /// Find a category by its exact name, or null if not present.
  Category? _findCategoryByName(List<Category> categories, String name) {
    for (final c in categories) {
      if (c.name == name) return c;
    }
    return null;
  }

  /// Check if a transaction with this confirmation code already exists.
  Future<bool> _checkDuplicate(String refCode) async {
    try {
      final database = ref.read(databaseProvider);
      final allTransactions = await database.getAllTransactions();
      return allTransactions.any((tx) {
        final note = tx.note ?? '';
        return note.contains('[Ref:$refCode]');
      });
    } catch (_) {
      return false;
    }
  }

  /// Show a dialog warning about a duplicate transaction.
  Future<bool?> _showDuplicateDialog(String refCode) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppColors.warning,
              size: 24,
            ),
            const SizedBox(width: 8),
            const Expanded(child: Text('Duplicate Detected')),
          ],
        ),
        content: Text(
          'A transaction with reference code $refCode already exists. '
          'Do you want to add it anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Skip'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Add Anyway'),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // DATE / TIME PICKERS
  // ──────────────────────────────────────────────────

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  // ──────────────────────────────────────────────────
  // SAVE
  // ──────────────────────────────────────────────────

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null) {
      _showSnackBar('Please select a category');
      return;
    }

    if (_selectedAccountId == null) {
      _showSnackBar('Please select an account');
      return;
    }

    // ── Final duplicate check before saving ──
    if (_parsedRef != null && widget.transaction == null) {
      final isDuplicate = await _checkDuplicate(_parsedRef!);
      if (isDuplicate && mounted) {
        final shouldContinue = await _showDuplicateDialog(_parsedRef!);
        if (shouldContinue != true) return;
      }
    }

    final database = ref.read(databaseProvider);
    final categories = await database.getCategoriesByType(_transactionType);
    final category = _categoryById(categories, _selectedCategoryId!);
    if (category == null) {
      _showSnackBar('Selected category was not found');
      return;
    }

    final amount = double.parse(_amountController.text);
    final fee = double.parse(_feeController.text);
    final note = _noteController.text.trim().isEmpty
        ? null
        : _noteController.text.trim();
    final balance = _balanceController.text.isEmpty
        ? null
        : double.parse(_balanceController.text);
    final timestamp = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    try {
      if (isLoanCategory(category.name)) {
        await _saveLoanTransaction(
          database: database,
          amount: amount,
          fee: fee,
          category: category.name,
          timestamp: timestamp,
          accountId: _selectedAccountId!,
          note: note,
          balance: balance,
        );
      } else {
        await _saveNormalTransaction(
          database: database,
          amount: amount,
          fee: fee,
          category: category.name,
          timestamp: timestamp,
          accountId: _selectedAccountId!,
          note: note,
          balance: balance,
        );
      }

      if (mounted) {
        _showSnackBar(
          'Transaction saved successfully',
          color: AppColors.success,
          atTop: true,
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar('Error saving transaction: $e', color: AppColors.error);
      }
    }
  }

  // ──────────────────────────────────────────────────
  // SAVE HELPERS
  // ──────────────────────────────────────────────────

  Future<void> _saveNormalTransaction({
    required AppDatabase database,
    required double amount,
    required double fee,
    required String category,
    required DateTime timestamp,
    required int accountId,
    required String? note,
    required double? balance,
  }) async {
    final oldLoanId = widget.transaction?.loanId;
    final existing = widget.transaction;
    if (existing == null) {
      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: amount,
          fee: fee,
          category: category,
          type: _transactionType,
          timestamp: timestamp,
          accountId: accountId,
          note: drift.Value(note),
          balance: drift.Value(balance),
          isLoanRelated: const drift.Value(false),
        ),
      );
    } else {
      await database.updateTransaction(
        existing.copyWith(
          amount: amount,
          fee: fee,
          category: category,
          type: _transactionType,
          timestamp: timestamp,
          accountId: accountId,
          note: drift.Value(note),
          balance: drift.Value(balance),
          isLoanRelated: false,
          loanId: const drift.Value(null),
        ),
      );
    }

    if (oldLoanId != null) await _refreshLoanStatus(database, oldLoanId);
    await ref.read(loansProvider.notifier).refresh();
  }

  Future<void> _saveLoanTransaction({
    required AppDatabase database,
    required double amount,
    required double fee,
    required String category,
    required DateTime timestamp,
    required int accountId,
    required String? note,
    required double? balance,
  }) async {
    final direction = loanDirectionForCategory(category);
    final oldLoanId = widget.transaction?.loanId;
    var loanId = _selectedLoanId;

    if (_isInitialLoanCategory(category)) {
      final counterparty = note?.isNotEmpty == true
          ? note!
          : direction == 'lent'
          ? 'Loan recipient'
          : 'Loan lender';
      if (loanId == null) {
        final existingLoan = await database
            .findActiveLoanByCounterpartyAndDirection(counterparty, direction);
        loanId =
            existingLoan?.id ??
            await database.insertLoan(
              LoansCompanion.insert(
                counterpartyName: counterparty,
                principalAmount: amount,
                direction: direction,
                interestAmount: const drift.Value(0.0),
                startDate: timestamp,
                status: 'active',
              ),
            );
      } else {
        final loan = await database.getLoanById(loanId);
        await database.updateLoan(
          loan.copyWith(
            counterpartyName: counterparty,
            principalAmount: amount,
            direction: direction,
            startDate: timestamp,
          ),
        );
      }

      await _upsertTransaction(
        database,
        amount,
        fee,
        category,
        timestamp,
        accountId,
        note,
        balance,
        loanId,
      );
      await _refreshLoanStatus(database, loanId);
      if (oldLoanId != null && oldLoanId != loanId) {
        await _refreshLoanStatus(database, oldLoanId);
      }
      await ref.read(loansProvider.notifier).refresh();
      return;
    }

    if (loanId == null) {
      throw Exception('Please select an active loan for this transaction');
    }

    if (_isRepaymentCategory(category)) {
      await _upsertRepaymentWithInterestSplit(
        database,
        loanId,
        amount,
        fee,
        category,
        timestamp,
        accountId,
        note,
        balance,
      );
    } else {
      await _upsertTransaction(
        database,
        amount,
        fee,
        category,
        timestamp,
        accountId,
        note,
        balance,
        loanId,
      );
    }

    await _refreshLoanStatus(database, loanId);
    if (oldLoanId != null && oldLoanId != loanId) {
      await _refreshLoanStatus(database, oldLoanId);
    }
    await ref.read(loansProvider.notifier).refresh();
  }

  Future<void> _upsertRepaymentWithInterestSplit(
    AppDatabase database,
    int loanId,
    double amount,
    double fee,
    String category,
    DateTime timestamp,
    int accountId,
    String? note,
    double? balance,
  ) async {
    final loan = await database.getLoanById(loanId);
    var repaid = await database.getTotalPrincipalRepaidForLoan(loanId);
    final existing = widget.transaction;
    if (existing != null &&
        existing.loanId == loanId &&
        _isRepaymentCategory(existing.category)) {
      repaid -= existing.amount;
    }
    final remainingPrincipal = loan.principalAmount - repaid;

    if (amount > remainingPrincipal && remainingPrincipal > 0) {
      final interestCategory = loan.direction == 'lent'
          ? interestReceivedCategory
          : interestPaidCategory;
      await _upsertTransaction(
        database,
        remainingPrincipal,
        fee,
        category,
        timestamp,
        accountId,
        note,
        balance,
        loanId,
      );
      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: amount - remainingPrincipal,
          fee: 0.0,
          category: interestCategory,
          type: loan.direction == 'lent' ? 'income' : 'expense',
          timestamp: timestamp,
          accountId: accountId,
          note: drift.Value(note ?? 'Interest for ${loan.counterpartyName}'),
          isLoanRelated: const drift.Value(true),
          loanId: drift.Value(loanId),
        ),
      );
    } else {
      await _upsertTransaction(
        database,
        amount,
        fee,
        category,
        timestamp,
        accountId,
        note,
        balance,
        loanId,
      );
    }
  }

  Future<void> _upsertTransaction(
    AppDatabase database,
    double amount,
    double fee,
    String category,
    DateTime timestamp,
    int accountId,
    String? note,
    double? balance,
    int loanId,
  ) async {
    final existing = widget.transaction;
    if (existing == null) {
      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: amount,
          fee: fee,
          category: category,
          type: _transactionType,
          timestamp: timestamp,
          accountId: accountId,
          note: drift.Value(note),
          balance: drift.Value(balance),
          isLoanRelated: const drift.Value(true),
          loanId: drift.Value(loanId),
        ),
      );
    } else {
      await database.updateTransaction(
        existing.copyWith(
          amount: amount,
          fee: fee,
          category: category,
          type: _transactionType,
          timestamp: timestamp,
          accountId: accountId,
          note: drift.Value(note),
          balance: drift.Value(balance),
          isLoanRelated: true,
          loanId: drift.Value(loanId),
        ),
      );
    }
  }

  Future<void> _refreshLoanStatus(AppDatabase database, int loanId) async {
    final loan = await database.getLoanById(loanId);
    final totalRepaid = await database.getTotalRepaidForLoan(loanId);
    final totalOwed = loan.principalAmount + loan.interestAmount;
    final status = totalRepaid >= totalOwed ? 'settled' : 'active';
    if (loan.status != status) {
      await database.updateLoan(loan.copyWith(status: status));
    }
  }

  // ──────────────────────────────────────────────────
  // HELPERS
  // ──────────────────────────────────────────────────

  Category? _categoryById(List<Category> categories, int id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  String? _selectedCategoryName(List<Category> categories) {
    final id = _selectedCategoryId;
    if (id == null) return null;
    return _categoryById(categories, id)?.name;
  }

  bool _isInitialLoanCategory(String category) =>
      category == loanGivenCategory || category == loanReceivedCategory;

  bool _isRepaymentCategory(String category) =>
      category == loanRepaymentReceivedCategory ||
      category == loanRepaymentMadeCategory;

  void _showSnackBar(String message, {Color? color, bool atTop = false}) {
    if (!mounted) return;

    if (!atTop) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
      return;
    }

    // Show at the top using the root overlay so it stays visible even after
    // this screen is popped (e.g. right after a successful save).
    final overlay = Overlay.of(context, rootOverlay: true);
    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 16,
        left: 16,
        right: 16,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(10),
          color: color ?? Colors.grey[800],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Text(
              message,
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );

    overlay.insert(entry);
    Future.delayed(const Duration(seconds: 3), () {
      if (entry.mounted) entry.remove();
    });
  }

  // ──────────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(
      categoriesByTypeProvider(_transactionType),
    );
    final accountsAsync = ref.watch(accountsProvider);
    final isEditing = widget.transaction != null;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Transaction' : 'Add Transaction'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ── Paste M-Pesa SMS button ──
            if (!isEditing) ...[
              _buildPasteButton(theme),
              const SizedBox(height: 16),
            ],

            // ── Fuliza indicator ──
            if (_isFuliza) ...[
              _buildFulizaBadge(theme),
              const SizedBox(height: 12),
            ],

            // ── Type selector ──
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'expense',
                  label: Text('Expense'),
                  icon: Icon(Icons.remove_circle_outline),
                ),
                ButtonSegment(
                  value: 'income',
                  label: Text('Income'),
                  icon: Icon(Icons.add_circle_outline),
                ),
              ],
              selected: {_transactionType},
              onSelectionChanged: (Set<String> newSelection) {
                setState(() {
                  _transactionType = newSelection.first;
                  _selectedCategoryId = null;
                  _selectedLoanId = null;
                });
              },
            ),
            const SizedBox(height: 16),

            // ── Amount ──
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter an amount';
                }
                if (double.tryParse(value) == null) {
                  return 'Please enter a valid number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ── Fee ──
            TextFormField(
              controller: _feeController,
              decoration: const InputDecoration(
                labelText: 'Transaction Fee',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
                helperText: 'Enter 0 if no fee',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter transaction fee (0 if none)';
                }
                if (double.tryParse(value) == null) {
                  return 'Please enter a valid number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // ── Category dropdown ──
            categoriesAsync.when(
              data: (categories) {
                final tx = widget.transaction;
                if (tx != null && _selectedCategoryId == null) {
                  final match = categories.where((c) => c.name == tx.category);
                  if (match.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() => _selectedCategoryId = match.first.id);
                      }
                    });
                  }
                }

                final selectedCategory = _selectedCategoryName(categories);
                return Column(
                  children: [
                    _buildCategoryDropdown(categories, theme),
                    if (selectedCategory != null &&
                        isLoanCategory(selectedCategory)) ...[
                      const SizedBox(height: 16),
                      _buildLoanDropdown(selectedCategory),
                    ],
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, s) => Text('Error loading categories: $e'),
            ),
            const SizedBox(height: 16),

            // ── Account dropdown ──
            accountsAsync.when(
              data: (accounts) {
                if (_selectedAccountId == null && accounts.isNotEmpty) {
                  final mpesa = accounts.firstWhere(
                    (a) => a.type == 'mpesa',
                    orElse: () => accounts.first,
                  );
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() => _selectedAccountId = mpesa.id);
                    }
                  });
                }
                return _buildAccountDropdown(accounts, theme);
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, s) => Text('Error loading accounts: $e'),
            ),
            const SizedBox(height: 16),

            // ── Date / Time ──
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectDate,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      DateFormat('MMM dd, yyyy').format(_selectedDate),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectTime,
                    icon: const Icon(Icons.access_time),
                    label: Text(_selectedTime.format(context)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Note ──
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // ── Balance ──
            TextFormField(
              controller: _balanceController,
              decoration: const InputDecoration(
                labelText: 'M-Pesa Balance (optional)',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
                helperText: 'Your balance after this transaction',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              enabled: false,
            ),
            const SizedBox(height: 24),

            // ── Save button ──
            FilledButton.icon(
              onPressed: _saveTransaction,
              icon: const Icon(Icons.save),
              label: Text(isEditing ? 'Save Changes' : 'Save Transaction'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // PASTE BUTTON (uses accent color)
  // ──────────────────────────────────────────────────

  Widget _buildPasteButton(ThemeData theme) {
    return FilledButton.icon(
      onPressed: _pasteFromClipboard,
      icon: const Icon(Icons.content_paste_rounded),
      label: const Text('Paste M-Pesa SMS'),
      style: FilledButton.styleFrom(
        backgroundColor: theme.colorScheme.secondary,
        foregroundColor: theme.colorScheme.onSecondary,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // FULIZA BADGE
  // ──────────────────────────────────────────────────

  Widget _buildFulizaBadge(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Fuliza transaction — amount covered by M-Pesa overdraft',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // CATEGORY DROPDOWN
  // ──────────────────────────────────────────────────

  Widget _buildCategoryDropdown(List<Category> categories, ThemeData theme) {
    return DropdownButtonFormField2<int>(
      isExpanded: true,
      decoration: _dropdownDecoration('Category', theme),
      valueListenable: _selectedCategoryIdNotifier,
      items: categories.map((category) {
        final isLast = category.id == categories.last.id;
        return DropdownItem(
          value: category.id,
          height: 56,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondary.withValues(
                          alpha: 0.15,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        getCategoryIcon(category.icon),
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        category.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Divider(
                    height: 1,
                    thickness: 0.8,
                    color: theme.dividerColor,
                  ),
                ),
            ],
          ),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedCategoryId = value;
          _selectedLoanId = null;
        });
      },
      validator: (value) => value == null ? 'Please select a category' : null,
      buttonStyleData: const FormFieldButtonStyleData(
        padding: EdgeInsets.only(right: 8),
      ),
      iconStyleData: IconStyleData(
        icon: Icon(
          Icons.keyboard_arrow_down_rounded,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        iconSize: 26,
      ),
      dropdownStyleData: _dropdownStyle(theme),
      menuItemStyleData: const MenuItemStyleData(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // ACCOUNT DROPDOWN
  // ──────────────────────────────────────────────────

  Widget _buildAccountDropdown(List<Account> accounts, ThemeData theme) {
    return DropdownButtonFormField2<int>(
      isExpanded: true,
      decoration: _dropdownDecoration('Account', theme),
      valueListenable: _selectedAccountIdNotifier,
      items: accounts.map((account) {
        final isLast = account.id == accounts.last.id;
        return DropdownItem(
          value: account.id,
          height: 56,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondary.withValues(
                          alpha: 0.15,
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 18,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        account.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Divider(
                    height: 1,
                    thickness: 0.8,
                    color: theme.dividerColor,
                  ),
                ),
            ],
          ),
        );
      }).toList(),
      onChanged: (value) => setState(() => _selectedAccountId = value),
      buttonStyleData: const FormFieldButtonStyleData(
        padding: EdgeInsets.only(right: 8),
      ),
      iconStyleData: IconStyleData(
        icon: Icon(
          Icons.keyboard_arrow_down_rounded,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        iconSize: 26,
      ),
      dropdownStyleData: _dropdownStyle(theme),
      menuItemStyleData: const MenuItemStyleData(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // LOAN DROPDOWN
  // ──────────────────────────────────────────────────

  Widget _buildLoanDropdown(String category) {
    final loansAsync = ref.watch(loansProvider);
    final direction = loanDirectionForCategory(category);
    final theme = Theme.of(context);

    return loansAsync.when(
      data: (loans) {
        final matches = loans
            .where(
              (loan) =>
                  loan.direction == direction &&
                  (loan.status == 'active' || loan.id == _selectedLoanId),
            )
            .toList();
        final isInitial = _isInitialLoanCategory(category);

        return DropdownButtonFormField2<int>(
          isExpanded: true,
          decoration: _dropdownDecoration(
            isInitial ? 'Link existing loan (optional)' : 'Loan',
            theme,
            helperText: isInitial
                ? 'Leave empty to create/find by note name'
                : 'Required for repayment and interest',
          ),
          valueListenable: _selectedLoanIdNotifier,
          items: matches.map((loan) {
            final isLast = loan.id == matches.last.id;
            return DropdownItem(
              value: loan.id,
              height: 56,
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondary.withValues(
                              alpha: 0.15,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.handshake_outlined,
                            size: 18,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${loan.counterpartyName} • KES ${loan.principalAmount.toStringAsFixed(0)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Divider(
                        height: 1,
                        thickness: 0.8,
                        color: theme.dividerColor,
                      ),
                    ),
                ],
              ),
            );
          }).toList(),
          onChanged: (value) => setState(() => _selectedLoanId = value),
          validator: (value) {
            if (!isInitial && value == null) return 'Please select a loan';
            return null;
          },
          buttonStyleData: const FormFieldButtonStyleData(
            padding: EdgeInsets.only(right: 8),
          ),
          iconStyleData: IconStyleData(
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            iconSize: 26,
          ),
          dropdownStyleData: _dropdownStyle(theme),
          menuItemStyleData: const MenuItemStyleData(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
          ),
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (e, s) => Text('Error loading loans: $e'),
    );
  }

  // ──────────────────────────────────────────────────
  // SHARED DROPDOWN STYLES
  // ──────────────────────────────────────────────────

  InputDecoration _dropdownDecoration(
    String label,
    ThemeData theme, {
    String? helperText,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: theme.colorScheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: theme.colorScheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 16),
    );
  }

  DropdownStyleData _dropdownStyle(ThemeData theme) {
    return DropdownStyleData(
      maxHeight: 320,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: theme.colorScheme.surface,
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            spreadRadius: 1,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      offset: const Offset(0, -4),
    );
  }
}
