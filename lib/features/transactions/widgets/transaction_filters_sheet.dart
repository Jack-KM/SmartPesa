import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/features/transactions/providers/transaction_filters_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

class TransactionFiltersSheet extends ConsumerWidget {
  const TransactionFiltersSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(transactionFiltersProvider);
    final accountsAsync = ref.watch(accountsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Filters',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (filters.hasActiveFilters)
                      TextButton(
                        onPressed: () {
                          ref.read(transactionFiltersProvider.notifier).clearFilters();
                        },
                        child: const Text('Clear all'),
                      ),
                  ],
                ),
              ),

              const Divider(),

              // Filter options
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    const SizedBox(height: 16),

                    // Transaction type section
                    Text(
                      'Transaction Type',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      title: const Text('Income'),
                      value: filters.transactionTypes.contains('income'),
                      onChanged: (_) {
                        ref.read(transactionFiltersProvider.notifier).toggleTransactionType('income');
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),
                    CheckboxListTile(
                      title: const Text('Expense'),
                      value: filters.transactionTypes.contains('expense'),
                      onChanged: (_) {
                        ref.read(transactionFiltersProvider.notifier).toggleTransactionType('expense');
                      },
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                    ),

                    const SizedBox(height: 24),

                    // Accounts section
                    Text(
                      'Accounts',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    accountsAsync.when(
                      data: (accounts) {
                        return Column(
                          children: accounts.map((account) {
                            return CheckboxListTile(
                              title: Text(account.name),
                              value: filters.accountIds.contains(account.id),
                              onChanged: (_) {
                                ref.read(transactionFiltersProvider.notifier).toggleAccount(account.id);
                              },
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                            );
                          }).toList(),
                        );
                      },
                      loading: () => const CircularProgressIndicator(),
                      error: (_, __) => const Text('Error loading accounts'),
                    ),

                    const SizedBox(height: 24),

                    // Categories section
                    Text(
                      'Categories',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    categoriesAsync.when(
                      data: (categories) {
                        return Column(
                          children: categories.map((category) {
                            return CheckboxListTile(
                              title: Text(category.name),
                              value: filters.categoryIds.contains(category.id),
                              onChanged: (_) {
                                ref.read(transactionFiltersProvider.notifier).toggleCategory(category.id);
                              },
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: EdgeInsets.zero,
                            );
                          }).toList(),
                        );
                      },
                      loading: () => const CircularProgressIndicator(),
                      error: (_, __) => const Text('Error loading categories'),
                    ),

                    const SizedBox(height: 32),
                  ],
                ),
              ),

              // Apply button
              Padding(
                padding: const EdgeInsets.all(24),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Apply Filters'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
