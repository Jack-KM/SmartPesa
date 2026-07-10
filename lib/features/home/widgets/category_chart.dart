import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/home/providers/home_providers.dart';

class CategoryChart extends ConsumerStatefulWidget {
  const CategoryChart({super.key});

  @override
  ConsumerState<CategoryChart> createState() => _CategoryChartState();
}

class _CategoryChartState extends ConsumerState<CategoryChart>
    with TickerProviderStateMixin {
  // Animation controllers
  late AnimationController _entranceController;
  late AnimationController _emptyIconController;

  // Entrance animations
  late Animation<double> _chartGrow;
  late Animation<double> _centerFade;
  late Animation<double> _legendFade;

  // Empty state icon pulse
  late Animation<double> _emptyPulse;

  // Selected section index (null = none selected)
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    // ── Entrance: chart grows in ──
    _entranceController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );

    _chartGrow = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOutCubic),
    );

    _centerFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.4, 0.8, curve: Curves.easeOut),
    );

    _legendFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.3, 1.0, curve: Curves.easeOut),
    );

    // ── Empty state icon pulse ──
    _emptyIconController = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    )..repeat(reverse: true);

    _emptyPulse = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _emptyIconController, curve: Curves.easeInOut),
    );

    _entranceController.forward();
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _emptyIconController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categorySpending = ref.watch(categorySpendingProvider);
    final theme = Theme.of(context);

    if (categorySpending.isEmpty) {
      return _buildEmptyState(theme);
    }

    final total =
        categorySpending.fold<double>(0, (sum, item) => sum + item.amount);

    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, child) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title row
              _buildHeader(theme, total),
              const SizedBox(height: 16),
              // Chart + legend
              SizedBox(
                height: 220,
                child: Row(
                  children: [
                    // Donut chart
                    Expanded(
                      flex: 3,
                      child: _buildDonutChart(categorySpending, theme, total),
                    ),
                    const SizedBox(width: 16),
                    // Legend
                    Expanded(
                      flex: 2,
                      child: _buildLegend(categorySpending, theme),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────
  // HEADER
  // ──────────────────────────────────────────────────

  Widget _buildHeader(ThemeData theme, double total) {
    final currencyFormat =
        NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Spending by Category',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          currencyFormat.format(total),
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.secondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  // ──────────────────────────────────────────────────
  // DONUT CHART
  // ──────────────────────────────────────────────────

  Widget _buildDonutChart(
    List<CategorySpending> spending,
    ThemeData theme,
    double total,
  ) {
    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, child) {
        return PieChart(
          PieChartData(
            sectionsSpace: 2,
            centerSpaceRadius: 0,
            startDegreeOffset: -90,
            pieTouchData: PieTouchData(
              touchCallback: _onChartTouch,
            ),
            sections: _buildSections(spending, theme, total),
          ),
          // ✅ Fixed: use `duration` and `curve` instead of deprecated params
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      },
    );
  }

  void _onChartTouch(FlTouchEvent event, PieTouchResponse? response) {
    if (!mounted) return;

    // Only respond to taps, not scrolls
    if (event is FlTapUpEvent || event is FlTapDownEvent) {
      final touchedIndex =
          response?.touchedSection?.touchedSectionIndex;

      setState(() {
        if (touchedIndex != null && touchedIndex >= 0) {
          _selectedIndex =
              _selectedIndex == touchedIndex ? null : touchedIndex;
        } else {
          _selectedIndex = null;
        }
      });
    }
  }

  List<PieChartSectionData> _buildSections(
    List<CategorySpending> spending,
    ThemeData theme,
    double total,
  ) {
    final growValue = _chartGrow.value;

    return spending.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;
      final percentage = (item.amount / total) * 100;
      final isSelected = _selectedIndex == index;
      final isAnySelected = _selectedIndex != null;

      // Animate radius growing in
      final baseRadius = 38.0 * growValue;
      final radius = isSelected ? baseRadius + 6 : baseRadius;

      // Dim unselected sections when one is selected
      final opacity = isAnySelected && !isSelected ? 0.4 : 1.0;

      // Only show percentage text when grown enough and section is big enough
      final showTitle = growValue > 0.8 && percentage >= 5;

      return PieChartSectionData(
        // ✅ Fixed: withOpacity → withValues(alpha:)
        color: _getColorForIndex(index, theme).withValues(alpha: opacity),
        value: item.amount,
        title: showTitle ? '${percentage.toStringAsFixed(0)}%' : '',
        radius: radius,
        titleStyle: TextStyle(
          fontSize: isSelected ? 13 : 11,
          fontWeight: FontWeight.bold,
          // ✅ Fixed: withOpacity → withValues(alpha:)
          color: Colors.white.withValues(alpha: opacity),
          shadows: const [
            Shadow(blurRadius: 2, color: Colors.black26),
          ],
        ),
        badgeWidget: isSelected ? _buildSectionBadge(item, theme) : null,
        titlePositionPercentageOffset: 0.55,
      );
    }).toList();
  }

  Widget _buildSectionBadge(CategorySpending item, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            // ✅ Fixed: withOpacity → withValues(alpha:)
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        item.category,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // CENTER LABEL (total or selected category)
  // ──────────────────────────────────────────────────

  Widget _buildCenterLabel(ThemeData theme, double total) {
    final currencyFormat =
        NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, child) {
        return Opacity(
          opacity: _centerFade.value,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _selectedIndex != null ? 'Selected' : 'Total',
                style: theme.textTheme.bodySmall?.copyWith(
                  // ✅ Fixed: withOpacity → withValues(alpha:)
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                  fontSize: 10,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  _selectedIndex != null
                      ? currencyFormat.format(
                          ref
                              .read(categorySpendingProvider)[_selectedIndex!]
                              .amount,
                        )
                      : currencyFormat.format(total),
                  key: ValueKey(_selectedIndex),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ──────────────────────────────────────────────────
  // LEGEND
  // ──────────────────────────────────────────────────

  Widget _buildLegend(List<CategorySpending> spending, ThemeData theme) {
    return AnimatedBuilder(
      animation: _entranceController,
      builder: (context, child) {
        return Opacity(
          opacity: _legendFade.value,
          child: Transform.translate(
            offset: Offset(12 * (1 - _legendFade.value), 0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: spending
                  .take(5)
                  .toList()
                  .asMap()
                  .entries
                  .map(
                    (entry) => _buildLegendItem(
                      theme,
                      entry.key,
                      entry.value,
                      spending,
                    ),
                  )
                  .toList(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLegendItem(
    ThemeData theme,
    int index,
    CategorySpending item,
    List<CategorySpending> allSpending,
  ) {
    final color = _getColorForIndex(index, theme);
    final isSelected = _selectedIndex == index;
    final isAnySelected = _selectedIndex != null;
    final dimmed = isAnySelected && !isSelected;
    final currencyFormat =
        NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);
    final total = allSpending.fold<double>(0, (sum, e) => sum + e.amount);
    final percentage = total > 0 ? (item.amount / total) * 100 : 0.0;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedIndex = isSelected ? null : index;
        });
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
        margin: const EdgeInsets.symmetric(vertical: 1),
        decoration: BoxDecoration(
          // ✅ Fixed: withOpacity → withValues(alpha:)
          color: isSelected ? color.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            // Color indicator
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: isSelected ? 14 : 10,
              height: isSelected ? 14 : 10,
              decoration: BoxDecoration(
                // ✅ Fixed: withOpacity → withValues(alpha:)
                color: color.withValues(alpha: dimmed ? 0.35 : 1.0),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            // Category info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.category,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: dimmed
                          // ✅ Fixed: withOpacity → withValues(alpha:)
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.35)
                          : theme.colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Row(
                    children: [
                      Text(
                        currencyFormat.format(item.amount),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: dimmed
                              ? theme.colorScheme.onSurfaceVariant
                                  // ✅ Fixed: withOpacity → withValues(alpha:)
                                  .withValues(alpha: 0.3)
                              : theme.colorScheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '· ${percentage.toStringAsFixed(0)}%',
                        style: theme.textTheme.bodySmall?.copyWith(
                          // ✅ Fixed: withOpacity → withValues(alpha:)
                          color: dimmed ? color.withValues(alpha: 0.3) : color,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // COLORS
  // ──────────────────────────────────────────────────

  Color _getColorForIndex(int index, ThemeData theme) {
    final colors = [
      theme.colorScheme.primary,
      theme.colorScheme.secondary,
      theme.colorScheme.tertiary,
      theme.colorScheme.error,
      theme.colorScheme.primaryContainer,
    ];
    return colors[index % colors.length];
  }

  // ──────────────────────────────────────────────────
  // EMPTY STATE
  // ──────────────────────────────────────────────────

  Widget _buildEmptyState(ThemeData theme) {
    return Container(
      height: 280,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          // ✅ Fixed: withOpacity → withValues(alpha:)
          color: theme.colorScheme.outline.withValues(alpha: 0.1),
        ),
      ),
      child: Center(
        child: AnimatedBuilder(
          animation: _emptyIconController,
          builder: (context, child) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.scale(
                  scale: 0.9 + (0.1 * _emptyPulse.value),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.06 * _emptyPulse.value,
                      ),
                    ),
                    child: Icon(
                      Icons.donut_large_rounded,
                      size: 36,
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.3 + (0.2 * _emptyPulse.value),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'No spending data yet',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add transactions to see your\nspending breakdown',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    // ✅ Fixed: withOpacity → withValues(alpha:)
                    color:
                        theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                    height: 1.5,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
