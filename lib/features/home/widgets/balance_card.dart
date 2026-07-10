import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartpesa/features/home/providers/home_providers.dart';
import 'dart:ui';

class BalanceCard extends ConsumerWidget {
  const BalanceCard({super.key});

  static const _accentGreen = Color(0xFF00E5A0);
  static const _accentGreenDim = Color(0xFF1D9E75);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(homeStatsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final currencyFormat = NumberFormat.currency(
      symbol: 'KES ',
      decimalDigits: 2,
    );
    final monthLabel = DateFormat('MMMM yyyy').format(DateTime.now());

    // Real "this month" metrics derived from HomeStats.
    final monthNet =
        stats.currentMonthIncome - stats.currentMonthExpense;
    final startOfMonthBalance = stats.totalBalance - monthNet;
    final monthChangePct = startOfMonthBalance.abs() < 0.01
        ? 0.0
        : (monthNet / startOfMonthBalance) * 100;

    final flowTotal =
        stats.currentMonthIncome + stats.currentMonthExpense;
    final incomeProgress = flowTotal > 0
        ? (stats.currentMonthIncome / flowTotal).clamp(0.0, 1.0)
        : 0.0;
    final expenseProgress = flowTotal > 0
        ? (stats.currentMonthExpense / flowTotal).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.65 : 0.12),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
          if (isDark)
            BoxShadow(
              color: _accentGreen.withValues(alpha: 0.08),
              blurRadius: 48,
              spreadRadius: 4,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Background
            Positioned.fill(child: _CardBackground(isDark: isDark)),

            // Glow Orbs
            Positioned.fill(
              child: _GlowOrbs(isDark: isDark, accentGreen: _accentGreen),
            ),

            // Subtle Grid
            Positioned.fill(
              child: CustomPaint(painter: _GridPainter(isDark: isDark)),
            ),

            // Content
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TopRow(
                    monthLabel: monthLabel,
                    isDark: isDark,
                    accentGreen: _accentGreen,
                    theme: theme,
                  ),
                  const SizedBox(height: 8),
                  _GlowDivider(isDark: isDark, accentGreen: _accentGreen),
                  const SizedBox(height: 20),

                  Text(
                    'TOTAL BALANCE',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isDark
                          ? _accentGreen.withValues(alpha: 0.75)
                          : _accentGreenDim.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.8,
                      fontSize: 10.5,
                    ),
                  ),
                  const SizedBox(height: 4),

                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      currencyFormat.format(stats.totalBalance),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0D2B1F),
                        letterSpacing: -1.6,
                        height: 1.05,
                        shadows: isDark
                            ? [
                                Shadow(
                                  color: _accentGreen.withValues(alpha: 0.35),
                                  blurRadius: 24,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),
                  _TrendChip(
                    isDark: isDark,
                    accentGreen: _accentGreen,
                    percent: monthChangePct,
                  ),
                  const SizedBox(height: 28),

                  Row(
                    children: [
                      Expanded(
                        child: _StatPill(
                          label: 'Income',
                          amount: stats.currentMonthIncome,
                          icon: Icons.south_west_rounded,
                          accentColor: const Color(0xFF00E5A0),
                          isDark: isDark,
                          progress: incomeProgress,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatPill(
                          label: 'Expenses',
                          amount: stats.currentMonthExpense,
                          icon: Icons.north_east_rounded,
                          accentColor: const Color(0xFFFF6B8A),
                          isDark: isDark,
                          progress: expenseProgress,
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
}

// ─────────────────────────────────────────────────────────────────────────────
// Supporting Widgets & Painters
// ─────────────────────────────────────────────────────────────────────────────

class _CardBackground extends StatelessWidget {
  final bool isDark;
  const _CardBackground({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0A0A0A),
                  Color(0xFF111111),
                  Color(0xFF0D0D0D),
                ],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFF0FAF5),
                  Color(0xFFE8F7F0),
                ],
              ),
      ),
    );
  }
}

class _GlowOrbs extends StatelessWidget {
  final bool isDark;
  final Color accentGreen;
  const _GlowOrbs({required this.isDark, required this.accentGreen});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -70,
          right: -50,
          child: Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accentGreen.withValues(alpha: isDark ? 0.14 : 0.18),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -40,
          left: -30,
          child: Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accentGreen.withValues(alpha: isDark ? 0.09 : 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopRow extends StatelessWidget {
  final String monthLabel;
  final bool isDark;
  final Color accentGreen;
  final ThemeData theme;

  const _TopRow({
    required this.monthLabel,
    required this.isDark,
    required this.accentGreen,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentGreen,
                boxShadow: [
                  BoxShadow(
                    color: accentGreen.withValues(alpha: 0.7),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'SmartPesa',
              style: theme.textTheme.titleSmall?.copyWith(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.6)
                    : const Color(0xFF2D6A52),
                fontWeight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        _GlassChip(label: monthLabel, isDark: isDark, accentGreen: accentGreen),
      ],
    );
  }
}

class _GlassChip extends StatelessWidget {
  final String label;
  final bool isDark;
  final Color accentGreen;

  const _GlassChip({
    required this.label,
    required this.isDark,
    required this.accentGreen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : accentGreen.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.1)
              : accentGreen.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: isDark
              ? Colors.white.withValues(alpha: 0.65)
              : const Color(0xFF1D7A58),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GlowDivider extends StatelessWidget {
  final bool isDark;
  final Color accentGreen;
  const _GlowDivider({required this.isDark, required this.accentGreen});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            accentGreen.withValues(alpha: isDark ? 0.45 : 0.35),
            accentGreen.withValues(alpha: isDark ? 0.45 : 0.35),
            Colors.transparent,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: accentGreen.withValues(alpha: isDark ? 0.35 : 0.2),
            blurRadius: 8,
          ),
        ],
      ),
    );
  }
}

class _TrendChip extends StatelessWidget {
  final bool isDark;
  final Color accentGreen;
  final double percent;

  const _TrendChip({
    required this.isDark,
    required this.accentGreen,
    required this.percent,
  });

  @override
  Widget build(BuildContext context) {
    final isUp = percent >= 0;
    final color = isUp ? const Color(0xFF00E5A0) : const Color(0xFFFF6B8A);
    final label = '${isUp ? '+' : ''}${percent.toStringAsFixed(1)}% this month';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.12 : 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.25 : 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isUp ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 13,
            color: color,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final double amount;
  final IconData icon;
  final Color accentColor;
  final bool isDark;
  final double progress;

  const _StatPill({
    required this.label,
    required this.amount,
    required this.icon,
    required this.accentColor,
    required this.isDark,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final format = NumberFormat.currency(symbol: 'KES ', decimalDigits: 0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : accentColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : accentColor.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: isDark ? 0.15 : 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 14, color: accentColor),
              ),
              const SizedBox(width: 10),
              Text(
                label.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.5)
                      : const Color(0xFF3D7060),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  fontSize: 9.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            format.format(amount),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0D2B1F),
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3.5,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : accentColor.withValues(alpha: 0.15),
              valueColor: AlwaysStoppedAnimation(
                accentColor.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  final bool isDark;
  const _GridPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.022)
          : const Color(0xFF1D9E75).withValues(alpha: 0.04)
      ..strokeWidth = 0.75
      ..style = PaintingStyle.stroke;

    const spacing = 34.0;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.isDark != isDark;
}
