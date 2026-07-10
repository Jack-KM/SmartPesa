import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/parser/m_pesa_parser.dart';
import 'package:smartpesa/core/services/notification_service.dart';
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
    }

    if (widget.autoPaste && tx == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pasteFromClipboard());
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

  Future<void> _pasteFromClipboard() async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;

      if (text == null || text.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Clipboard is empty')),
          );
        }
        return;
      }

      final parseResult = MPesaParser.parse(text);

      if (!parseResult.success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(parseResult.errorMessage ?? 'Could not parse M-Pesa message'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final transaction = parseResult.transaction!;
      setState(() {
        _amountController.text = transaction.amount.toStringAsFixed(2);
        _feeController.text = transaction.fee.toStringAsFixed(2);
        _noteController.text = transaction.counterparty ?? '';
        if (transaction.balance != null) {
          _balanceController.text = transaction.balance!.toStringAsFixed(2);
        }
        _transactionType =
            transaction.type.budgetCategory == 'Income' ? 'income' : 'expense';
        _selectedCategoryId = null;
        _selectedDate = transaction.timestamp;
        _selectedTime = TimeOfDay.fromDateTime(transaction.timestamp);
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('M-Pesa transaction parsed successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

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

  Future<void> _saveTransaction() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category')),
      );
      return;
    }

    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account')),
      );
      return;
    }

    final database = ref.read(databaseProvider);
    final categories = await database.getCategoriesByType(_transactionType);
    final category = _categoryById(categories, _selectedCategoryId!);
    if (category == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Selected category was not found')),
        );
      }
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Transaction saved successfully')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving transaction: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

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
        notificationService: ref.read(notificationServiceProvider),
      );
    } else {
      await database.updateTransaction(existing.copyWith(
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
      ));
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
        final existingLoan = await database.findActiveLoanByCounterpartyAndDirection(
          counterparty,
          direction,
        );
        loanId = existingLoan?.id ??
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
        await database.updateLoan(loan.copyWith(
          counterpartyName: counterparty,
          principalAmount: amount,
          direction: direction,
          startDate: timestamp,
        ));
      }

      await _upsertTransaction(database, amount, fee, category, timestamp,
          accountId, note, balance, loanId);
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
      await _upsertTransaction(database, amount, fee, category, timestamp,
          accountId, note, balance, loanId);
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
    if (existing != null && existing.loanId == loanId && _isRepaymentCategory(existing.category)) {
      repaid -= existing.amount;
    }
    final remainingPrincipal = loan.principalAmount - repaid;

    if (amount > remainingPrincipal && remainingPrincipal > 0) {
      final interestCategory = loan.direction == 'lent'
          ? interestReceivedCategory
          : interestPaidCategory;
      await _upsertTransaction(database, remainingPrincipal, fee, category,
          timestamp, accountId, note, balance, loanId);
      await database.insertTransaction(TransactionsCompanion.insert(
        amount: amount - remainingPrincipal,
        fee: 0.0,
        category: interestCategory,
        type: loan.direction == 'lent' ? 'income' : 'expense',
        timestamp: timestamp,
        accountId: accountId,
        note: drift.Value(note ?? 'Interest for ${loan.counterpartyName}'),
        isLoanRelated: const drift.Value(true),
        loanId: drift.Value(loanId),
      ));
    } else {
      await _upsertTransaction(database, amount, fee, category, timestamp,
          accountId, note, balance, loanId);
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
      await database.insertTransaction(TransactionsCompanion.insert(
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
      ));
    } else {
      await database.updateTransaction(existing.copyWith(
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
      ));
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
      category == loanRepaymentReceivedCategory || category == loanRepaymentMadeCategory;

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesByTypeProvider(_transactionType));
    final accountsAsync = ref.watch(accountsProvider);
    final isEditing = widget.transaction != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Transaction' : 'Add Transaction'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!isEditing) ...[
              Builder(
                builder: (context) {
                  final theme = Theme.of(context);
                  return FilledButton.icon(
                    onPressed: _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste),
                    label: const Text('Paste M-Pesa SMS'),
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.secondary,
                      foregroundColor: theme.colorScheme.onSecondary,
                      minimumSize: const Size.fromHeight(48),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
            ],
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Expense'), icon: Icon(Icons.remove_circle_outline)),
                ButtonSegment(value: 'income', label: Text('Income'), icon: Icon(Icons.add_circle_outline)),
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
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please enter an amount';
                if (double.tryParse(value) == null) return 'Please enter a valid number';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _feeController,
              decoration: const InputDecoration(
                labelText: 'Transaction Fee',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
                helperText: 'Enter 0 if no fee',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please enter transaction fee (0 if none)';
                if (double.tryParse(value) == null) return 'Please enter a valid number';
                return null;
              },
            ),
            const SizedBox(height: 16),
            categoriesAsync.when(
              data: (categories) {
                final theme = Theme.of(context);
                final tx = widget.transaction;
                if (tx != null && _selectedCategoryId == null) {
                  final match = categories.where((c) => c.name == tx.category);
                  if (match.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) setState(() => _selectedCategoryId = match.first.id);
                    });
                  }
                }

                final selectedCategory = _selectedCategoryName(categories);
                return Column(
                  children: [
                    DropdownButtonFormField2<int>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Category',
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
                      ),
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
                                        color: theme.colorScheme.primary.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Icon(
                                        getCategoryIcon(category.icon),
                                        size: 18,
                                        color: theme.colorScheme.primary,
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
                        icon: Icon(Icons.keyboard_arrow_down_rounded, color: theme.colorScheme.onSurfaceVariant),
                        iconSize: 26,
                      ),
                      dropdownStyleData: DropdownStyleData(
                        maxHeight: 320,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: theme.colorScheme.surface,
                          border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.5)),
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
                      ),
                      menuItemStyleData: const MenuItemStyleData(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                      ),
                    ),
                    if (selectedCategory != null && isLoanCategory(selectedCategory)) ...[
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
            accountsAsync.when(
              data: (accounts) {
                final theme = Theme.of(context);
                if (_selectedAccountId == null && accounts.isNotEmpty) {
                  final mpesa = accounts.firstWhere(
                    (a) => a.type == 'mpesa',
                    orElse: () => accounts.first,
                  );
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _selectedAccountId = mpesa.id);
                  });
                }

                return DropdownButtonFormField2<int>(
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Account',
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
                  ),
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
                                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Icon(
                                    Icons.account_balance_wallet,
                                    size: 18,
                                    color: theme.colorScheme.primary,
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
                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: theme.colorScheme.onSurfaceVariant),
                    iconSize: 26,
                  ),
                  dropdownStyleData: DropdownStyleData(
                    maxHeight: 280,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: theme.colorScheme.surface,
                      border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.5)),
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
                  ),
                  menuItemStyleData: const MenuItemStyleData(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
                  ),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, s) => Text('Error loading accounts: $e'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectDate,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(DateFormat('MMM dd, yyyy').format(_selectedDate)),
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
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _balanceController,
              decoration: const InputDecoration(
                labelText: 'M-Pesa Balance (optional)',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
                helperText: 'Your balance after this transaction',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              enabled: false,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saveTransaction,
              icon: const Icon(Icons.save),
              label: Text(isEditing ? 'Save Changes' : 'Save Transaction'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoanDropdown(String category) {
    final loansAsync = ref.watch(loansProvider);
    final direction = loanDirectionForCategory(category);
    return loansAsync.when(
      data: (loans) {
        final theme = Theme.of(context);
        final matches = loans
            .where((loan) => loan.direction == direction &&
                (loan.status == 'active' || loan.id == _selectedLoanId))
            .toList();
        final isInitial = _isInitialLoanCategory(category);
        return DropdownButtonFormField2<int>(
          isExpanded: true,
          decoration: InputDecoration(
            labelText: isInitial ? 'Link existing loan (optional)' : 'Loan',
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
                            color: theme.colorScheme.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            Icons.handshake_outlined,
                            size: 18,
                            color: theme.colorScheme.primary,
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
            icon: Icon(Icons.keyboard_arrow_down_rounded, color: theme.colorScheme.onSurfaceVariant),
            iconSize: 26,
          ),
          dropdownStyleData: DropdownStyleData(
            maxHeight: 280,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: theme.colorScheme.surface,
              border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.5)),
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
          ),
          menuItemStyleData: const MenuItemStyleData(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 0),
          ),
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (e, s) => Text('Error loading loans: $e'),
    );
  }
}
