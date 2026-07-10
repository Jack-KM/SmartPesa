import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

/// Provider for all budgets
final budgetsProvider = StreamProvider<List<Budget>>((ref) {
  final database = ref.watch(databaseProvider);
  return database.select(database.budgets).watch();
});

/// Budget progress data for a specific category
class BudgetProgress {
  final Budget budget;
  final double spent;
  final double percentage;
  final BudgetStatus status;

  BudgetProgress({
    required this.budget,
    required this.spent,
    required this.percentage,
    required this.status,
  });
}

/// Budget status based on spending percentage
enum BudgetStatus {
  safe,      // 0-79%
  warning,   // 80-99%
  overBudget // 100%+
}

/// Provider for budget progress (spending vs limit for current month)
final budgetProgressProvider = Provider<List<BudgetProgress>>((ref) {
  final budgetsAsync = ref.watch(budgetsProvider);
  final transactionsAsync = ref.watch(transactionsProvider);

  return budgetsAsync.when(
    data: (budgets) {
      return transactionsAsync.when(
        data: (transactions) {
          // Calculate current month spending per category
          final now = DateTime.now();
          final currentMonth = DateTime(now.year, now.month);
          final nextMonth = DateTime(now.year, now.month + 1);

          final Map<String, double> categorySpending = {};

          for (final txn in transactions) {
            if (txn.type == 'expense' &&
                txn.timestamp.isAfter(currentMonth.subtract(const Duration(seconds: 1))) &&
                txn.timestamp.isBefore(nextMonth)) {
              final spent = txn.amount + txn.fee;
              categorySpending[txn.category] = (categorySpending[txn.category] ?? 0) + spent;
            }
          }

          // Build progress for each budget
          return budgets.map((budget) {
            final spent = categorySpending[budget.category] ?? 0;
            final percentage = budget.monthlyLimit > 0 ? (spent / budget.monthlyLimit) * 100 : 0.0;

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
              percentage: percentage,
              status: status,
            );
          }).toList();
        },
        loading: () => [],
        error: (_, __) => [],
      );
    },
    loading: () => [],
    error: (_, __) => [],
  );
});

/// Calculate suggested budget amount for a category based on historical spending
Future<double?> calculateSuggestedBudget(
  String category,
  List<Transaction> transactions,
) async {
  final now = DateTime.now();

  // Look back 3 months
  final threeMonthsAgo = DateTime(now.year, now.month - 3);

  // Group spending by month
  final Map<String, double> monthlySpending = {};

  for (final txn in transactions) {
    if (txn.type == 'expense' &&
        txn.category == category &&
        txn.timestamp.isAfter(threeMonthsAgo)) {
      final monthKey = '${txn.timestamp.year}-${txn.timestamp.month}';
      final spent = txn.amount + txn.fee;
      monthlySpending[monthKey] = (monthlySpending[monthKey] ?? 0) + spent;
    }
  }

  // No history = return null (no suggestion)
  if (monthlySpending.isEmpty) {
    return null;
  }

  // Calculate average
  final total = monthlySpending.values.fold<double>(0, (sum, amount) => sum + amount);
  final average = total / monthlySpending.length;

  // Round up to nearest 100
  return ((average / 100).ceil() * 100).toDouble();
}
/// Overall monthly budget vs spend, with pacing
class MonthlyOverview {
  final double totalBudgeted;
  final double totalSpent;
  final int daysElapsed;
  final int daysInMonth;
  final double overallPercentage;

  MonthlyOverview({
    required this.totalBudgeted,
    required this.totalSpent,
    required this.daysElapsed,
    required this.daysInMonth,
  }) : overallPercentage =
           totalBudgeted > 0 ? (totalSpent / totalBudgeted) * 100 : 0.0;

  /// What % of the month has elapsed — compare against overallPercentage
  /// to tell if spending is ahead of or behind pace.
  double get expectedPercentageByNow =>
      daysInMonth > 0 ? (daysElapsed / daysInMonth) * 100 : 0.0;

  bool get isAheadOfPace => overallPercentage > expectedPercentageByNow + 5;

  double get projectedMonthEndSpend =>
      daysElapsed > 0 ? (totalSpent / daysElapsed) * daysInMonth : totalSpent;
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

/// Types of actionable suggestions
enum InsightType { unbudgetedSpending, chronicOverBudget, feeLeakage, biggestIncrease }

class BudgetInsight {
  final InsightType type;
  final String category;
  final String title;
  final String message;
  final double? suggestedAmount;

  BudgetInsight({
    required this.type,
    required this.category,
    required this.title,
    required this.message,
    this.suggestedAmount,
  });
}

/// Actionable "ways to improve" suggestions, derived from spending patterns.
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

  // Group spend by category per month key, e.g. "2026-7"
  final Map<String, Map<String, double>> spendByCategoryMonth = {};
  final Map<String, double> feesByCategory = {}; // current month only

  for (final txn in transactions) {
    if (txn.type != 'expense') continue;
    final monthKey = '${txn.timestamp.year}-${txn.timestamp.month}';
    final total = txn.amount + txn.fee;

    spendByCategoryMonth.putIfAbsent(txn.category, () => {});
    spendByCategoryMonth[txn.category]![monthKey] =
        (spendByCategoryMonth[txn.category]![monthKey] ?? 0) + total;

    final txnMonth = DateTime(txn.timestamp.year, txn.timestamp.month);
    if (txnMonth == currentMonth) {
      feesByCategory[txn.category] =
          (feesByCategory[txn.category] ?? 0) + txn.fee;
    }
  }

  String keyOf(DateTime d) => '${d.year}-${d.month}';

  // 1. Unbudgeted categories with real spending this month
  for (final entry in spendByCategoryMonth.entries) {
    final category = entry.key;
    if (budgetedCategories.contains(category)) continue;
    final currentSpend = entry.value[keyOf(currentMonth)] ?? 0;
    if (currentSpend < 500) continue; // ignore noise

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
    ));
  }

  // 2. Chronic over-budget: last 2 months both over the current limit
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
        title: '${budget.category} is over budget again',
        message:
            'You\'ve gone over your Ksh ${budget.monthlyLimit.toStringAsFixed(0)} limit for 2 months running. Your real average is closer to Ksh ${suggested.toStringAsFixed(0)}.',
        suggestedAmount: suggested,
      ));
    }
  }

  // 3. Fee leakage this month
  for (final entry in feesByCategory.entries) {
    final category = entry.key;
    final fees = entry.value;
    final spend = spendByCategoryMonth[category]?[keyOf(currentMonth)] ?? 0;
    if (spend <= 0 || fees < 50) continue;
    final feeRatio = fees / spend;
    if (feeRatio >= 0.10) {
      insights.add(BudgetInsight(
        type: InsightType.feeLeakage,
        category: category,
        title: 'Fees are eating into $category',
        message:
            'Ksh ${fees.toStringAsFixed(0)} (${(feeRatio * 100).toStringAsFixed(0)}%) of your $category spend this month was transaction fees.',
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
      title: '$biggestCategory jumped this month',
      message:
          'Spending on $biggestCategory is up Ksh ${biggestIncrease.toStringAsFixed(0)} vs last month.',
    ));
  }

  return insights;
}