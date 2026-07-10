import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';

class DataManagementScreen extends ConsumerStatefulWidget {
  const DataManagementScreen({super.key});

  @override
  ConsumerState<DataManagementScreen> createState() => _DataManagementScreenState();
}

class _DataManagementScreenState extends ConsumerState<DataManagementScreen> {
  bool _isExporting = false;
  bool _isImporting = false;

  Future<void> _exportData() async {
    setState(() => _isExporting = true);

    try {
      final database = ref.read(databaseProvider);

      // Fetch all data
      final accounts = await database.getAllAccounts();
      final categories = await database.getAllCategories();
      final transactions = await database.getAllTransactions();
      final budgets = await database.getAllBudgets();

      // Build export structure
      final exportData = {
        'export_date': DateTime.now().toIso8601String(),
        'app_version': '0.1.0',
        'schema_version': 2,
        'data': {
          'accounts': accounts.map((a) => {
            'id': a.id,
            'name': a.name,
            'type': a.type,
            'initialBalance': a.initialBalance,
            'createdAt': a.createdAt.toIso8601String(),
          }).toList(),
          'categories': categories.map((c) => {
            'id': c.id,
            'name': c.name,
            'icon': c.icon,
            'type': c.type,
          }).toList(),
          'transactions': transactions.map((t) => {
            'id': t.id,
            'amount': t.amount,
            'fee': t.fee,
            'category': t.category,
            'type': t.type,
            'timestamp': t.timestamp.toIso8601String(),
            'accountId': t.accountId,
            'note': t.note,
            'balance': t.balance,
            'isLoanRelated': t.isLoanRelated,
            'loanId': t.loanId,
          }).toList(),
          'budgets': budgets.map((b) => {
            'id': b.id,
            'category': b.category,
            'monthlyLimit': b.monthlyLimit,
            'createdAt': b.createdAt.toIso8601String(),
          }).toList(),
        },
      };

      // Convert to JSON
      final jsonString = const JsonEncoder.withIndent('  ').convert(exportData);

      // Save to the user-visible Documents folder via a platform channel
      // (MediaStore on Android). This avoids the app's private internal
      // storage (/data/user/0/...) which is not accessible to the user.
      final fileName = 'smartpesa_backup_${DateFormat('yyyy-MM-dd_HHmmss').format(DateTime.now())}.json';
      const documentsChannel = MethodChannel('com.example.smartpesa/documents');
      final uri = await documentsChannel.invokeMethod<String>(
        'saveToDocuments',
        {
          'fileName': fileName,
          'bytes': Uint8List.fromList(utf8.encode(jsonString)),
        },
      );

      if (uri == null) {
        throw Exception('Could not save file to Documents.');
      }

      final savedPath = uri.startsWith('content://')
          ? 'Documents/SmartPesa/$fileName'
          : uri;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Data exported to:\n$savedPath'),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'OK',
              onPressed: () {},
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _importData() async {
    // Pick file
    final xFile = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'JSON files',
          extensions: ['json'],
        ),
      ],
    );

    if (xFile == null) {
      return;
    }

    setState(() => _isImporting = true);

    try {
      final file = File(xFile.path);
      final jsonString = await file.readAsString();
      final data = jsonDecode(jsonString) as Map<String, dynamic>;

      // Validate structure
      if (!data.containsKey('data')) {
        throw Exception('Invalid backup file: missing data section');
      }

      final database = ref.read(databaseProvider);
      final importData = data['data'] as Map<String, dynamic>;

      int accountsImported = 0;
      int categoriesImported = 0;
      int transactionsImported = 0;
      int budgetsImported = 0;

      // Import accounts
      if (importData.containsKey('accounts')) {
        final accounts = importData['accounts'] as List;
        for (final accountData in accounts) {
          try {
            await database.into(database.accounts).insert(
              AccountsCompanion.insert(
                name: accountData['name'] as String,
                type: accountData['type'] as String,
                initialBalance: drift.Value(accountData['initialBalance'] as double),
              ),
              mode: drift.InsertMode.insertOrIgnore,
            );
            accountsImported++;
          } catch (e) {
            // Skip duplicates
          }
        }
      }

      // Import categories (skip, use defaults)
      // Categories are pre-populated, don't override

      // Import transactions
      if (importData.containsKey('transactions')) {
        final transactions = importData['transactions'] as List;
        for (final txnData in transactions) {
          try {
            await database.into(database.transactions).insert(
              TransactionsCompanion.insert(
                amount: txnData['amount'] as double,
                fee: txnData['fee'] as double,
                category: txnData['category'] as String,
                type: txnData['type'] as String,
                timestamp: DateTime.parse(txnData['timestamp'] as String),
                accountId: txnData['accountId'] as int,
                note: drift.Value(txnData['note'] as String?),
                balance: drift.Value(txnData['balance'] as double?),
                isLoanRelated: drift.Value(txnData['isLoanRelated'] as bool? ?? false),
                loanId: drift.Value(txnData['loanId'] as int?),
              ),
              mode: drift.InsertMode.insertOrIgnore,
            );
            transactionsImported++;
          } catch (e) {
            // Skip invalid transactions
          }
        }
      }

      // Import budgets
      if (importData.containsKey('budgets')) {
        final budgets = importData['budgets'] as List;
        for (final budgetData in budgets) {
          try {
            await database.into(database.budgets).insert(
              BudgetsCompanion.insert(
                category: budgetData['category'] as String,
                monthlyLimit: budgetData['monthlyLimit'] as double,
              ),
              mode: drift.InsertMode.insertOrIgnore,
            );
            budgetsImported++;
          } catch (e) {
            // Skip duplicates
          }
        }
      }

      // Invalidate providers to refresh UI
      ref.invalidate(accountsProvider);
      ref.invalidate(transactionsProvider);
      ref.invalidate(budgetsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import complete:\n'
              '$accountsImported accounts, '
              '$transactionsImported transactions, '
              '$budgetsImported budgets',
            ),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Import / Export'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Export section
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.upload,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Export Data',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Export all your accounts, transactions, and budgets to a backup file (JSON format).',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isExporting ? null : _exportData,
                    icon: _isExporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download),
                    label: Text(_isExporting ? 'Exporting...' : 'Export Data'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Import section
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.download,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Import Data',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Import data from a backup file. Existing data will be preserved, and duplicates will be skipped.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _isImporting ? null : _importData,
                    icon: _isImporting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.upload),
                    label: Text(_isImporting ? 'Importing...' : 'Import Data'),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // Info section
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: theme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'About Backup Files',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• Backup files are saved in JSON format\n'
                    '• Files are saved to your Documents folder\n'
                    '• Import will not delete existing data\n'
                    '• Duplicate records are automatically skipped',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
