import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/parser/m_pesa_parser.dart';
import 'package:smartpesa/core/services/notification_service.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/data/models/transaction_type.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final bool autoPaste;
  final Transaction? transaction; // If provided, edit mode

  const AddTransactionScreen({
    super.key,
    this.autoPaste = false,
    this.transaction,
  });

  @override
  ConsumerState<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _feeController = TextEditingController();
  final _noteController = TextEditingController();
  final _balanceController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _transactionType = 'expense'; // income or expense
  int? _selectedCategoryId;
  int? _selectedAccountId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    // Pre-fill form if editing
    if (widget.transaction != null) {
      final txn = widget.transaction!;
      _amountController.text = txn.amount.toStringAsFixed(2);
      _feeController.text = txn.fee.toStringAsFixed(2);
      _noteController.text = txn.note ?? '';
      _balanceController.text = txn.balance?.toStringAsFixed(2) ?? '';
      _selectedDate = txn.timestamp;
      _selectedTime = TimeOfDay.fromDateTime(txn.timestamp);
      _transactionType = txn.type;
      _selectedAccountId = txn.accountId;
      // Category ID will be set after categories load
    } else if (widget.autoPaste) {
      // Auto-paste from clipboard if requested (e.g., from Home screen FAB)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pasteFromClipboard();
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _feeController.dispose();
    _noteController.dispose();
    _balanceController.dispose();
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

      // Parse the M-Pesa message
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

      // Pre-fill form with parsed data
      final transaction = parseResult.transaction!;
      setState(() {
        _amountController.text = transaction.amount.toStringAsFixed(2);
        _feeController.text = transaction.fee.toStringAsFixed(2);
        _noteController.text = transaction.counterparty ?? '';
        if (transaction.balance != null) {
          _balanceController.text = transaction.balance!.toStringAsFixed(2);
        }
        // Use the transaction's budget category to determine income vs expense
        _transactionType = transaction.type.budgetCategory == 'Income' ? 'income' : 'expense';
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
    // Prevent double submission
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) {
      return;
    }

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

    setState(() => _isSaving = true);

    final timestamp = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    try {
      final database = ref.read(databaseProvider);

      // Get the category name from the selected category ID
      final categoriesAsync = ref.read(categoriesByTypeProvider(_transactionType));
      final categories = categoriesAsync.value;
      if (categories == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Categories not loaded')),
          );
        }
        return;
      }
      final category = categories.firstWhere((c) => c.id == _selectedCategoryId);

      final isEditMode = widget.transaction != null;

      if (isEditMode) {
        // Update existing transaction
        final updatedTransaction = widget.transaction!.copyWith(
          amount: double.parse(_amountController.text),
          fee: double.parse(_feeController.text),
          category: category.name,
          type: _transactionType,
          timestamp: timestamp,
          accountId: _selectedAccountId!,
          note: drift.Value(_noteController.text.isEmpty ? null : _noteController.text),
          balance: drift.Value(_balanceController.text.isEmpty ? null : double.parse(_balanceController.text)),
        );
        await database.updateTransaction(updatedTransaction);
      } else {
        // Insert new transaction
        final transaction = TransactionsCompanion(
          amount: drift.Value(double.parse(_amountController.text)),
          fee: drift.Value(double.parse(_feeController.text)),
          category: drift.Value(category.name),
          type: drift.Value(_transactionType),
          timestamp: drift.Value(timestamp),
          accountId: drift.Value(_selectedAccountId!),
          note: drift.Value(_noteController.text.isEmpty ? null : _noteController.text),
          balance: drift.Value(
            _balanceController.text.isEmpty ? null : double.parse(_balanceController.text),
          ),
          isLoanRelated: const drift.Value(false),
        );

        final notificationService = ref.read(notificationServiceProvider);
        await database.insertTransaction(
          transaction,
          notificationService: notificationService,
        );
      }

      ref.invalidate(transactionsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isEditMode ? 'Transaction updated successfully' : 'Transaction saved successfully'),
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving transaction: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesByTypeProvider(_transactionType));
    final accountsAsync = ref.watch(accountsProvider);
    final isEditMode = widget.transaction != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditMode ? 'Edit Transaction' : 'Add Transaction'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Transaction type selector
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Expense'), icon: Icon(Icons.remove_circle_outline)),
                ButtonSegment(value: 'income', label: Text('Income'), icon: Icon(Icons.add_circle_outline)),
              ],
              selected: {_transactionType},
              onSelectionChanged: (Set<String> newSelection) {
                setState(() {
                  _transactionType = newSelection.first;
                  _selectedCategoryId = null; // Reset category when type changes
                });
              },
            ),
            const SizedBox(height: 16),

            // Amount field
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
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

            // Fee field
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

            // Category dropdown
            categoriesAsync.when(
              data: (categories) {
                // In edit mode, set category ID from the transaction's category name
                if (isEditMode && _selectedCategoryId == null && categories.isNotEmpty) {
                  final matchingCategory = categories.where(
                    (c) => c.name == widget.transaction!.category,
                  );
                  if (matchingCategory.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() => _selectedCategoryId = matchingCategory.first.id);
                      }
                    });
                  }
                }

                return DropdownButtonFormField<int>(
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedCategoryId,
                  items: categories.map((category) {
                    return DropdownMenuItem(
                      value: category.id,
                      child: Row(
                        children: [
                          Icon(getCategoryIcon(category.icon)),
                          const SizedBox(width: 8),
                          Text(category.name),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selectedCategoryId = value);
                  },
                  validator: (value) {
                    if (value == null) {
                      return 'Please select a category';
                    }
                    return null;
                  },
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, s) => Text('Error loading categories: $e'),
            ),
            const SizedBox(height: 16),

            // Account dropdown
            accountsAsync.when(
              data: (accounts) {
                // Auto-select M-Pesa account if it exists and nothing is selected
                if (_selectedAccountId == null && accounts.isNotEmpty) {
                  final mpesa = accounts.firstWhere(
                    (a) => a.type == 'mpesa',
                    orElse: () => accounts.first,
                  );
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    setState(() => _selectedAccountId = mpesa.id);
                  });
                }

                return DropdownButtonFormField<int>(
                  decoration: const InputDecoration(
                    labelText: 'Account',
                    border: OutlineInputBorder(),
                  ),
                  value: _selectedAccountId,
                  items: accounts.map((account) {
                    return DropdownMenuItem(
                      value: account.id,
                      child: Text(account.name),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _selectedAccountId = value);
                  },
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, s) => Text('Error loading accounts: $e'),
            ),
            const SizedBox(height: 16),

            // Date and time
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

            // Note field
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // Balance field (readonly info)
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

            // Save button
            FilledButton.icon(
              onPressed: _saveTransaction,
              icon: const Icon(Icons.save),
              label: Text(isEditMode ? 'Update Transaction' : 'Save Transaction'),
            ),
          ],
        ),
      ),
      floatingActionButton: isEditMode ? null : Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Secondary FAB - Paste M-Pesa
          FloatingActionButton.extended(
            onPressed: _pasteFromClipboard,
            backgroundColor: const Color(0xFF1D9E75), // M-Pesa green
            icon: const Icon(Icons.content_paste),
            label: const Text('Paste M-Pesa'),
            heroTag: 'paste_mpesa',
          ),
        ],
      ),
    );
  }
}
