import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';

class CreateBudgetSheet extends ConsumerStatefulWidget {
  final String? prefillCategory;
  final double? prefillAmount;
  final Budget? existingBudget;
  final VoidCallback? onDelete;

  const CreateBudgetSheet({
    super.key,
    this.prefillCategory,
    this.prefillAmount,
    this.existingBudget,
    this.onDelete,
  });

  @override
  ConsumerState<CreateBudgetSheet> createState() => _CreateBudgetSheetState();
}

class _CreateBudgetSheetState extends ConsumerState<CreateBudgetSheet> {
  Category? _selectedCategory;
  Budget? _existingBudget;
  bool _didPrefill = false;
  final _amountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _onCategorySelected(Category category, {Budget? existingBudget}) {
    setState(() {
      _selectedCategory = category;
      _existingBudget = existingBudget;
      _amountController.clear();
    });
  }

  void _maybeApplyPrefill(List<Category> categories, List<Budget> budgets) {
    if (_didPrefill || widget.prefillCategory == null) return;
    _didPrefill = true;

    final matchedCategory = categories.cast<Category?>().firstWhere(
          (c) => c?.name == widget.prefillCategory,
          orElse: () => null,
        );

    if (matchedCategory == null) return;

    final matchedBudget = budgets.cast<Budget?>().firstWhere(
          (b) => b?.category == widget.prefillCategory,
          orElse: () => null,
        );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onCategorySelected(matchedCategory, existingBudget: matchedBudget);
      if (widget.prefillAmount != null && mounted) {
        setState(() {
          _amountController.text = widget.prefillAmount!.toStringAsFixed(0);
        });
      }
    });
  }

  Future<void> _saveBudget() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategory == null) {
      _showSnackBar('Please select a category');
      return;
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      _showSnackBar('Please enter a valid amount');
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
      _showSnackBar(
        _existingBudget != null
            ? 'Budget updated for ${_selectedCategory!.name}'
            : 'Budget created for ${_selectedCategory!.name}',
        color: AppColors.success,
      );
    }
  }

  void _showSnackBar(String message, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoriesAsync = ref.watch(categoriesByTypeProvider('expense'));
    final budgetsAsync = ref.watch(budgetsProvider);
    final currencyFormat = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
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
                      _existingBudget != null ? 'Update Budget' : 'Create Budget',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_existingBudget != null && widget.onDelete != null)
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.error,
                            ),
                            onPressed: widget.onDelete,
                            tooltip: 'Delete budget',
                          ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(),

              // Content
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(24),
                    children: [
                      // Step 1: Select category
                      _buildSectionHeader(theme, 'Select Category'),
                      const SizedBox(height: 12),

                      categoriesAsync.when(
                        data: (categories) {
                          return budgetsAsync.when(
                            data: (budgets) {
                              _maybeApplyPrefill(categories, budgets);
                              return _buildCategoryChips(
                                theme,
                                categories,
                                budgets,
                              );
                            },
                            loading: () => const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            error: (_, __) => const Text('Error loading budgets'),
                          );
                        },
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (_, __) => const Text('Error loading categories'),
                      ),

                      if (_selectedCategory != null) ...[
                        const SizedBox(height: 32),

                        // Step 2: Set amount
                        _buildSectionHeader(theme, 'Monthly Limit'),
                        const SizedBox(height: 12),

                        // Suggested amount
                        _buildSuggestedAmount(theme, currencyFormat),
                        const SizedBox(height: 16),

                        // Amount input
                        TextFormField(
                          controller: _amountController,
                          decoration: InputDecoration(
                            labelText: 'Monthly Budget',
                            prefixText: 'KES ',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            helperText: 'You can adjust the suggested amount',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: false,
                          ),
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
                      ],
                    ],
                  ),
                ),
              ),

              // Save button
              if (_selectedCategory != null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: FilledButton(
                    onPressed: _saveBudget,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _existingBudget != null ? 'Update Budget' : 'Create Budget',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(ThemeData theme, String title) {
    return Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildCategoryChips(
    ThemeData theme,
    List<Category> categories,
    List<Budget> budgets,
  ) {
    final existingCategories = budgets.map((b) => b.category).toSet();

    final availableCategories = categories.where((c) {
      final hasBudget = existingCategories.contains(c.name);
      final isPrefillTarget = c.name == widget.prefillCategory;
      return !hasBudget || isPrefillTarget;
    }).toList();

    if (availableCategories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 40,
              color: AppColors.success.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              'All expense categories have budgets',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: availableCategories.map((category) {
        final isSelected = _selectedCategory?.id == category.id;
        final matchedBudget = budgets
            .cast<Budget?>()
            .firstWhere(
              (b) => b?.category == category.name,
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
                color: isSelected
                    ? theme.colorScheme.onSecondaryContainer
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                category.name,
                style: TextStyle(
                  color: isSelected
                      ? theme.colorScheme.onSecondaryContainer
                      : null,
                ),
              ),
            ],
          ),
          selectedColor: AppColors.primary,
          checkmarkColor: theme.colorScheme.onSecondaryContainer,
          onSelected: (_) => _onCategorySelected(
            category,
            existingBudget: matchedBudget,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSuggestedAmount(ThemeData theme, NumberFormat currencyFormat) {
    if (_selectedCategory == null) return const SizedBox.shrink();

    final suggestedAsync = ref.watch(
      suggestedBudgetProvider(_selectedCategory!.name),
    );

    return suggestedAsync.when(
      data: (suggested) {
        if (suggested == null) {
          return _buildInfoCard(
            theme,
            icon: Icons.info_outline_rounded,
            message: 'No spending history for this category yet',
            color: theme.colorScheme.onSurfaceVariant,
          );
        }

        // Auto-fill if amount is empty
        if (_amountController.text.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _amountController.text.isEmpty) {
              _amountController.text = suggested.toStringAsFixed(0);
            }
          });
        }

        return _buildInfoCard(
          theme,
          icon: Icons.lightbulb_outline_rounded,
          message:
              'Based on your spending history, we suggest ${currencyFormat.format(suggested)}',
          color: AppColors.primary,
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildInfoCard(
    ThemeData theme, {
    required IconData icon,
    required String message,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
