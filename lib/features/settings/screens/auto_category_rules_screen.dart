import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' as drift;
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/core/services/auto_category_service.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/core/utils/snackbar.dart';
import 'package:smartpesa/core/constants/app_colors.dart';

class AutoCategoryRulesScreen extends ConsumerStatefulWidget {
  const AutoCategoryRulesScreen({super.key, this.initialCategoryFilter});

  final String? initialCategoryFilter;

  @override
  ConsumerState<AutoCategoryRulesScreen> createState() =>
      _AutoCategoryRulesScreenState();
}

class _AutoCategoryRulesScreenState
    extends ConsumerState<AutoCategoryRulesScreen> {
  String _searchQuery = '';
  String _filterType = 'all'; // 'all', 'auto', 'manual', 'exact'
  bool _isScanningPast = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategoryFilter != null) {
      _searchQuery = widget.initialCategoryFilter!.toLowerCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rulesAsync = ref.watch(watchCategoryRulesProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final autoCategoryService = ref.watch(autoCategoryServiceProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Auto-Categories & Rules'),
        actions: [
          IconButton(
            icon: const Icon(Icons.cleaning_services_rounded),
            tooltip: 'Clean Duplicates',
            onPressed: _cleanDuplicates,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // ── Self-Learning & Auto-Categorize Banner ──
            _buildHeaderCard(theme, autoCategoryService),

            // ── Search & Filter Bar ──
            _buildSearchAndFilters(theme),

            // ── Rules List ──
            Expanded(
              child: rulesAsync.when(
                data: (rules) {
                  final categoriesMap = categoriesAsync.maybeWhen(
                    data: (cats) => {for (var c in cats) c.name: c},
                    orElse: () => <String, Category>{},
                  );

                  final filteredRules = rules.where((r) {
                    final kwMatch = r.keyword
                        .toLowerCase()
                        .contains(_searchQuery.toLowerCase());
                    final catMatch = r.categoryName
                        .toLowerCase()
                        .contains(_searchQuery.toLowerCase());
                    if (!kwMatch && !catMatch) return false;

                    if (_filterType == 'auto' && !r.isAutoLearned) return false;
                    if (_filterType == 'manual' && r.isAutoLearned) return false;
                    if (_filterType == 'exact' && !r.isExactMatch) return false;
                    return true;
                  }).toList();

                  if (filteredRules.isEmpty) {
                    return _buildEmptyState(theme, rules.isEmpty);
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    itemCount: filteredRules.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final rule = filteredRules[index];
                      final category = categoriesMap[rule.categoryName];
                      return _buildRuleCard(theme, rule, category);
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, st) => Center(
                  child: Text('Error loading rules: $err'),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditRuleSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Rule'),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // HEADER CARD: Self-Learning & Past Transactions Action
  // ──────────────────────────────────────────────────

  Widget _buildHeaderCard(ThemeData theme, AutoCategoryService service) {
    final isAutoLearn = service.isAutoLearnEnabled;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
            theme.colorScheme.surfaceContainerHighest,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Smart Auto-Categorization',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Inspired by Cashew • Learns as you use it',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Self-learning toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Auto-learn rules when I save transactions',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch.adaptive(
                value: isAutoLearn,
                onChanged: (val) async {
                  await service.setAutoLearnEnabled(val);
                  setState(() {});
                },
              ),
            ],
          ),
          const Divider(height: 20),
          // Run on past transactions button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isScanningPast ? null : _runAutoCategorizePast,
              icon: _isScanningPast
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bolt_rounded),
              label: Text(
                _isScanningPast
                    ? 'Scanning & Categorizing Past Transactions...'
                    : 'Run Auto-Categorize on Past Transactions',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // SEARCH & FILTERS
  // ──────────────────────────────────────────────────

  Widget _buildSearchAndFilters(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search keyword (e.g. NAIVAS, KPLC, UBER)...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerLow,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip(theme, 'all', 'All Rules'),
                const SizedBox(width: 8),
                _buildFilterChip(
                  theme,
                  'auto',
                  '⚡ Auto-Learned',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  theme,
                  'manual',
                  '👤 Custom Rules',
                ),
                const SizedBox(width: 8),
                _buildFilterChip(theme, 'exact', '🎯 Exact Match Only'),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildFilterChip(ThemeData theme, String type, String label) {
    final isSelected = _filterType == type;
    return FilterChip(
      selected: isSelected,
      label: Text(label),
      onSelected: (_) => setState(() => _filterType = type),
      selectedColor: theme.colorScheme.primaryContainer,
      checkmarkColor: theme.colorScheme.primary,
      labelStyle: TextStyle(
        color: isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // RULE CARD
  // ──────────────────────────────────────────────────

  Widget _buildRuleCard(
    ThemeData theme,
    CategoryRule rule,
    Category? category,
  ) {
    final categoryColor = category?.color != null
        ? Color(category!.color!)
        : theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          // Category Icon badge
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: categoryColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              category != null ? getCategoryIcon(category.icon) : Icons.label,
              color: categoryColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          // Rule info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            rule.keyword,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (rule.isAutoLearned)
                        Tooltip(
                          message: 'Auto-learned from your transaction history',
                          child: Icon(
                            Icons.auto_awesome,
                            size: 16,
                            color: AppColors.warning,
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        '→ ${rule.categoryName}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: categoryColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        rule.isExactMatch ? 'Exact Match' : 'Contains Substring',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Actions
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => _showAddEditRuleSheet(context, existingRule: rule),
            tooltip: 'Edit Rule',
          ),
          IconButton(
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: theme.colorScheme.error,
            ),
            onPressed: () => _deleteRule(rule),
            tooltip: 'Delete Rule',
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool noRulesAtAll) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              noRulesAtAll
                  ? Icons.auto_awesome_rounded
                  : Icons.search_off_rounded,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              noRulesAtAll ? 'No Category Rules Yet' : 'No Rules Found',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              noRulesAtAll
                  ? 'Add your first keyword rule or let SmartPesa learn automatically when you save transactions!'
                  : 'Try searching for another keyword or change your filter options.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (noRulesAtAll) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => _showAddEditRuleSheet(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add Rule'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // ACTIONS
  // ──────────────────────────────────────────────────

  Future<void> _runAutoCategorizePast() async {
    setState(() => _isScanningPast = true);
    final service = ref.read(autoCategoryServiceProvider);
    try {
      final count = await service.autoCategorizePastTransactions();
      if (mounted) {
        showAppSnackBar(
          context,
          count > 0
              ? '⚡ Success! Auto-categorized $count past transaction(s).'
              : 'All past transactions are already categorized!',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Error categorizing transactions: $e',
            error: true);
      }
    } finally {
      if (mounted) setState(() => _isScanningPast = false);
    }
  }

  Future<void> _cleanDuplicates() async {
    final db = ref.read(databaseProvider);
    final count = await db.cleanDuplicateCategoryRules();
    if (mounted) {
      showAppSnackBar(
        context,
        count > 0
            ? 'Cleaned $count duplicate rule(s).'
            : 'No duplicates found. Your rules are clean!',
      );
    }
  }

  Future<void> _deleteRule(CategoryRule rule) async {
    final db = ref.read(databaseProvider);
    await db.deleteCategoryRule(rule.id);
    if (mounted) {
      showAppSnackBar(context, 'Deleted rule "${rule.keyword}"');
    }
  }

  // ──────────────────────────────────────────────────
  // ADD / EDIT RULE SHEET
  // ──────────────────────────────────────────────────

  void _showAddEditRuleSheet(
    BuildContext context, {
    CategoryRule? existingRule,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _RuleSheet(existingRule: existingRule),
    );
  }
}

class _RuleSheet extends ConsumerStatefulWidget {
  const _RuleSheet({this.existingRule});
  final CategoryRule? existingRule;

  @override
  ConsumerState<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends ConsumerState<_RuleSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _keywordController;
  String? _selectedCategoryName;
  bool _isExactMatch = false;
  int _priority = 50;

  @override
  void initState() {
    super.initState();
    _keywordController = TextEditingController(
      text: widget.existingRule?.keyword ?? '',
    );
    _selectedCategoryName = widget.existingRule?.categoryName;
    _isExactMatch = widget.existingRule?.isExactMatch ?? false;
    _priority = widget.existingRule?.priority ?? 50;
  }

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.existingRule == null ? 'Add Category Rule' : 'Edit Rule',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            // Keyword input
            TextFormField(
              controller: _keywordController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Keyword / Merchant Name (e.g. NAIVAS, UBER)',
                hintText: 'Enter text to match in counterparty or notes',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.key_rounded),
              ),
              validator: (val) =>
                  val == null || val.trim().isEmpty ? 'Enter keyword' : null,
            ),
            const SizedBox(height: 16),
            // Category Dropdown
            categoriesAsync.when(
              data: (categories) {
                if (categories.isEmpty) return const Text('No categories available');
                _selectedCategoryName ??= categories.first.name;

                return DropdownButtonFormField<String>(
                  initialValue: _selectedCategoryName,
                  decoration: InputDecoration(
                    labelText: 'Assign to Category',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: const Icon(Icons.folder_special_rounded),
                  ),
                  items: categories.map((cat) {
                    return DropdownMenuItem(
                      value: cat.name,
                      child: Row(
                        children: [
                          Icon(
                            getCategoryIcon(cat.icon),
                            size: 20,
                            color: cat.color != null
                                ? Color(cat.color!)
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Text(cat.name),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => _selectedCategoryName = val),
                  validator: (val) => val == null ? 'Select a category' : null,
                );
              },
              loading: () => const CircularProgressIndicator(),
              error: (_, _) => const Text('Error loading categories'),
            ),
            const SizedBox(height: 16),
            // Match Type Switch
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Exact Match Only'),
              subtitle: Text(
                _isExactMatch
                    ? 'Text must match keyword 100% (e.g. "SAFARICOM")'
                    : 'Matches any text containing keyword (e.g. "NAIVAS SUPERMARKET")',
                style: theme.textTheme.bodySmall,
              ),
              value: _isExactMatch,
              onChanged: (val) => setState(() => _isExactMatch = val),
            ),
            const SizedBox(height: 12),
            // Priority slider
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Rule Priority: $_priority',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _priority >= 70
                      ? 'High (Wins over others)'
                      : _priority >= 40
                          ? 'Normal'
                          : 'Low',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
            Slider(
              value: _priority.toDouble(),
              min: 0,
              max: 100,
              divisions: 20,
              label: _priority.toString(),
              onChanged: (val) => setState(() => _priority = val.round()),
            ),
            const SizedBox(height: 20),
            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saveRule,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Save Rule'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveRule() async {
    if (!_formKey.currentState!.validate() || _selectedCategoryName == null) {
      return;
    }

    final db = ref.read(databaseProvider);
    final keyword = _keywordController.text.trim().toUpperCase();

    if (widget.existingRule == null) {
      await db.insertCategoryRule(
        CategoryRulesCompanion.insert(
          keyword: keyword,
          categoryName: _selectedCategoryName!,
          isExactMatch: drift.Value(_isExactMatch),
          priority: drift.Value(_priority),
          isAutoLearned: const drift.Value(false),
        ),
      );
    } else {
      await db.updateCategoryRule(
        widget.existingRule!.copyWith(
          keyword: keyword,
          categoryName: _selectedCategoryName!,
          isExactMatch: _isExactMatch,
          priority: _priority,
          isAutoLearned: false, // Convert to manual rule on edit
        ),
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }
}
