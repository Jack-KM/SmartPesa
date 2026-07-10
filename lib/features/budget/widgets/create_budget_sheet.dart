import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class CreateBudgetSheet extends ConsumerStatefulWidget {
  final String? prefillCategory;
  final double? prefillAmount;

  const CreateBudgetSheet({
    super.key,
    this.prefillCategory,
    this.prefillAmount,
  });

  @override
  ConsumerState<CreateBudgetSheet> createState() => _CreateBudgetSheetState();
}

class _CreateBudgetSheetState extends ConsumerState<CreateBudgetSheet> {
  Category? _selectedCategory;
  Budget? _existingBudget; // null = creating new, non-null = editing this row
  double? _suggestedAmount;
  bool _isCalculating = false;
  bool _didPrefill = false;
  final _amountController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _onCategorySelected(
    Category category, {
    Budget? existingBudget,
  }) async {
    setState(() {
      _selectedCategory = category;
      _existingBudget = existingBudget;
      _isCalculating = true;
      _suggestedAmount = null;
      _amountController.clear();
    });

    // Calculate suggested amount
    final transactions = await ref.read(transactionsProvider.future);
    final suggested = await calculateSuggestedBudget(
      category.name,
      transactions,
    );

    if (mounted) {
      setState(() {
        _suggestedAmount = suggested;
        _isCalculating = false;
        if (suggested != null) {
          _amountController.text = suggested.toStringAsFixed(0);
        }
      });
    }
  }

  /// Handles prefill from a BudgetInsight (category name + suggested amount).
  /// Runs once categories/budgets have loaded, since we need the real
  /// [Category] (and possibly [Budget]) objects, not just names.
  void _maybeApplyPrefill(List<Category> categories, List<Budget> budgets) {
    if (_didPrefill || widget.prefillCategory == null) return;
    _didPrefill = true;

    final matchedCategory = categories
        .where((c) => c.name == widget.prefillCategory)
        .cast<Category?>()
        .firstWhere((c) => c != null, orElse: () => null);

    if (matchedCategory == null) return;

    final matchedBudget = budgets
        .where((b) => b.category == widget.prefillCategory)
        .cast<Budget?>()
        .firstWhere((b) => b != null, orElse: () => null);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _onCategorySelected(matchedCategory, existingBudget: matchedBudget);
      // Prefer the insight's suggested amount over the generic
      // calculateSuggestedBudget() result, since it's context-specific.
      if (widget.prefillAmount != null && mounted) {
        setState(() {
          _amountController.text = widget.prefillAmount!.toStringAsFixed(0);
        });
      }
    });
  }

  Future<void> _saveBudget() async {
    if (_selectedCategory == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please select a category')));
      return;
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid amount')),
      );
      return;
    }

    final database = ref.read(databaseProvider);

    if (_existingBudget != null) {
      await database.updateBudget(
        _existingBudget!.copyWith(monthlyLimit: amount),
      );
    } else {
      await database.insertBudget(
        BudgetsCompanion.insert(
          category: _selectedCategory!.name,
          monthlyLimit: amount,
        ),
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _existingBudget != null
                ? 'Budget updated for ${_selectedCategory!.name}'
                : 'Budget created for ${_selectedCategory!.name}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesByTypeProvider('expense'));
    final budgetsAsync = ref.watch(budgetsProvider);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 0,
    );

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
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
                  color: theme.colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.4,
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _existingBudget != null
                          ? 'Update Budget'
                          : 'Create Budget',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),

              const Divider(),

              // Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(24),
                  children: [
                    // Step 1: Select category
                    Text(
                      'Select Category',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),

                    categoriesAsync.when(
                      data: (categories) {
                        return budgetsAsync.when(
                          data: (budgets) {
                            _maybeApplyPrefill(categories, budgets);

                            final existingCategories = budgets
                                .map((b) => b.category)
                                .toSet();

                            // Categories with no budget yet, plus — if we're
                            // prefilling an edit — the one category being
                            // edited, even though it already has a budget.
                            final availableCategories = categories.where((c) {
                              final hasBudget = existingCategories.contains(
                                c.name,
                              );
                              final isPrefillTarget =
                                  c.name == widget.prefillCategory;
                              return !hasBudget || isPrefillTarget;
                            }).toList();

                            if (availableCategories.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Text(
                                  'All expense categories already have budgets',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              );
                            }

                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: availableCategories.map((category) {
                                final isSelected =
                                    _selectedCategory?.id == category.id;
                                final matchedBudget = budgets
                                    .where((b) => b.category == category.name)
                                    .cast<Budget?>()
                                    .firstWhere(
                                      (b) => b != null,
                                      orElse: () => null,
                                    );
                                return FilterChip(
                                  selected: isSelected,
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        getCategoryIcon(category.icon),
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(category.name),
                                    ],
                                  ),
                                  onSelected: (_) => _onCategorySelected(
                                    category,
                                    existingBudget: matchedBudget,
                                  ),
                                );
                              }).toList(),
                            );
                          },
                          loading: () => const CircularProgressIndicator(),
                          error: (_, __) => const Text('Error loading budgets'),
                        );
                      },
                      loading: () => const CircularProgressIndicator(),
                      error: (_, __) => const Text('Error loading categories'),
                    ),

                    if (_selectedCategory != null) ...[
                      const SizedBox(height: 32),

                      // Step 2: Set amount
                      Text(
                        'Monthly Limit',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Suggested amount info
                      if (_isCalculating)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_suggestedAmount != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.lightbulb_outline,
                                color: theme.colorScheme.onPrimaryContainer,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Based on your spending history, we suggest ${currencyFormat.format(_suggestedAmount)}',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: theme.colorScheme.onSurfaceVariant,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'No spending history for this category yet',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 16),

                      // Amount input
                      TextFormField(
                        controller: _amountController,
                        decoration: const InputDecoration(
                          labelText: 'Monthly Budget',
                          prefixText: 'KES ',
                          border: OutlineInputBorder(),
                          helperText: 'You can adjust the suggested amount',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: false,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Save button
              if (_selectedCategory != null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: FilledButton(
                    onPressed: _saveBudget,
                    child: Text(
                      _existingBudget != null
                          ? 'Update Budget'
                          : 'Create Budget',
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
