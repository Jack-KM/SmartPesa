import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:drift/drift.dart' as drift;

class AccountsManagementScreen extends ConsumerWidget {
  const AccountsManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Accounts'),
      ),
      body: accountsAsync.when(
        data: (accounts) {
          if (accounts.isEmpty) {
            return _buildEmptyState(context);
          }

          return ListView.builder(
            itemCount: accounts.length,
            itemBuilder: (context, index) {
              return _buildAccountTile(context, ref, accounts[index]);
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Error loading accounts')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddAccountDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Account'),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_wallet_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No Accounts',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Add an account to track your transactions',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountTile(BuildContext context, WidgetRef ref, Account account) {
    final theme = Theme.of(context);

    IconData icon;
    switch (account.type.toLowerCase()) {
      case 'mpesa':
        icon = Icons.phone_android;
        break;
      case 'bank':
        icon = Icons.account_balance;
        break;
      case 'cash':
        icon = Icons.money;
        break;
      default:
        icon = Icons.account_balance_wallet;
    }

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: theme.colorScheme.primaryContainer,
        child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
      ),
      title: Text(account.name),
      subtitle: Text('${account.type} • Initial balance: KES ${account.initialBalance.toStringAsFixed(0)}'),
      trailing: PopupMenuButton(
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit),
                SizedBox(width: 12),
                Text('Edit'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete),
                SizedBox(width: 12),
                Text('Delete'),
              ],
            ),
          ),
        ],
        onSelected: (value) {
          if (value == 'edit') {
            _showEditAccountDialog(context, ref, account);
          } else if (value == 'delete') {
            _showDeleteConfirmation(context, ref, account);
          }
        },
      ),
    );
  }

  void _showAddAccountDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => _AccountDialog(
        title: 'Add Account',
        onSave: (name, type, initialBalance) async {
          final database = ref.read(databaseProvider);
          await database.into(database.accounts).insert(
                AccountsCompanion.insert(
                  name: name,
                  type: type,
                  initialBalance: drift.Value(initialBalance),
                ),
              );
          ref.invalidate(accountsProvider);
        },
      ),
    );
  }

  void _showEditAccountDialog(BuildContext context, WidgetRef ref, Account account) {
    showDialog(
      context: context,
      builder: (context) => _AccountDialog(
        title: 'Edit Account',
        initialName: account.name,
        initialType: account.type,
        initialBalance: account.initialBalance,
        onSave: (name, type, initialBalance) async {
          final database = ref.read(databaseProvider);
          await database.update(database.accounts).replace(
                account.copyWith(
                  name: name,
                  type: type,
                  initialBalance: initialBalance,
                ),
              );
          ref.invalidate(accountsProvider);
        },
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, WidgetRef ref, Account account) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: Text('Are you sure you want to delete "${account.name}"? Transactions in this account will remain but may show incorrect account references.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final database = ref.read(databaseProvider);
              await database.delete(database.accounts).delete(account);
              ref.invalidate(accountsProvider);
              if (context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _AccountDialog extends StatefulWidget {
  final String title;
  final String? initialName;
  final String? initialType;
  final double? initialBalance;
  final Future<void> Function(String name, String type, double initialBalance) onSave;

  const _AccountDialog({
    required this.title,
    this.initialName,
    this.initialType,
    this.initialBalance,
    required this.onSave,
  });

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  late TextEditingController _nameController;
  late TextEditingController _balanceController;
  late String _selectedType;

  final List<String> _accountTypes = ['mpesa', 'bank', 'cash'];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _balanceController = TextEditingController(
      text: widget.initialBalance?.toStringAsFixed(0) ?? '0',
    );
    _selectedType = widget.initialType ?? 'mpesa';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Account Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            value: _selectedType,
            decoration: const InputDecoration(
              labelText: 'Account Type',
              border: OutlineInputBorder(),
            ),
            items: _accountTypes.map((type) {
              return DropdownMenuItem(
                value: type,
                child: Text(type.toUpperCase()),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() => _selectedType = value);
              }
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _balanceController,
            decoration: const InputDecoration(
              labelText: 'Initial Balance',
              prefixText: 'KES ',
              border: OutlineInputBorder(),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final name = _nameController.text.trim();
            final balance = double.tryParse(_balanceController.text) ?? 0;

            if (name.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please enter account name')),
              );
              return;
            }

            await widget.onSave(name, _selectedType, balance);
            if (context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
