import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/core/constants/app_colors.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────────
// CORE BUDGET PROVIDERS
// ─────────────────────────────────────────────────────────────

/// All budgets from the database (reactive stream)
final budgetsProvider = StreamProvider<List<Budget>>((ref) {
  final database = ref.watch(databaseProvider);
  return database.select(database.budgets).watch();
});

/// Helpers for the (possibly multi-category) budget model.
extension BudgetX on Budget {
  /// Categories this budget groups. Falls back to the single [category].
  List<String> get categoryList {
    if (categories != null && categories!.trim().isNotEmpty) {
      return categories!
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return [category];
  }

  /// Display name: the user-set [name], or the first category as fallback.
  String get displayName =>
      (name != null && name!.isNotEmpty) ? name! : category;
}

/// Map of category name -> icon name (for resolving budget fallback icons).
final categoryIconMapProvider = Provider<Map<String, String>>((ref) {
  final categories = ref.watch(categoriesProvider).asData?.value ?? [];
  return {for (final c in categories) c.name: c.icon};
});

/// The icon name to display for a budget: its own icon, or the first
/// matching category's icon, or a generic fallback.
final budgetDisplayIconProvider = Provider.family<String, Budget>((ref, budget) {
  if (budget.icon != null && budget.icon!.isNotEmpty) return budget.icon!;
  final iconMap = ref.watch(categoryIconMapProvider);
  for (final cat in budget.categoryList) {
    final icon = iconMap[cat];
    if (icon != null && icon.isNotEmpty) return icon;
  }
  return 'category';
});

/// A single budget by id (reactive).
final budgetByIdProvider = Provider.family<Budget?, int>((ref, id) {
  final budgets = ref.watch(budgetsProvider).asData?.value ?? [];
  try {
    return budgets.firstWhere((b) => b.id == id);
  } catch (_) {
    return null;
  }
});

/// Budget for a specific category
final budgetByCategoryProvider =
    Provider.family<Budget?, String>((ref, category) {
  final budgets = ref.watch(budgetsProvider).asData?.value ?? [];
  try {
    return budgets.firstWhere((b) => b.category == category);
  } catch (_) {
    return null;
  }
});

/// Transactions associated with a budget (across its categories) for the
/// current month, sorted newest first. Keyed by budget id.
final budgetTransactionsProvider =
    Provider.family<List<Transaction>, int>((ref, budgetId) {
  final budget = ref.watch(budgetByIdProvider(budgetId));
  if (budget == null) return [];

  final categories = budget.categoryList;
  final transactionsAsync = ref.watch(transactionsProvider);
  return transactionsAsync.maybeWhen(
    data: (transactions) {
      final now = DateTime.now();
      final currentMonth = DateTime(now.year, now.month);
      final nextMonth = DateTime(now.year, now.month + 1);

      final list = transactions.where((txn) {
        if (txn.type != 'expense') return false;
        if (!categories.contains(txn.category)) return false;
        return txn.timestamp.isAfter(currentMonth) &&
            txn.timestamp.isBefore(nextMonth);
      }).toList();

      list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return list;
    },
    orElse: () => [],
  );
});

// ─────────────────────────────────────────────────────────────
// BUDGET PROGRESS TRACKING
// ─────────────────────────────────────────────────────────────

/// Status of a budget based on spending percentage
enum BudgetStatus {
  safe, // 0-79%
  warning, // 80-99%
  overBudget; // 100%+

  Color get color {
    switch (this) {
      case safe:
        return AppColors.success;
      case warning:
        return AppColors.warning;
      case overBudget:
        return AppColors.error;
    }
  }

  String get label {
    switch (this) {
      case safe:
        return 'On Track';
      case warning:
        return 'Near Limit';
      case overBudget:
        return 'Over Budget';
    }
  }
}

/// Progress data for a single budget
class BudgetProgress {
  final Budget budget;
  final double spent;
  final double remaining;
  final double percentage;
  final BudgetStatus status;
  final int transactionCount;

  BudgetProgress({
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.percentage,
    required this.status,
    required this.transactionCount,
  });

  /// How much can be spent per day for the rest of the month
  double dailyAllowance(int daysRemaining) {
    if (daysRemaining <= 0 || remaining <= 0) return 0;
    return remaining / daysRemaining;
  }
}

/// Calculate budget progress for all budgets
final budgetProgressProvider = Provider<List<BudgetProgress>>((ref) {
  final budgetsAsync = ref.watch(budgetsProvider);
  final transactionsAsync = ref.watch(transactionsProvider);

  return budgetsAsync.when(
    data: (budgets) {
      return transactionsAsync.when(
        data: (transactions) {
          final now = DateTime.now();
          final currentMonth = DateTime(now.year, now.month);
          final nextMonth = DateTime(now.year, now.month + 1);

          // Build progress for each budget (a budget may group several categories)
          return budgets.map((budget) {
            final cats = budget.categoryList;
            double spent = 0;
            int txCount = 0;

            for (final txn in transactions) {
              if (txn.type != 'expense') continue;
              if (!txn.timestamp.isAfter(currentMonth) ||
                  !txn.timestamp.isBefore(nextMonth)) {
                continue;
              }
              if (cats.contains(txn.category)) {
                spent += txn.amount + txn.fee;
                txCount++;
              }
            }

            final remaining = budget.monthlyLimit - spent;
            final percentage = budget.monthlyLimit > 0
                ? (spent / budget.monthlyLimit) * 100
                : 0.0;

            BudgetStatus status;
            if (percentage >= 100) {
              status = BudgetStatus.overBudget;
            } else if (percentage >= 80) {
              status = BudgetStatus.warning;
            } else {
              status = BudgetStatus.safe;
            }

            return BudgetProgress(
              budget: budget,
              spent: spent,
              remaining: remaining,
              percentage: percentage,
              status: status,
              transactionCount: txCount,
            );
          }).toList();
        },
        loading: () => [],
        error: (_, _) => [],
      );
    },
    loading: () => [],
    error: (_, _) => [],
  );
});

// ─────────────────────────────────────────────────────────────
// MONTHLY OVERVIEW & PACING
// ─────────────────────────────────────────────────────────────

/// Overall monthly budget summary with pacing analysis
class MonthlyOverview {
  final double totalBudgeted;
  final double totalSpent;
  final double totalRemaining;
  final int daysElapsed;
  final int daysInMonth;
  final int daysRemaining;
  final double overallPercentage;

  MonthlyOverview({
    required this.totalBudgeted,
    required this.totalSpent,
    required this.daysElapsed,
    required this.daysInMonth,
  })  : totalRemaining = totalBudgeted - totalSpent,
        daysRemaining = daysInMonth - daysElapsed,
        overallPercentage =
            totalBudgeted > 0 ? (totalSpent / totalBudgeted) * 100 : 0.0;

  /// What % of the month has elapsed
  double get timeElapsedPercentage =>
      daysInMonth > 0 ? (daysElapsed / daysInMonth) * 100 : 0.0;

  /// Is spending ahead of pace? (>5% ahead)
  bool get isAheadOfPace =>
      overallPercentage > timeElapsedPercentage + 5;

  /// Is spending behind pace? (>5% behind)
  bool get isBehindPace =>
      overallPercentage < timeElapsedPercentage - 5;

  /// Projected spending at month end based on current pace
  double get projectedMonthEndSpend =>
      daysElapsed > 0 ? (totalSpent / daysElapsed) * daysInMonth : totalSpent;

  /// How much over/under budget at month end (projected)
  double get projectedVariance => projectedMonthEndSpend - totalBudgeted;

  /// Safe to spend per day for rest of month
  double get dailyAllowance =>
      daysRemaining > 0 && totalRemaining > 0
          ? totalRemaining / daysRemaining
          : 0;

  /// Status message
  String get statusMessage {
    if (totalBudgeted == 0) return 'No budgets set';
    if (overallPercentage >= 100) return 'Over budget';
    if (isAheadOfPace) return 'Spending too fast';
    if (isBehindPace) return 'Under budget';
    return 'On track';
  }
}

final monthlyOverviewProvider = Provider<MonthlyOverview>((ref) {
  final progress = ref.watch(budgetProgressProvider);
  final now = DateTime.now();
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

  final totalBudgeted =
      progress.fold<double>(0, (sum, p) => sum + p.budget.monthlyLimit);
  final totalSpent = progress.fold<double>(0, (sum, p) => sum + p.spent);

  return MonthlyOverview(
    totalBudgeted: totalBudgeted,
    totalSpent: totalSpent,
    daysElapsed: now.day,
    daysInMonth: daysInMonth,
  );
});

// ─────────────────────────────────────────────────────────────
// BUDGET SUGGESTIONS
// ─────────────────────────────────────────────────────────────

/// Suggest a budget amount based on 3-month spending history
final suggestedBudgetProvider =
    FutureProvider.family<double?, String>((ref, category) async {
  final transactions = await ref.watch(transactionsProvider.future);
  final now = DateTime.now();
  final threeMonthsAgo = DateTime(now.year, now.month - 3);

  // Group spending by month for this category
  final Map<String, double> monthlySpending = {};

  for (final txn in transactions) {
    if (txn.type != 'expense' || txn.category != category) continue;
    if (!txn.timestamp.isAfter(threeMonthsAgo)) continue;

    final monthKey = '${txn.timestamp.year}-${txn.timestamp.month}';
    final spent = txn.amount + txn.fee;
    monthlySpending[monthKey] = (monthlySpending[monthKey] ?? 0) + spent;
  }

  if (monthlySpending.isEmpty) return null;

  // Calculate average and round up to nearest 100
  final total = monthlySpending.values.fold<double>(0, (sum, v) => sum + v);
  final average = total / monthlySpending.length;
  return ((average / 100).ceil() * 100).toDouble();
});

// ─────────────────────────────────────────────────────────────
// SMART INSIGHTS & SUGGESTIONS
// ─────────────────────────────────────────────────────────────

enum InsightType {
  unbudgetedSpending,
  chronicOverBudget,
  feeLeakage,
  biggestIncrease,
  underutilizedBudget,
  pacingWarning,
  autoCategorySuggestion,
}

class BudgetInsight {
  final InsightType type;
  final String category;
  final String title;
  final String message;
  final double? suggestedAmount;
  final IconData icon;
  final Color color;

  BudgetInsight({
    required this.type,
    required this.category,
    required this.title,
    required this.message,
    this.suggestedAmount,
    required this.icon,
    required this.color,
  });
}

/// Generate actionable insights from spending patterns
final budgetInsightsProvider = Provider<List<BudgetInsight>>((ref) {
  final budgetsAsync = ref.watch(budgetsProvider);
  final transactionsAsync = ref.watch(transactionsProvider);

  return budgetsAsync.maybeWhen(
    data: (budgets) => transactionsAsync.maybeWhen(
      data: (transactions) => _buildInsights(budgets, transactions),
      orElse: () => [],
    ),
    orElse: () => [],
  );
});

List<BudgetInsight> _buildInsights(
  List<Budget> budgets,
  List<Transaction> transactions,
) {
  final insights = <BudgetInsight>[];
  final now = DateTime.now();
  final currentMonth = DateTime(now.year, now.month);
  final lastMonth = DateTime(now.year, now.month - 1);
  final twoMonthsAgo = DateTime(now.year, now.month - 2);
  final budgetedCategories = budgets.map((b) => b.category).toSet();

  // Group spending by category and month
  final Map<String, Map<String, double>> spendByCategoryMonth = {};
  final Map<String, double> feesByCategoryCurrentMonth = {};

  for (final txn in transactions) {
    if (txn.type != 'expense') continue;

    final monthKey = '${txn.timestamp.year}-${txn.timestamp.month}';
    final total = txn.amount + txn.fee;

    spendByCategoryMonth.putIfAbsent(txn.category, () => {});
    spendByCategoryMonth[txn.category]![monthKey] =
        (spendByCategoryMonth[txn.category]![monthKey] ?? 0) + total;

    // Track fees for current month
    final txnMonth = DateTime(txn.timestamp.year, txn.timestamp.month);
    if (txnMonth == currentMonth) {
      feesByCategoryCurrentMonth[txn.category] =
          (feesByCategoryCurrentMonth[txn.category] ?? 0) + txn.fee;
    }
  }

  String keyOf(DateTime d) => '${d.year}-${d.month}';

  // 1. Unbudgeted categories with significant spending
  for (final entry in spendByCategoryMonth.entries) {
    final category = entry.key;
    if (budgetedCategories.contains(category)) continue;

    final currentSpend = entry.value[keyOf(currentMonth)] ?? 0;
    if (currentSpend < 500) continue; // Ignore noise

    final avg = entry.value.values.isEmpty
        ? 0.0
        : entry.value.values.reduce((a, b) => a + b) / entry.value.length;
    final suggested = ((avg / 100).ceil() * 100).toDouble();

    insights.add(BudgetInsight(
      type: InsightType.unbudgetedSpending,
      category: category,
      title: 'No budget for $category',
      message:
          'You\'ve spent Ksh ${currentSpend.toStringAsFixed(0)} on $category this month with no limit set.',
      suggestedAmount: suggested > 0 ? suggested : null,
      icon: Icons.add_circle_outline,
      color: AppColors.primary,
    ));
  }

  // 2. Chronic over-budget (2+ months)
  for (final budget in budgets) {
    final history = spendByCategoryMonth[budget.category];
    if (history == null) continue;

    final last = history[keyOf(lastMonth)] ?? 0;
    final prev = history[keyOf(twoMonthsAgo)] ?? 0;

    if (last > budget.monthlyLimit && prev > budget.monthlyLimit) {
      final threeMonthTotal =
          last + prev + (history[keyOf(currentMonth)] ?? 0);
      final threeMonthAvg = threeMonthTotal / 3;
      final suggested = ((threeMonthAvg / 100).ceil() * 100).toDouble();

      insights.add(BudgetInsight(
        type: InsightType.chronicOverBudget,
        category: budget.category,
        title: '${budget.category} over budget again',
        message:
            'You\'ve exceeded your Ksh ${budget.monthlyLimit.toStringAsFixed(0)} limit for 2 months. Average spending is Ksh ${suggested.toStringAsFixed(0)}.',
        suggestedAmount: suggested,
        icon: Icons.trending_up,
        color: AppColors.error,
      ));
    }
  }

  // 3. Fee leakage (>10% of spending is fees)
  for (final entry in feesByCategoryCurrentMonth.entries) {
    final category = entry.key;
    final fees = entry.value;
    final spend = spendByCategoryMonth[category]?[keyOf(currentMonth)] ?? 0;

    if (spend <= 0 || fees < 50) continue;

    final feeRatio = fees / spend;
    if (feeRatio >= 0.10) {
      insights.add(BudgetInsight(
        type: InsightType.feeLeakage,
        category: category,
        title: 'High fees on $category',
        message:
            'Ksh ${fees.toStringAsFixed(0)} (${(feeRatio * 100).toStringAsFixed(0)}%) of your $category spending this month was transaction fees.',
        icon: Icons.receipt_long,
        color: AppColors.warning,
      ));
    }
  }

  // 4. Biggest month-on-month increase
  String? biggestCategory;
  double biggestIncrease = 0;

  for (final entry in spendByCategoryMonth.entries) {
    final current = entry.value[keyOf(currentMonth)] ?? 0;
    final previous = entry.value[keyOf(lastMonth)] ?? 0;
    final increase = current - previous;

    if (increase > biggestIncrease && previous > 0) {
      biggestIncrease = increase;
      biggestCategory = entry.key;
    }
  }

  if (biggestCategory != null && biggestIncrease >= 500) {
    insights.add(BudgetInsight(
      type: InsightType.biggestIncrease,
      category: biggestCategory,
      title: '$biggestCategory spending jumped',
      message:
          'Spending on $biggestCategory is up Ksh ${biggestIncrease.toStringAsFixed(0)} vs last month.',
      icon: Icons.arrow_upward,
      color: AppColors.error,
    ));
  }

  // 5. Underutilized budgets (<50% used with 75% of month elapsed)
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  final daysElapsed = now.day;
  final timeElapsed = daysElapsed / daysInMonth;

  if (timeElapsed >= 0.75) {
    for (final budget in budgets) {
      final spent = spendByCategoryMonth[budget.category]?[keyOf(currentMonth)] ?? 0;
      final percentage = (spent / budget.monthlyLimit) * 100;

      if (percentage < 50 && budget.monthlyLimit >= 1000) {
        insights.add(BudgetInsight(
          type: InsightType.underutilizedBudget,
          category: budget.category,
          title: '${budget.category} budget too high?',
          message:
              'You\'ve only used ${percentage.toStringAsFixed(0)}% of your Ksh ${budget.monthlyLimit.toStringAsFixed(0)} budget with ${daysInMonth - daysElapsed} days left.',
          icon: Icons.trending_down,
          color: AppColors.primary,
        ));
      }
    }
  }

  // 6. Pacing warnings (spending too fast)
  for (final budget in budgets) {
    final spent = spendByCategoryMonth[budget.category]?[keyOf(currentMonth)] ?? 0;
    final percentage = (spent / budget.monthlyLimit) * 100;
    final expectedPercentage = timeElapsed * 100;

    if (percentage > expectedPercentage + 20 && budget.monthlyLimit >= 1000) {
      insights.add(BudgetInsight(
        type: InsightType.pacingWarning,
        category: budget.category,
        title: '${budget.category} spending too fast',
        message:
            'You\'ve used ${percentage.toStringAsFixed(0)}% of your budget but only ${(timeElapsed * 100).toStringAsFixed(0)}% of the month has passed.',
        icon: Icons.speed,
        color: AppColors.warning,
      ));
    }
  }

  // 7. Auto-Categorization / Uncategorized Clutter check (Inspired by Cashew)
  final otherSpendTxns = transactions.where((t) => t.type == 'expense' && (t.category == 'Other Expenses' || t.category == 'General' || t.category.isEmpty)).toList();
  final otherSpendTotal = otherSpendTxns.fold<double>(0.0, (sum, t) => sum + t.amount);
  if (otherSpendTxns.length >= 2 || otherSpendTotal >= 1000) {
    insights.add(BudgetInsight(
      type: InsightType.autoCategorySuggestion,
      category: 'Other Expenses',
      title: '${otherSpendTxns.length} uncategorized or "Other" expenses',
      message: 'You have Ksh ${otherSpendTotal.toStringAsFixed(0)} in general or other expenses. Use our Cashew-inspired Auto-Categories & Rules to group and learn your counterparties automatically!',
      icon: Icons.auto_awesome_rounded,
      color: AppColors.secondary,
    ));
  }

  // Sort by priority (errors first, then warnings, then info)
  insights.sort((a, b) {
    final priority = {
      AppColors.error: 0,
      AppColors.warning: 1,
      AppColors.primary: 2,
    };
    return (priority[a.color] ?? 3).compareTo(priority[b.color] ?? 3);
  });

  return insights;
}
