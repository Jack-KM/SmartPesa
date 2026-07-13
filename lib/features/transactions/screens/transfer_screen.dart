import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:drift/drift.dart' as drift;
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:smartpesa/core/utils/snackbar.dart';

/// Screen for moving money from one account to another (with an optional
/// transfer cost). Creates two linked transactions (expense on the source
/// account, income on the destination account) joined by a [transferKey].
class TransferScreen extends ConsumerStatefulWidget {
  const TransferScreen({super.key});

  @override
  ConsumerState<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends ConsumerState<TransferScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _feeController = TextEditingController(text: '0.00');
  final _descriptionController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  final _fromAccountNotifier = ValueNotifier<int?>(null);
  final _toAccountNotifier = ValueNotifier<int?>(null);

  @override
  void dispose() {
    _amountController.dispose();
    _feeController.dispose();
    _descriptionController.dispose();
    _fromAccountNotifier.dispose();
    _toAccountNotifier.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(context: context, initialTime: _selectedTime);
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _saveTransfer() async {
    if (!_formKey.currentState!.validate()) return;

    final fromId = _fromAccountNotifier.value;
    final toId = _toAccountNotifier.value;
    if (fromId == null) {
      _showSnackBar('Please select the source account');
      return;
    }
    if (toId == null) {
      _showSnackBar('Please select the destination account');
      return;
    }
    if (fromId == toId) {
      _showSnackBar('Source and destination must be different');
      return;
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      _showSnackBar('Please enter a valid amount');
      return;
    }
    final fee = double.tryParse(_feeController.text) ?? 0.0;
    final description = _descriptionController.text.trim().isEmpty
        ? null
        : _descriptionController.text.trim();

    final database = ref.read(databaseProvider);
    final accounts = await database.getAllAccounts();
    final fromAccount = accounts.firstWhere((a) => a.id == fromId);
    final toAccount = accounts.firstWhere((a) => a.id == toId);

    // Ensure a "Transfer" category exists for consistent grouping/coloring.
    var transferCategory = (await database.getAllCategories())
        .where((c) => c.name == 'Transfer')
        .firstOrNull;
    if (transferCategory == null) {
      final id = await database.insertCategory(
        CategoriesCompanion.insert(
          name: 'Transfer',
          icon: 'swap_horiz',
          type: 'expense',
          color: const drift.Value(0xFF607D8B),
        ),
      );
      transferCategory = (await database.getAllCategories())
          .where((c) => c.id == id)
          .firstOrNull;
    }

    final timestamp = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final transferKey =
        'T${DateTime.now().microsecondsSinceEpoch}';

    try {
      // Source account: expense (outflow)
      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: amount,
          fee: fee,
          category: 'Transfer',
          type: 'expense',
          timestamp: timestamp,
          accountId: fromId,
          header: drift.Value('To: ${toAccount.name}'),
          description: drift.Value(description),
          transferKey: drift.Value(transferKey),
        ),
      );
      // Destination account: income (inflow)
      await database.insertTransaction(
        TransactionsCompanion.insert(
          amount: amount,
          fee: 0.0,
          category: 'Transfer',
          type: 'income',
          timestamp: timestamp,
          accountId: toId,
          header: drift.Value('From: ${fromAccount.name}'),
          description: drift.Value(description),
          transferKey: drift.Value(transferKey),
        ),
      );

      if (mounted) {
        _showSnackBar(
          'Transferred KES ${amount.toStringAsFixed(2)} from ${fromAccount.name} to ${toAccount.name}',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) _showSnackBar('Error: $e', error: true);
    }
  }

  void _showSnackBar(String message, {bool error = false}) {
    if (!mounted) return;
    showAppSnackBar(context, message, error: error);
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Transfer Money')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            accountsAsync.when(
              data: (accounts) {
                if (_fromAccountNotifier.value == null && accounts.isNotEmpty) {
                  final mpesa = accounts.firstWhere(
                    (a) => a.type == 'mpesa',
                    orElse: () => accounts.first,
                  );
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _fromAccountNotifier.value = mpesa.id;
                  });
                }
                if (_toAccountNotifier.value == null && accounts.length > 1) {
                  final other = accounts.firstWhere(
                    (a) => a.id != _fromAccountNotifier.value,
                    orElse: () => accounts.last,
                  );
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _toAccountNotifier.value = other.id;
                  });
                }
                return Column(
                  children: [
                    _buildAccountDropdown(
                      'From',
                      _fromAccountNotifier,
                      accounts,
                      theme,
                    ),
                    const SizedBox(height: 16),
                    _buildAccountDropdown(
                      'To',
                      _toAccountNotifier,
                      accounts,
                      theme,
                    ),
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error loading accounts: $e'),
            ),
            const SizedBox(height: 16),

            // Amount
            TextFormField(
              controller: _amountController,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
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

            // Transfer fee
            TextFormField(
              controller: _feeController,
              decoration: const InputDecoration(
                labelText: 'Transfer Cost (optional)',
                prefixText: 'KES ',
                border: OutlineInputBorder(),
                helperText: 'Enter 0 if there is no charge',
              ),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.]'))],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter the transfer cost (0 if none)';
                }
                if (double.tryParse(value) == null) {
                  return 'Please enter a valid number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Description
            TextFormField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // Date / Time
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
            const SizedBox(height: 24),

            FilledButton.icon(
              onPressed: _saveTransfer,
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Transfer'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountDropdown(
    String label,
    ValueNotifier<int?> notifier,
    List<Account> accounts,
    ThemeData theme,
  ) {
    return DropdownButtonFormField2<int>(
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      valueListenable: notifier,
      items: accounts.map((account) {
        return DropdownItem(
          value: account.id,
          child: Text(account.name),
        );
      }).toList(),
      onChanged: (value) => notifier.value = value,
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
      dropdownStyleData: DropdownStyleData(
        maxHeight: 300,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      menuItemStyleData: const MenuItemStyleData(padding: EdgeInsets.symmetric(horizontal: 14)),
    );
  }
}
