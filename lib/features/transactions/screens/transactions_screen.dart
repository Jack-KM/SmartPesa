import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_filters_provider.dart';
import 'package:smartpesa/features/transactions/providers/filtered_transactions_provider.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/transactions/screens/add_transaction_screen.dart';
import 'package:smartpesa/features/transactions/screens/transaction_detail_screen.dart';
import 'package:smartpesa/features/transactions/widgets/month_picker.dart';
import 'package:smartpesa/features/transactions/widgets/transaction_filters_sheet.dart';
import 'package:smartpesa/core/utils/category_icons.dart';
import 'package:smartpesa/core/utils/snackbar.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // ── Multi-select state ──
  final Set<int> _selected = {};
  bool _selectionMode = false;

  // ── Dynamically measured height of the collapsible filter header.
  // Starts with a sensible guess and self-corrects after first layout,
  // so we never hardcode (and risk overflowing/under-filling) the
  // SliverAppBar's bottom area regardless of MonthPicker's real height.
  double _headerHeight = 176;

  void _handleHeaderSize(Size size) {
    if ((size.height - _headerHeight).abs() > 0.5) {
      setState(() => _headerHeight = size.height);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ── Selection helpers ──
  void _enterSelectionMode() {
    if (!_selectionMode) {
      HapticFeedback.mediumImpact();
      setState(() => _selectionMode = true);
    }
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
      if (_selected.isEmpty) _selectionMode = false;
    });
  }

  void _toggleSelectAll(List<DailyTransactionGroup> groups) {
    final allIds = groups
        .expand((g) => g.transactions)
        .map((t) => t.id)
        .toSet();
    setState(() {
      if (_selected.length == allIds.length && allIds.isNotEmpty) {
        _selected.clear();
        _selectionMode = false;
      } else {
        _selected
          ..clear()
          ..addAll(allIds);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selected.clear();
    });
  }

  Transaction? _transactionById(List<DailyTransactionGroup> groups, int id) {
    for (final g in groups) {
      for (final t in g.transactions) {
        if (t.id == id) return t;
      }
    }
    return null;
  }

  // ── Delete with undo (moves to Trash) ──
  Future<void> _trashTransaction(Transaction txn) async {
    final db = ref.read(databaseProvider);
    await db.trashTransaction(txn.id);
    if (!mounted) return;
    showAppSnackBar(
      context,
      'Transaction moved to Trash',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => db.restoreTransaction(txn.id),
      ),
    );
  }

  Future<void> _confirmBulkTrash(List<DailyTransactionGroup> groups) async {
    final count = _selected.length;
    if (count == 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          'Move $count transaction${count == 1 ? '' : 's'} to Trash?',
        ),
        content: const Text(
          'They will be permanently deleted after 3 days unless restored '
          'from Trash before then.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );

    if (confirmed == true) await _bulkTrash(groups);
  }

  Future<void> _bulkTrash(List<DailyTransactionGroup> groups) async {
    final db = ref.read(databaseProvider);
    final deleted = [
      for (final id in _selected) _transactionById(groups, id),
    ].whereType<Transaction>().toList();

    await Future.wait(deleted.map((t) => db.trashTransaction(t.id)));

    if (!mounted) return;
    final count = deleted.length;
    showAppSnackBar(
      context,
      '$count transaction(s) moved to Trash',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () =>
            Future.wait(deleted.map((t) => db.restoreTransaction(t.id))),
      ),
    );
    _exitSelectionMode();
  }

  // ── Bulk change category ──
  Future<void> _bulkChangeCategory(
    List<DailyTransactionGroup> groups,
    List<Category> categories,
  ) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _CategoryPickerDialog(categories: categories),
    );
    if (picked == null || !mounted) return;

    final db = ref.read(databaseProvider);
    final targets = [
      for (final id in _selected) _transactionById(groups, id),
    ].whereType<Transaction>().toList();

    await Future.wait(
      targets.map((t) => db.updateTransaction(t.copyWith(category: picked))),
    );

    if (!mounted) return;
    showAppSnackBar(context, 'Moved ${targets.length} to "$picked"');
    _exitSelectionMode();
  }

  // ── Swipe confirm ──
  Future<bool> _confirmDismiss(
    DismissDirection direction,
    Transaction txn,
  ) async {
    if (direction == DismissDirection.startToEnd) {
      if (mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TransactionDetailScreen(transactionId: txn.id),
          ),
        );
      }
      return false;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Move to Trash?'),
        content: const Text(
          'This transaction will be moved to Trash and permanently '
          'deleted after 3 days.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;

    await _trashTransaction(txn);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final groupedTransactions = ref.watch(groupedTransactionsProvider);
    final filters = ref.watch(transactionFiltersProvider);
    final categoriesAsync = ref.watch(categoriesProvider);

    return PopScope(
      canPop: !_selectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionMode) _exitSelectionMode();
      },
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: () async => ref.invalidate(groupedTransactionsProvider),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (_selectionMode)
                _buildSelectionAppBar(context, groupedTransactions)
              else
                _buildMainAppBar(context, filters),

              ...categoriesAsync.when(
                data: (categories) {
                  final categoryMap = {for (var c in categories) c.name: c};

                  if (groupedTransactions.isEmpty) {
                    return [
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _buildEmptyState(context, filters),
                      ),
                    ];
                  }

                  return [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      sliver: SliverList.builder(
                        itemCount: groupedTransactions.length,
                        itemBuilder: (context, index) => _buildDateGroup(
                          context,
                          groupedTransactions[index],
                          categoryMap,
                        ),
                      ),
                    ),
                  ];
                },
                loading: () => [
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
                error: (error, _) => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildErrorState(context, error),
                  ),
                ],
              ),
            ],
          ),
        ),
        floatingActionButton: _selectionMode ? null : _buildFABs(context),
      ),
    );
  }

  // ── Main collapsible app bar (title + search + month + chips + summary) ──
  Widget _buildMainAppBar(BuildContext context, TransactionFilters filters) {
    return SliverAppBar(
      pinned: true,
      floating: true,
      snap: true,
      title: const Text('Transactions'),
      leading: IconButton(
        icon: const Icon(Icons.menu),
        tooltip: 'Menu',
        onPressed: () {
          // Use the original context from build(), not the SliverAppBar's context
          // which doesn't have access to the Scaffold from MainScaffold
          Scaffold.of(context).openDrawer();
        },
      ),
      actions: [
        Badge(
          isLabelVisible: filters.hasActiveFilters,
          padding: EdgeInsets.zero,
          alignment: Alignment.topRight,
          child: IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: 'Filters',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                builder: (_) => const TransactionFiltersSheet(),
              );
            },
          ),
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(_headerHeight),
        child: _MeasureSize(
          onChange: _handleHeaderSize,
          child: _buildHeaderContent(context, filters),
        ),
      ),
    );
  }

  Widget _buildHeaderContent(BuildContext context, TransactionFilters filters) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search transactions...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          ref
                              .read(transactionFiltersProvider.notifier)
                              .updateSearchText('');
                          setState(() {});
                        },
                      )
                    : null,
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onChanged: (value) {
                ref
                    .read(transactionFiltersProvider.notifier)
                    .updateSearchText(value);
                setState(() {});
              },
            ),
          ),
          const MonthPicker(),
          const SizedBox(height: 4),
          _buildFilterChips(context, filters),
          _buildCompactSummary(),
          const SizedBox(height: 6),
          const Divider(height: 1),
        ],
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context, TransactionFilters filters) {
    final notifier = ref.read(transactionFiltersProvider.notifier);
    final isIncome = filters.transactionTypes.contains('income');
    final isExpense = filters.transactionTypes.contains('expense');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            visualDensity: VisualDensity.compact,
            label: const Text('All'),
            selected: filters.transactionTypes.isEmpty,
            onSelected: (_) => notifier.setTransactionTypes({}),
          ),
          ChoiceChip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Icons.arrow_downward, size: 14),
            label: const Text('Income'),
            selected: isIncome,
            onSelected: (_) => notifier.toggleTransactionType('income'),
          ),
          ChoiceChip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Icons.arrow_upward, size: 14),
            label: const Text('Expense'),
            selected: isExpense,
            onSelected: (_) => notifier.toggleTransactionType('expense'),
          ),
        ],
      ),
    );
  }

  // ── Compact single-line month summary ──
  Widget _buildCompactSummary() {
    final groups = ref.watch(groupedTransactionsProvider);
    if (groups.isEmpty) return const SizedBox.shrink();

    double income = 0;
    double expense = 0;
    for (final g in groups) {
      for (final t in g.transactions) {
        if (t.type == 'income') {
          income += t.amount;
        } else {
          expense += t.amount + t.fee;
        }
      }
    }
    final net = income - expense;
    final theme = Theme.of(context);
    final fmt = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          _InlineStat(
            icon: Icons.arrow_downward,
            color: Colors.green,
            value: fmt.format(income),
          ),
          const SizedBox(width: 14),
          _InlineStat(
            icon: Icons.arrow_upward,
            color: Colors.red,
            value: fmt.format(expense),
          ),
          const Spacer(),
          Text(
            'Net ${fmt.format(net)}',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: net >= 0 ? Colors.green : Colors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectionAppBar(
    BuildContext context,
    List<DailyTransactionGroup> groups,
  ) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final total = groups.expand((g) => g.transactions).length;
    final allSelected = total > 0 && _selected.length == total;

    return SliverAppBar(
      pinned: true,
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: 'Cancel',
        onPressed: _exitSelectionMode,
      ),
      title: Text('${_selected.length} selected'),
      actions: [
        IconButton(
          icon: Icon(allSelected ? Icons.deselect : Icons.select_all),
          tooltip: allSelected ? 'Deselect all' : 'Select all',
          onPressed: () => _toggleSelectAll(groups),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: 'Move to Trash',
          onPressed: _selected.isEmpty ? null : () => _confirmBulkTrash(groups),
        ),
        IconButton(
          icon: const Icon(Icons.category_outlined),
          tooltip: 'Change category',
          onPressed: _selected.isEmpty
              ? null
              : () {
                  categoriesAsync.whenData((categories) {
                    _bulkChangeCategory(groups, categories);
                  });
                },
        ),
      ],
    );
  }

  Widget _buildDateGroup(
    BuildContext context,
    DailyTransactionGroup group,
    Map<String, Category> categoryMap,
  ) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );
    final dateFormat = DateFormat('EEEE, d MMMM');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                dateFormat.format(group.date),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                currencyFormat.format(group.netAmount),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: group.netAmount >= 0 ? Colors.green : Colors.red,
                ),
              ),
            ],
          ),
        ),
        ...group.transactions.map((txn) {
          final category = categoryMap[txn.category];
          final categoryIcon = category?.icon ?? 'more_horiz';
          final categoryColor = category?.color != null
              ? Color(category!.color!)
              : null;
          return _buildTransactionRow(
            context,
            txn,
            categoryIcon,
            categoryColor,
          );
        }),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildTransactionRow(
    BuildContext context,
    Transaction transaction,
    String categoryIcon,
    Color? categoryColor,
  ) {
    final theme = Theme.of(context);
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );

    final isSelected = _selected.contains(transaction.id);
    final totalAmount = transaction.amount + transaction.fee;
    final isIncome = transaction.type == 'income';

    final amountColor = isIncome ? Colors.green : Colors.red;
    final arrowIcon = isIncome ? Icons.arrow_downward : Icons.arrow_upward;

    final avatarColor = categoryColor ?? theme.colorScheme.primaryContainer;
    final avatarIconColor = categoryColor != null
        ? (ThemeData.estimateBrightnessForColor(avatarColor) == Brightness.dark
              ? Colors.white
              : Colors.black)
        : theme.colorScheme.onPrimaryContainer;

    final content = Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (_selectionMode) {
            _toggleSelection(transaction.id);
          } else {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    TransactionDetailScreen(transactionId: transaction.id),
              ),
            );
          }
        },
        onLongPress: () {
          _enterSelectionMode();
          _toggleSelection(transaction.id);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Row(
            children: [
              if (_selectionMode) ...[
                Icon(
                  isSelected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: isSelected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outline,
                ),
                const SizedBox(width: 12),
              ],
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: avatarColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  getCategoryIcon(categoryIcon),
                  color: avatarIconColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            transaction.header.isNotEmpty
                                ? transaction.header
                                : transaction.category,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if ((transaction.note ?? '').contains('[AutoCapture]')) ...[
                          const SizedBox(width: 4),
                          Tooltip(
                            message: 'Auto-captured from notification',
                            child: Icon(
                              Icons.flash_on_rounded,
                              size: 14,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        transaction.category,
                        if (transaction.description != null &&
                            transaction.description!.isNotEmpty)
                          transaction.description!,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(arrowIcon, size: 16, color: amountColor),
                  const SizedBox(width: 4),
                  Text(
                    currencyFormat.format(totalAmount),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: amountColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (_selectionMode) {
      return content;
    }

    return Dismissible(
      key: ValueKey(transaction.id),
      direction: DismissDirection.horizontal,
      confirmDismiss: (direction) => _confirmDismiss(direction, transaction),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 24),
        decoration: BoxDecoration(
          color: Colors.green,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.edit, color: Colors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: content,
    );
  }

  Widget _buildEmptyState(BuildContext context, TransactionFilters filters) {
    final theme = Theme.of(context);

    String message;
    String subtitle;

    if (filters.searchText.isNotEmpty) {
      message = 'No results found';
      subtitle = 'Try a different search term';
    } else if (filters.hasActiveFilters) {
      message = 'No matching transactions';
      subtitle = 'Try adjusting your filters';
    } else if (filters.selectedMonth != null) {
      final monthFormat = DateFormat('MMMM yyyy');
      message =
          'No transactions in ${monthFormat.format(filters.selectedMonth!)}';
      subtitle = 'Add a transaction to get started';
    } else {
      message = 'No transactions yet';
      subtitle = 'Add a transaction to get started';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant.withValues(
                  alpha: 0.7,
                ),
              ),
            ),
            if (filters.hasActiveFilters || filters.searchText.isNotEmpty) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  _searchController.clear();
                  ref.read(transactionFiltersProvider.notifier).clearFilters();
                  ref
                      .read(transactionFiltersProvider.notifier)
                      .updateSearchText('');
                  setState(() {});
                },
                icon: const Icon(Icons.filter_alt_off),
                label: const Text('Clear filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, Object error) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text('Something went wrong', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => ref.invalidate(categoriesProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  // ── FABs: Add is the primary, icon-only, default (larger) size.
  // Paste is secondary, icon-only, small size. ──
  Widget _buildFABs(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        FloatingActionButton.small(
          heroTag: 'transactions_paste_mpesa',
          tooltip: 'Paste M-Pesa message',
          backgroundColor: const Color(0xFF1D9E75),
          foregroundColor: Colors.white,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const AddTransactionScreen(autoPaste: true),
              ),
            );
          },
          child: const Icon(Icons.content_paste),
        ),
        const SizedBox(height: 16),
        FloatingActionButton(
          heroTag: 'transactions_add_transaction',
          tooltip: 'Add transaction',
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: theme.colorScheme.onPrimary,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AddTransactionScreen()),
            );
          },
          child: const Icon(Icons.add, size: 28),
        ),
      ],
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat({
    required this.icon,
    required this.color,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          value,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CategoryPickerDialog extends StatefulWidget {
  const _CategoryPickerDialog({required this.categories});

  final List<Category> categories;

  @override
  State<_CategoryPickerDialog> createState() => _CategoryPickerDialogState();
}

class _CategoryPickerDialogState extends State<_CategoryPickerDialog> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = widget.categories
        .where((c) => c.name.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return AlertDialog(
      title: const Text('Move to category'),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search categories...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'No categories found',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final c = filtered[index];
                        final color = c.color != null ? Color(c.color!) : null;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                color ?? theme.colorScheme.primaryContainer,
                            child: Icon(
                              getCategoryIcon(c.icon),
                              color: color != null
                                  ? (ThemeData.estimateBrightnessForColor(
                                              color,
                                            ) ==
                                            Brightness.dark
                                        ? Colors.white
                                        : Colors.black)
                                  : theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                          title: Text(c.name),
                          onTap: () => Navigator.of(context).pop(c.name),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Measures the rendered [Size] of [child] after layout and reports it via
/// [onChange]. Used to size a [SliverAppBar.bottom]'s [PreferredSize]
/// dynamically instead of hardcoding a fragile fixed height.
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onChange, required Widget child})
    : super(child: child);

  final ValueChanged<Size> onChange;

  @override
  _MeasureSizeRenderObject createRenderObject(BuildContext context) =>
      _MeasureSizeRenderObject(onChange);
}

class _MeasureSizeRenderObject extends RenderProxyBox {
  _MeasureSizeRenderObject(this.onChange);

  final ValueChanged<Size> onChange;
  Size? _oldSize;

  @override
  void performLayout() {
    super.performLayout();
    final newSize = child?.size;
    if (newSize != null && newSize != _oldSize) {
      _oldSize = newSize;
      WidgetsBinding.instance.addPostFrameCallback((_) => onChange(newSize));
    }
  }
}
