import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/loans/providers/loans_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

class AddLoanScreen extends ConsumerStatefulWidget {
  final Loan? loan;

  const AddLoanScreen({super.key, this.loan});

  @override
  ConsumerState<AddLoanScreen> createState() => _AddLoanScreenState();
}

class _AddLoanScreenState extends ConsumerState<AddLoanScreen> {
  final _formKey = GlobalKey<FormState>();
  final _counterpartyController = TextEditingController();
  final _principalController = TextEditingController();
  final _interestController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  String _direction = 'lent'; // 'lent' or 'borrowed'
  int? _selectedAccountId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final loan = widget.loan;
    if (loan == null) return;

    _counterpartyController.text = loan.counterpartyName;
    _principalController.text = loan.principalAmount.toStringAsFixed(2);
    _interestController.text = loan.interestAmount == 0
        ? ''
        : loan.interestAmount.toStringAsFixed(2);
    _selectedDate = loan.startDate;
    _selectedTime = TimeOfDay.fromDateTime(loan.startDate);
    _direction = loan.direction;
  }

  @override
  void dispose() {
    _counterpartyController.dispose();
    _principalController.dispose();
    _interestController.dispose();
    super.dispose();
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

  Future<void> _saveLoan() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final principal = double.parse(_principalController.text);
      final interest = _interestController.text.isEmpty
          ? 0.0
          : double.parse(_interestController.text);

      // Combine date and time
      final startDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final notifier = ref.read(loansProvider.notifier);
      final loan = widget.loan;
      if (loan == null) {
        await notifier.createLoan(
          counterpartyName: _counterpartyController.text.trim(),
          principalAmount: principal,
          direction: _direction,
          interestAmount: interest,
          startDate: startDateTime,
          accountId: _selectedAccountId!,
        );
      } else {
        await notifier.updateLoan(
          loanId: loan.id,
          counterpartyName: _counterpartyController.text.trim(),
          principalAmount: principal,
          direction: _direction,
          interestAmount: interest,
          startDate: startDateTime,
          accountId: _selectedAccountId!,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(loan == null
                ? 'Loan created successfully'
                : 'Loan updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving loan: ${e.toString()}'),
            backgroundColor: Colors.red,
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
    final isEditing = widget.loan != null;
    final theme = Theme.of(context);
    final accountsAsync = ref.watch(accountsProvider);
    final dateFormat = DateFormat('EEE, dd MMM yyyy');
    final timeFormat = DateFormat('HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Loan' : 'Add Loan'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Direction selector
              Text(
                'Loan Type',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'lent',
                    label: Text('Lent'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: 'borrowed',
                    label: Text('Borrowed'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                ],
                selected: {_direction},
                onSelectionChanged: (Set<String> newSelection) {
                  setState(() {
                    _direction = newSelection.first;
                  });
                },
              ),
              const SizedBox(height: 24),

              // Counterparty name
              TextFormField(
                controller: _counterpartyController,
                decoration: InputDecoration(
                  labelText: _direction == 'lent' ? 'Lent to' : 'Borrowed from',
                  hintText: 'Enter name',
                  prefixIcon: const Icon(Icons.person),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Principal amount
              TextFormField(
                controller: _principalController,
                decoration: const InputDecoration(
                  labelText: 'Principal Amount',
                  hintText: '0.00',
                  prefixIcon: Icon(Icons.money),
                  prefixText: 'KES ',
                  border: OutlineInputBorder(),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter an amount';
                  }
                  final amount = double.tryParse(value);
                  if (amount == null || amount <= 0) {
                    return 'Please enter a valid amount';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Interest amount (optional)
              TextFormField(
                controller: _interestController,
                decoration: const InputDecoration(
                  labelText: 'Interest Amount (Optional)',
                  hintText: '0.00',
                  prefixIcon: Icon(Icons.trending_up),
                  prefixText: 'KES ',
                  border: OutlineInputBorder(),
                  helperText: 'Total interest to be paid/received',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value != null && value.isNotEmpty) {
                    final amount = double.tryParse(value);
                    if (amount == null || amount < 0) {
                      return 'Please enter a valid interest amount';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Date and time pickers
              Text(
                'Loan Date & Time',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectDate,
                      icon: const Icon(Icons.calendar_today),
                      label: Text(dateFormat.format(_selectedDate)),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _selectTime,
                      icon: const Icon(Icons.access_time),
                      label: Text(timeFormat.format(
                        DateTime(_selectedDate.year, _selectedDate.month,
                            _selectedDate.day, _selectedTime.hour, _selectedTime.minute),
                      )),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Account selector
              Text(
                'Account',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              accountsAsync.when(
                data: (accounts) {
                  if (accounts.isEmpty) {
                    return const Text('No accounts available');
                  }

                  // Auto-select first account if none selected
                  if (_selectedAccountId == null && accounts.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      setState(() {
                        _selectedAccountId = accounts.first.id;
                      });
                    });
                  }

                  return DropdownButtonFormField<int>(
                    initialValue: _selectedAccountId,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.account_balance_wallet),
                    ),
                    items: accounts
                        .map((account) => DropdownMenuItem(
                              value: account.id,
                              child: Text(account.name),
                            ))
                        .toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedAccountId = value;
                      });
                    },
                    validator: (value) {
                      if (value == null) {
                        return 'Please select an account';
                      }
                      return null;
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Error: $error'),
              ),
              const SizedBox(height: 32),

              // Save button
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveLoan,
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(_isSaving
                    ? 'Saving...'
                    : isEditing
                        ? 'Save Changes'
                        : 'Create Loan'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
