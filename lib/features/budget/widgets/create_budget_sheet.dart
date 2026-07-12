import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/budget/providers/budget_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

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
  Set<String> _selectedCategoryNames = {};
  String? _budgetIcon;
  Budget? _existingBudget;
  bool _didPrefill = false;
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _onCategoryToggled(Category category) {
    setState(() {
      if (_selectedCategoryNames.contains(category.name)) {
        _selectedCategoryNames.remove(category.name);
      } else {
        _selectedCategoryNames.add(category.name);
        _budgetIcon ??= category.icon;
      }
    });
  }

  void _maybeApplyPrefill(List<Category> categories, List<Budget> budgets) {
    if (_didPrefill) return;
    _didPrefill = true;

    // Editing an existing budget
    if (widget.existingBudget != null) {
      final budget = widget.existingBudget!;
      _existingBudget = budget;
      final matched =
          categories.where((c) => budget.categoryList.contains(c.name)).toList();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _selectedCategoryNames = matched.map((c) => c.name).toSet();
          _budgetIcon = budget.icon;
          _nameController.text = budget.name ?? '';
          _amountController.text = budget.monthlyLimit.toStringAsFixed(0);
        });
      });
      return;
    }

    // Creating from a suggested category
    if (widget.prefillCategory == null) return;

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
      if (!mounted) return;
      setState(() {
        _selectedCategoryNames = {matchedCategory.name};
        _budgetIcon ??= matchedCategory.icon;
        _existingBudget = matchedBudget;
        if (widget.prefillAmount != null) {
          _amountController.text = widget.prefillAmount!.toStringAsFixed(0);
        }
      });
    });
  }

  Future<void> _saveBudget() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryNames.isEmpty) {
      _showSnackBar('Please select at least one category');
      return;
    }

    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      _showSnackBar('Please enter a valid amount');
      return;
    }

    final name = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : _selectedCategoryNames.join(' + ');

    final database = ref.read(databaseProvider);

    if (_existingBudget != null) {
      await database.updateBudget(
        _existingBudget!.copyWith(
          name: Value(name),
          icon: Value(_budgetIcon),
          categories: Value(_selectedCategoryNames.join(',')),
          monthlyLimit: amount,
        ),
      );
    } else {
      await database.insertBudget(
        BudgetsCompanion.insert(
          category: _selectedCategoryNames.first,
          monthlyLimit: amount,
          name: Value(name),
          icon: Value(_budgetIcon),
          categories: Value(_selectedCategoryNames.join(',')),
        ),
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
      _showSnackBar(
        _existingBudget != null
            ? 'Budget "$name" updated'
            : 'Budget "$name" created',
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
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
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
                      // Step 1: Select categories (multi-select)
                      _buildSectionHeader(theme, 'Select Categories'),
                      const SizedBox(height: 6),
                      Text(
                        'Choose one or more categories to group in this budget',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),

                      categoriesAsync.when(
                        data: (categories) {
                          return budgetsAsync.when(
                            data: (budgets) {
                              _maybeApplyPrefill(categories, budgets);
                              return _buildCategoryChips(theme, categories);
                            },
                            loading: () => const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            error: (_, _) => const Text('Error loading budgets'),
                          );
                        },
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (_, _) => const Text('Error loading categories'),
                      ),

                      if (_selectedCategoryNames.isNotEmpty) ...[
                        const SizedBox(height: 24),

                        // Step 2: Budget name
                        _buildSectionHeader(theme, 'Budget Name'),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: 'Name (optional)',
                            hintText: _selectedCategoryNames.join(' + '),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            helperText: 'Leave empty to use the category names',
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Step 3: Icon picker
                        _buildSectionHeader(theme, 'Icon'),
                        const SizedBox(height: 12),
                        _buildIconPicker(theme),

                        const SizedBox(height: 24),

                        // Step 4: Monthly limit
                        _buildSectionHeader(theme, 'Monthly Limit'),
                        const SizedBox(height: 12),
                        _buildSuggestedAmount(theme, currencyFormat),
                        const SizedBox(height: 16),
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
              if (_selectedCategoryNames.isNotEmpty)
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

  Widget _buildCategoryChips(ThemeData theme, List<Category> categories) {
    if (categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'No expense categories available',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: categories.map((category) {
        final isSelected = _selectedCategoryNames.contains(category.name);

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
          onSelected: (_) => _onCategoryToggled(category),
        );
      }).toList(),
    );
  }

  Widget _buildIconPicker(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.2),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 6,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1,
        ),
        itemCount: availableCategoryIcons.length,
        itemBuilder: (context, index) {
          final iconName = availableCategoryIcons[index];
          final isSelected = _budgetIcon == iconName;
          return InkWell(
            onTap: () => setState(() => _budgetIcon = iconName),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.15)
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
                border: isSelected
                    ? Border.all(color: AppColors.primary)
                    : null,
              ),
              child: Icon(
                getCategoryIcon(iconName),
                size: 20,
                color: isSelected
                    ? AppColors.primary
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSuggestedAmount(ThemeData theme, NumberFormat currencyFormat) {
    if (_selectedCategoryNames.isEmpty) return const SizedBox.shrink();

    final firstCategory = _selectedCategoryNames.first;
    final suggestedAsync = ref.watch(suggestedBudgetProvider(firstCategory));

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
      error: (_, _) => const SizedBox.shrink(),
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
