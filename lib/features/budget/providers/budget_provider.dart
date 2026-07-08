import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';

export 'package:smartpesa/features/transactions/providers/transaction_provider.dart' show databaseProvider;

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
  final String categoryIcon; // Icon key from categories table

  BudgetProgress({
    required this.budget,
    required this.spent,
    required this.percentage,
    required this.status,
    required this.categoryIcon,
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
  final categoriesAsync = ref.watch(categoriesProvider);

  return budgetsAsync.when(
    data: (budgets) {
      return transactionsAsync.when(
        data: (transactions) {
          return categoriesAsync.when(
            data: (categories) {
              // Build category map for icon lookup
              final categoryIconMap = {
                for (var c in categories) c.name: c.icon,
              };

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
                  categoryIcon: categoryIconMap[budget.category] ?? 'more_horiz',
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
