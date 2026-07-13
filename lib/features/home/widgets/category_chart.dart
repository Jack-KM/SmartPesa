import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/home/providers/home_providers.dart';

/// A single renderable slice of the chart. Categories beyond
/// [_CategoryChartState._maxVisibleSlices] are aggregated into a single
/// "Others" slice so the pie and legend always stay in sync, regardless
/// of how many raw categories exist.
class _ChartSlice {
  const _ChartSlice(
    this.category,
    this.amount, {
    this.isOther = false,
    this.groupedCount = 1,
  });

  final String category;
  final double amount;
  final bool isOther;
  final int groupedCount;
}

class CategoryChart extends ConsumerStatefulWidget {
  const CategoryChart({super.key});

  @override
  ConsumerState<CategoryChart> createState() => _CategoryChartState();
}

class _CategoryChartState extends ConsumerState<CategoryChart>
    with TickerProviderStateMixin {
  // ── Tunables ──
  static const int _maxVisibleSlices = 4; // + 1 "Others" slot
  static const double _narrowLayoutBreakpoint = 340;
  static const double _chartMaxHeight = 240;
  static const double _minLabelPercentage = 6;

  late AnimationController _entranceController;
  late AnimationController _emptyIconController;

  late Animation<double> _chartGrow;
  late Animation<double> _centerFade;
  late Animation<double> _legendFade;
  late Animation<double> _emptyPulse;

  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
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

  // ──────────────────────────────────────────────────
  // DATA PREP — group long tails into "Others" so pie & legend always match
  // ──────────────────────────────────────────────────

  List<_ChartSlice> _prepareSlices(List<CategorySpending> raw) {
    final sorted = [...raw]..sort((a, b) => b.amount.compareTo(a.amount));

    if (sorted.length <= _maxVisibleSlices + 1) {
      return sorted.map((e) => _ChartSlice(e.category, e.amount)).toList();
    }

    final visible = sorted
        .take(_maxVisibleSlices)
        .map((e) => _ChartSlice(e.category, e.amount))
        .toList();

    final rest = sorted.skip(_maxVisibleSlices).toList();
    final othersAmount = rest.fold<double>(0, (s, e) => s + e.amount);

    visible.add(
      _ChartSlice(
        'Others',
        othersAmount,
        isOther: true,
        groupedCount: rest.length,
      ),
    );

    return visible;
  }

  @override
  Widget build(BuildContext context) {
    final rawSpending = ref.watch(categorySpendingProvider);
    final theme = Theme.of(context);

    if (rawSpending.isEmpty) return _buildEmptyState(theme);

    final slices = _prepareSlices(rawSpending);
    final total = rawSpending.fold<double>(0, (sum, item) => sum + item.amount);

    return RepaintBoundary(
      child: AnimatedBuilder(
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
                _buildHeader(theme, total),
                const SizedBox(height: 16),
                // ✅ Responsive: side-by-side on wide cards, stacked on
                // narrow ones. This is the single biggest fix for a chart
                // that "looks too small" — a fixed Row split always
                // starves the donut of space on narrow screens.
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow =
                        constraints.maxWidth < _narrowLayoutBreakpoint;

                    if (isNarrow) {
                      return Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: _buildDonutChart(slices, theme, total),
                          ),
                          const SizedBox(height: 16),
                          _buildLegend(slices, theme, total),
                        ],
                      );
                    }

                    return SizedBox(
                      height: _chartMaxHeight,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            flex: 5,
                            child: _buildDonutChart(slices, theme, total),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 4,
                            child: _buildLegend(slices, theme, total),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // HEADER
  // ──────────────────────────────────────────────────

  Widget _buildHeader(ThemeData theme, double total) {
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 0,
    );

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
  // DONUT CHART — radius is derived from real available space, not a
  // fixed pixel value, so it always fills its container correctly on
  // any screen size.
  // ──────────────────────────────────────────────────

  Widget _buildDonutChart(
    List<_ChartSlice> slices,
    ThemeData theme,
    double total,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawSide = math.min(constraints.maxWidth, constraints.maxHeight);
        final side = math.min(rawSide, _chartMaxHeight); // defensive clamp
        final maxOuterRadius = side / 2;
        final centerSpaceRadius = maxOuterRadius * 0.52;
        final growValue = _chartGrow.value;
        final ringThickness = (maxOuterRadius - centerSpaceRadius) * growValue;

        return Stack(
          alignment: Alignment.center,
          children: [
            PieChart(
              PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: centerSpaceRadius,
                startDegreeOffset: -90,
                pieTouchData: PieTouchData(touchCallback: _onChartTouch),
                sections: _buildSections(
                  slices,
                  theme,
                  total,
                  ringThickness,
                  growValue,
                ),
              ),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
            ),
            SizedBox(
              width: centerSpaceRadius * 1.6,
              child: _buildCenterLabel(theme, total, slices),
            ),
          ],
        );
      },
    );
  }

  void _onChartTouch(FlTouchEvent event, PieTouchResponse? response) {
    if (!mounted) return;

    // ✅ Only react to the completed tap, not both down & up — reacting
    // to both caused the selection to toggle on then immediately off.
    if (event is! FlTapUpEvent) return;

    final touchedIndex = response?.touchedSection?.touchedSectionIndex;

    setState(() {
      if (touchedIndex != null && touchedIndex >= 0) {
        _selectedIndex = _selectedIndex == touchedIndex ? null : touchedIndex;
      } else {
        _selectedIndex = null;
      }
    });
  }

  List<PieChartSectionData> _buildSections(
    List<_ChartSlice> slices,
    ThemeData theme,
    double total,
    double thickness,
    double growValue,
  ) {
    return slices.asMap().entries.map((entry) {
      final index = entry.key;
      final item = entry.value;
      final percentage = total > 0 ? (item.amount / total) * 100 : 0.0;
      final isSelected = _selectedIndex == index;
      final isAnySelected = _selectedIndex != null;

      final radius = isSelected ? thickness * 1.25 : thickness;
      final opacity = isAnySelected && !isSelected ? 0.35 : 1.0;
      final showTitle = growValue > 0.85 && percentage >= _minLabelPercentage;

      return PieChartSectionData(
        color: _sliceColor(index, item, theme).withValues(alpha: opacity),
        // Guard against a zero-value slice causing fl_chart render glitches.
        value: item.amount <= 0 ? 0.0001 : item.amount,
        title: showTitle ? '${percentage.toStringAsFixed(0)}%' : '',
        radius: radius,
        titleStyle: TextStyle(
          fontSize: isSelected ? 13 : 11,
          fontWeight: FontWeight.bold,
          color: Colors.white.withValues(alpha: opacity),
          shadows: const [Shadow(blurRadius: 2, color: Colors.black26)],
        ),
        titlePositionPercentageOffset: 0.62,
      );
    }).toList();
  }

  // ──────────────────────────────────────────────────
  // CENTER LABEL — now actually rendered (previously dead code), showing
  // the grand total or the currently selected slice.
  // ──────────────────────────────────────────────────

  Widget _buildCenterLabel(
    ThemeData theme,
    double total,
    List<_ChartSlice> slices,
  ) {
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 0,
    );
    final selected = _selectedIndex != null ? slices[_selectedIndex!] : null;

    return Opacity(
      opacity: _centerFade.value,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            selected != null ? selected.category : 'Total',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              fontSize: 10,
              letterSpacing: 0.4,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: FittedBox(
              key: ValueKey(_selectedIndex),
              fit: BoxFit.scaleDown,
              child: Text(
                currencyFormat.format(selected?.amount ?? total),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // LEGEND
  // ──────────────────────────────────────────────────

  Widget _buildLegend(List<_ChartSlice> slices, ThemeData theme, double total) {
    return Opacity(
      opacity: _legendFade.value,
      child: Transform.translate(
        offset: Offset(12 * (1 - _legendFade.value), 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in slices.asMap().entries)
              _buildLegendItem(theme, entry.key, entry.value, total),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(
    ThemeData theme,
    int index,
    _ChartSlice item,
    double total,
  ) {
    final color = _sliceColor(index, item, theme);
    final isSelected = _selectedIndex == index;
    final isAnySelected = _selectedIndex != null;
    final dimmed = isAnySelected && !isSelected;
    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 0,
    );
    final percentage = total > 0 ? (item.amount / total) * 100 : 0.0;
    final label = item.isOther
        ? '${item.category} (${item.groupedCount})'
        : item.category;

    return Semantics(
      button: true,
      label:
          '$label, ${currencyFormat.format(item.amount)}, ${percentage.toStringAsFixed(0)} percent',
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedIndex = isSelected ? null : index);
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
          margin: const EdgeInsets.symmetric(vertical: 1),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: isSelected ? 14 : 10,
                height: isSelected ? 14 : 10,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: dimmed ? 0.35 : 1.0),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: dimmed
                            ? theme.colorScheme.onSurface.withValues(
                                alpha: 0.35,
                              )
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
                                ? theme.colorScheme.onSurfaceVariant.withValues(
                                    alpha: 0.3,
                                  )
                                : theme.colorScheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '· ${percentage.toStringAsFixed(0)}%',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: dimmed
                                ? color.withValues(alpha: 0.3)
                                : color,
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
      ),
    );
  }

  // ──────────────────────────────────────────────────
  // COLORS
  // ──────────────────────────────────────────────────

  Color _sliceColor(int index, _ChartSlice item, ThemeData theme) {
    if (item.isOther) return theme.colorScheme.outlineVariant;

    final palette = [
      theme.colorScheme.primary,
      theme.colorScheme.tertiary,
      Colors.orange,
      Colors.purple,
      theme.colorScheme.secondary,
      Colors.teal,
    ];
    return palette[index % palette.length];
  }

  // ──────────────────────────────────────────────────
  // EMPTY STATE
  // ──────────────────────────────────────────────────

  Widget _buildEmptyState(ThemeData theme) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 240),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.1),
          ),
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: _emptyIconController,
            builder: (context, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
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
                      color: theme.colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
                      height: 1.5,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
