import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/core/utils/snackbar.dart';
import 'package:smartpesa/features/settings/widgets/icon_picker_sheet.dart';
import 'package:smartpesa/features/settings/screens/auto_category_rules_screen.dart';

// ──────────────────────────────────────────────────
// COLOR PALETTE — curated colors that look great
// in both light and dark modes
// ──────────────────────────────────────────────────

class CategoryColors {
  static const List<Color> palette = [
    // Reds
    Color(0xFFE53935),
    Color(0xFFD81B60),
    Color(0xFFFF5252),
    // Oranges
    Color(0xFFFB8C00),
    Color(0xFFFF6D00),
    Color(0xFFFF9100),
    // Yellows
    Color(0xFFFDD835),
    Color(0xFFFFAB00),
    Color(0xFFF9A825),
    // Greens
    Color(0xFF43A047),
    Color(0xFF2E7D32),
    Color(0xFF00C853),
    // Teals
    Color(0xFF00897B),
    Color(0xFF00BFA5),
    Color(0xFF1DE9B6),
    // Blues
    Color(0xFF1E88E5),
    Color(0xFF0D47A1),
    Color(0xFF2979FF),
    // Purples
    Color(0xFF8E24AA),
    Color(0xFF6A1B9A),
    Color(0xFFAA00FF),
    // Pinks
    Color(0xFFE91E63),
    Color(0xFFC2185B),
    Color(0xFFFF4081),
    // Browns/Neutrals
    Color(0xFF6D4C41),
    Color(0xFF546E7A),
    Color(0xFF455A64),
    // Special
    Color(0xFF00BCD4),
    Color(0xFF3F51B5),
    Color(0xFF795548),
  ];

  /// Convert a Color to a storable int value
  static int toInt(Color color) => color.toARGB32();

  /// Convert a stored int back to a Color
  static Color fromInt(int value) => Color(value);

  /// Default colors by category type
  static Color defaultFor(String type) {
    return type == 'income' ? palette[10] : palette[0]; // green / red
  }
}

// ──────────────────────────────────────────────────
// MAIN SCREEN
// ──────────────────────────────────────────────────

class CategoriesManagementScreen extends ConsumerStatefulWidget {
  const CategoriesManagementScreen({super.key});

  @override
  ConsumerState<CategoriesManagementScreen> createState() =>
      _CategoriesManagementScreenState();
}

class _CategoriesManagementScreenState
    extends ConsumerState<CategoriesManagementScreen>
    with TickerProviderStateMixin {
  late AnimationController _listEntranceController;
  late AnimationController _fabController;

  // For staggered list entrance
  late Animation<double> _listFade;
  late Animation<double> _listSlide;

  // Search
  String _searchQuery = '';
  bool _isSearching = false;
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();

    _listEntranceController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );

    _listFade = CurvedAnimation(
      parent: _listEntranceController,
      curve: Curves.easeOut,
    );
    _listSlide = Tween<double>(begin: 20.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _listEntranceController,
        curve: Curves.easeOutCubic,
      ),
    );

    _fabController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _listEntranceController.forward();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _fabController.forward();
    });
  }

  @override
  void dispose() {
    _listEntranceController.dispose();
    _fabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: _buildAppBar(theme),
      body: SafeArea(
        child: categoriesAsync.when(
          data: (categories) => _buildBody(theme, categories),
          loading: () => _buildLoadingState(theme),
          error: (error, _) => _buildErrorState(theme, error),
        ),
      ),
      floatingActionButton: _buildFAB(theme),
    );
  }

  // ──────────────────────────────────────────────────
  // APP BAR
  // ──────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    return AppBar(
      title: _isSearching
          ? TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search categories...',
                border: InputBorder.none,
                hintStyle: TextStyle(fontWeight: FontWeight.w400),
              ),
              style: theme.textTheme.titleLarge,
              onChanged: (value) {
                setState(() => _searchQuery = value.toLowerCase());
              },
            )
          : const Text('Categories'),
      actions: [
        IconButton(
          icon: const Icon(Icons.auto_awesome_rounded),
          tooltip: 'Auto-Categories & Rules',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AutoCategoryRulesScreen()),
            );
          },
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _isSearching
              ? IconButton(
                  key: const ValueKey('close_search'),
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    setState(() {
                      _isSearching = false;
                      _searchQuery = '';
                      _searchController.clear();
                    });
                  },
                )
              : IconButton(
                  key: const ValueKey('open_search'),
                  icon: const Icon(Icons.search_rounded),
                  onPressed: () {
                    setState(() => _isSearching = true);
                  },
                ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────
  // BODY
  // ──────────────────────────────────────────────────

  Widget _buildBody(ThemeData theme, List<Category> categories) {
    final expenseCategories = categories
        .where((c) => c.type == 'expense')
        .where(
          (c) =>
              _searchQuery.isEmpty ||
              c.name.toLowerCase().contains(_searchQuery),
        )
        .toList();

    final incomeCategories = categories
        .where((c) => c.type == 'income')
        .where(
          (c) =>
              _searchQuery.isEmpty ||
              c.name.toLowerCase().contains(_searchQuery),
        )
        .toList();

    if (categories.isEmpty) {
      return _buildEmptyState(theme);
    }

    if (expenseCategories.isEmpty && incomeCategories.isEmpty) {
      return _buildNoResultsState(theme);
    }

    return AnimatedBuilder(
      animation: _listEntranceController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _listSlide.value),
          child: Opacity(
            opacity: _listFade.value,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              children: [
                // Summary strip
                _buildSummaryStrip(theme, categories),
                const SizedBox(height: 20),

                // Expense section
                if (expenseCategories.isNotEmpty) ...[
                  _buildSectionHeader(
                    theme,
                    title: 'Expenses',
                    count: expenseCategories.length,
                    icon: Icons.north_east_rounded,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(height: 10),
                  ...expenseCategories.asMap().entries.map(
                    (entry) =>
                        _buildCategoryTile(theme, entry.value, entry.key),
                  ),
                  const SizedBox(height: 24),
                ],

                // Income section
                if (incomeCategories.isNotEmpty) ...[
                  _buildSectionHeader(
                    theme,
                    title: 'Income',
                    count: incomeCategories.length,
                    icon: Icons.south_east_rounded,
                    color: const Color(0xFF43A047),
                  ),
                  const SizedBox(height: 10),
                  ...incomeCategories.asMap().entries.map(
                    (entry) => _buildCategoryTile(
                      theme,
                      entry.value,
                      entry.key + expenseCategories.length,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────
  // SUMMARY STRIP
  // ──────────────────────────────────────────────────

  Widget _buildSummaryStrip(ThemeData theme, List<Category> categories) {
    final expenseCount = categories.where((c) => c.type == 'expense').length;
    final incomeCount = categories.where((c) => c.type == 'income').length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          _buildSummaryChip(
            theme,
            label: 'Total',
            value: categories.length.toString(),
            color: theme.colorScheme.secondary,
          ),
          const Spacer(),
          _buildSummaryChip(
            theme,
            label: 'Expenses',
            value: expenseCount.toString(),
            color: theme.colorScheme.error,
          ),
          const SizedBox(width: 12),
          _buildSummaryChip(
            theme,
            label: 'Income',
            value: incomeCount.toString(),
            color: const Color(0xFF43A047),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryChip(
    ThemeData theme, {
    required String label,
    required String value,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          '$label ',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────
  // SECTION HEADER
  // ──────────────────────────────────────────────────

  Widget _buildSectionHeader(
    ThemeData theme, {
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count.toString(),
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // CATEGORY TILE (with swipe actions + stagger)
  // ──────────────────────────────────────────────────

  Widget _buildCategoryTile(ThemeData theme, Category category, int index) {
    // Stagger: each item delays slightly
    final staggerDelay = math.min(index * 50, 400);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 500 + staggerDelay),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Dismissible(
          key: ValueKey('cat_${category.id}'),
          direction: DismissDirection.endToStart,
          confirmDismiss: (direction) async {
            return await _confirmDeleteDialog(theme, category);
          },
          onDismissed: (_) => _deleteCategory(category.id, category.name),
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: theme.colorScheme.error.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.error,
                  size: 22,
                ),
                const SizedBox(height: 2),
                Text(
                  'Delete',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          child: _CategoryCard(
            category: category,
            onTap: () =>
                _showFormSheet(mode: CategoryFormMode.edit, category: category),
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // FAB
  // ──────────────────────────────────────────────────

  Widget _buildFAB(ThemeData theme) {
    return ScaleTransition(
      scale: CurvedAnimation(parent: _fabController, curve: Curves.elasticOut),
      child: FloatingActionButton.extended(
        onPressed: () => _showFormSheet(mode: CategoryFormMode.add),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Category'),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // STATES
  // ──────────────────────────────────────────────────

  Widget _buildLoadingState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: theme.colorScheme.secondary),
          const SizedBox(height: 16),
          Text(
            'Loading categories...',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(ThemeData theme, Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Something went wrong',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => ref.invalidate(categoriesProvider),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surfaceContainerHighest,
              ),
              child: Icon(
                Icons.category_outlined,
                size: 36,
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No categories yet',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Create your first category to start\ntracking your spending',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoResultsState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 48,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'No results for "$_searchQuery"',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // ACTIONS
  // ──────────────────────────────────────────────────

  void _showFormSheet({required CategoryFormMode mode, Category? category}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _CategoryFormSheet(ref: ref, mode: mode, category: category),
    );
  }

  Future<bool> _confirmDeleteDialog(ThemeData theme, Category category) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text('Delete Category'),
            content: Text(
              'Are you sure you want to delete "${category.name}"? '
              'This action cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _deleteCategory(int id, String name) async {
    final database = ref.read(databaseProvider);
    await database.deleteCategory(id);
    ref.invalidate(categoriesProvider);

    if (mounted) {
      showAppSnackBar(context, 'Deleted "$name"');
    }
  }
}

// ──────────────────────────────────────────────────
// CATEGORY CARD
// ──────────────────────────────────────────────────

class _CategoryCard extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;

  const _CategoryCard({required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categoryColor = _resolveColor(theme);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              // Icon with category color
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  getCategoryIcon(category.icon),
                  color: categoryColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),

              // Name + type label
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      category.type == 'income' ? 'Income' : 'Expense',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              // Color indicator
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: categoryColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: Icon(Icons.bolt_rounded, color: theme.colorScheme.primary, size: 20),
                tooltip: 'Manage Auto-Rules',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AutoCategoryRulesScreen(initialCategoryFilter: category.name)),
                  );
                },
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _resolveColor(ThemeData theme) {
    try {
      // Try reading the color field from the category
      // Adjust this based on your actual Category model
      final dynamic cat = category;
      if (cat.color != null) {
        return CategoryColors.fromInt(cat.color as int);
      }
    } catch (_) {}
    return CategoryColors.defaultFor(category.type);
  }
}

// ──────────────────────────────────────────────────
// FORM SHEET
// ──────────────────────────────────────────────────

enum CategoryFormMode { add, edit }

class _CategoryFormSheet extends StatefulWidget {
  final WidgetRef ref;
  final CategoryFormMode mode;
  final Category? category;

  const _CategoryFormSheet({
    required this.ref,
    required this.mode,
    this.category,
  });

  @override
  State<_CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends State<_CategoryFormSheet>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late String _selectedType;
  late String _selectedIcon;
  late Color _selectedColor;

  late AnimationController _entranceController;
  late AnimationController _colorPopController;
  late Animation<double> _sheetSlide;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.category?.name ?? '');
    _selectedType = widget.category?.type ?? 'expense';
    _selectedIcon = widget.category?.icon ?? 'more_horiz';
    _selectedColor = _resolveInitialColor();

    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _sheetSlide = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );

    _colorPopController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _entranceController.forward();
  }

  Color _resolveInitialColor() {
    try {
      final dynamic cat = widget.category;
      if (cat?.color != null) {
        return CategoryColors.fromInt(cat!.color as int);
      }
    } catch (_) {}
    return CategoryColors.defaultFor(_selectedType);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _entranceController.dispose();
    _colorPopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAdd = widget.mode == CategoryFormMode.add;

    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 40 * (1 - _sheetSlide.value)),
          child: Opacity(opacity: _sheetSlide.value, child: child),
        );
      },
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 12,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.2,
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Title
                  Text(
                    isAdd ? 'New Category' : 'Edit Category',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ── Name field ──
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Category Name',
                      hintText: 'e.g. Groceries, Salary...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      prefixIcon: const Icon(Icons.label_outline_rounded),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter a name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // ── Type selector ──
                  Text(
                    'TYPE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTypeSelector(theme),
                  const SizedBox(height: 20),

                  // ── Color picker ──
                  Text(
                    'COLOR',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildColorPicker(theme),
                  const SizedBox(height: 20),

                  // ── Icon picker ──
                  Text(
                    'ICON',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildIconSelector(theme),
                  const SizedBox(height: 28),

                  // ── Preview ──
                  _buildPreview(theme),
                  const SizedBox(height: 24),

                  // ── Actions ──
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: _selectedColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            isAdd ? 'Add Category' : 'Save Changes',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // TYPE SELECTOR
  // ──────────────────────────────────────────────────

  Widget _buildTypeSelector(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildTypeOption(
            theme,
            value: 'expense',
            label: 'Expense',
            icon: Icons.north_east_rounded,
          ),
          _buildTypeOption(
            theme,
            value: 'income',
            label: 'Income',
            icon: Icons.south_east_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildTypeOption(
    ThemeData theme, {
    required String value,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedType == value;
    final color = value == 'income'
        ? const Color(0xFF43A047)
        : theme.colorScheme.error;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedType = value;
            // Auto-switch color to match type if currently on default
            if (_selectedColor ==
                CategoryColors.defaultFor(
                  _selectedType == 'income' ? 'expense' : 'income',
                )) {
              _selectedColor = CategoryColors.defaultFor(value);
            }
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? color : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? color
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // COLOR PICKER
  // ──────────────────────────────────────────────────

  Widget _buildColorPicker(ThemeData theme) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: CategoryColors.palette.map((color) {
        final isSelected = _selectedColor.toARGB32() == color.toARGB32();
        return GestureDetector(
          onTap: () {
            setState(() => _selectedColor = color);
            _colorPopController.forward(from: 0.0);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            width: isSelected ? 40 : 36,
            height: isSelected ? 40 : 36,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: isSelected
                  ? Border.all(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                      width: 2.5,
                    )
                  : null,
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.4),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: isSelected
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                : null,
          ),
        );
      }).toList(),
    );
  }

  // ──────────────────────────────────────────────────
  // ICON SELECTOR
  // ──────────────────────────────────────────────────

  Widget _buildIconSelector(ThemeData theme) {
    return InkWell(
      onTap: () async {
        final selectedIcon = await showModalBottomSheet<String>(
          context: context,
          isScrollControlled: true,
          builder: (_) => IconPickerSheet(selectedIcon: _selectedIcon),
        );
        if (selectedIcon != null) {
          setState(() => _selectedIcon = selectedIcon);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _selectedColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                getCategoryIcon(_selectedIcon),
                color: _selectedColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tap to change icon',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _selectedIcon.replaceAll('_', ' ').toUpperCase(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // PREVIEW
  // ──────────────────────────────────────────────────

  Widget _buildPreview(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _selectedColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _selectedColor.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _selectedColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              getCategoryIcon(_selectedIcon),
              color: _selectedColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preview',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _nameController.text.trim().isEmpty
                      ? 'Category Name'
                      : _nameController.text.trim(),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: _selectedColor,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // SAVE
  // ──────────────────────────────────────────────────

  void _save() async {
    if (!_formKey.currentState!.validate()) return;

    final database = widget.ref.read(databaseProvider);

    try {
      if (widget.mode == CategoryFormMode.add) {
        await database.insertCategory(
          CategoriesCompanion.insert(
            name: _nameController.text.trim(),
            icon: _selectedIcon,
            type: _selectedType,
            // Store the color as int — add this field to your Drift table:
            // IntColumn get color => integer()();
            // Then use: color: drift.Value(CategoryColors.toInt(_selectedColor)),
          ),
        );
      } else {
        await database.updateCategory(
          widget.category!.copyWith(
            name: _nameController.text.trim(),
            icon: _selectedIcon,
            type: _selectedType,
            // color: CategoryColors.toInt(_selectedColor),
          ),
        );
      }

      widget.ref.invalidate(categoriesProvider);

      if (mounted) {
        Navigator.of(context).pop();
        showAppSnackBar(
          context,
          widget.mode == CategoryFormMode.add
              ? 'Category added'
              : 'Category updated',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Error: $e', error: true);
      }
    }
  }
}
