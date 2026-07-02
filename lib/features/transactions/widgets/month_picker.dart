import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/transactions/providers/transaction_filters_provider.dart';

class MonthPicker extends ConsumerWidget {
  const MonthPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(transactionFiltersProvider);
    final theme = Theme.of(context);

    // Generate list of months (past 12 months + current month)
    final now = DateTime.now();
    final months = List.generate(13, (index) {
      return DateTime(now.year, now.month - index);
    });

    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: months.length + 1, // +1 for "All" chip
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          // First chip is "All"
          if (index == 0) {
            final isSelected = filters.selectedMonth == null;
            return FilterChip(
              label: const Text('All'),
              selected: isSelected,
              onSelected: (_) {
                ref.read(transactionFiltersProvider.notifier).showAllMonths();
              },
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              selectedColor: theme.colorScheme.primaryContainer,
              labelStyle: TextStyle(
                color: isSelected
                    ? theme.colorScheme.onPrimaryContainer
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            );
          }

          // Subsequent chips are months
          final month = months[index - 1];
          final isSelected = filters.selectedMonth != null &&
              month.year == filters.selectedMonth!.year &&
              month.month == filters.selectedMonth!.month;

          return _buildMonthChip(context, theme, month, isSelected, ref);
        },
      ),
    );
  }

  Widget _buildMonthChip(
    BuildContext context,
    ThemeData theme,
    DateTime month,
    bool isSelected,
    WidgetRef ref,
  ) {
    // Show only month name for current year, include year for other years
    final now = DateTime.now();
    final isCurrentYear = month.year == now.year;
    final monthFormat = isCurrentYear ? DateFormat('MMM') : DateFormat('MMM yyyy');

    return FilterChip(
      label: Text(monthFormat.format(month)),
      selected: isSelected,
      onSelected: (_) {
        ref.read(transactionFiltersProvider.notifier).setMonth(month);
      },
      backgroundColor: theme.colorScheme.surfaceContainerHighest,
      selectedColor: theme.colorScheme.primaryContainer,
      labelStyle: TextStyle(
        color: isSelected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
    );
  }
}
