import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:smartpesa/data/db/database.dart';
import 'package:smartpesa/features/transactions/providers/transaction_provider.dart';
import 'package:smartpesa/features/settings/providers/user_profile_provider.dart';

/// Statistics for the home screen
class HomeStats {
  final double totalBalance;
  final double currentMonthIncome;
  final double currentMonthExpense;

  const HomeStats({
    required this.totalBalance,
    required this.currentMonthIncome,
    required this.currentMonthExpense,
  });
}

/// Category spending data for charts
class CategorySpending {
  final String category;
  final double amount;
  final int transactionCount;

  const CategorySpending({
    required this.category,
    required this.amount,
    required this.transactionCount,
  });
}

/// Daily finance tip
class DailyTip {
  final String tip;
  final DateTime fetchedDate;

  const DailyTip({
    required this.tip,
    required this.fetchedDate,
  });
}

/// Provider for home screen statistics (balance, income, expense)
final homeStatsProvider = Provider<HomeStats>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);
  final accountsAsync = ref.watch(accountsProvider);

  return transactionsAsync.when(
    data: (transactions) {
      return accountsAsync.when(
        data: (accounts) {
          // Calculate total balance: initial balances + income - expenses
          double totalBalance = 0;
          for (final account in accounts) {
            double accountBalance = account.initialBalance;

            // Add/subtract transactions for this account
            for (final txn in transactions) {
              if (txn.accountId == account.id) {
                if (txn.type == 'income') {
                  accountBalance += txn.amount;
                } else {
                  accountBalance -= (txn.amount + txn.fee);
                }
              }
            }
            totalBalance += accountBalance;
          }

          // Calculate current month income and expense
          final now = DateTime.now();
          final currentMonth = DateTime(now.year, now.month);
          final nextMonth = DateTime(now.year, now.month + 1);

          double monthIncome = 0;
          double monthExpense = 0;

          for (final txn in transactions) {
            if (txn.timestamp.isAfter(currentMonth) &&
                txn.timestamp.isBefore(nextMonth)) {
              if (txn.type == 'income') {
                monthIncome += txn.amount;
              } else {
                monthExpense += (txn.amount + txn.fee);
              }
            }
          }

          return HomeStats(
            totalBalance: totalBalance,
            currentMonthIncome: monthIncome,
            currentMonthExpense: monthExpense,
          );
        },
        loading: () => const HomeStats(
          totalBalance: 0,
          currentMonthIncome: 0,
          currentMonthExpense: 0,
        ),
        error: (_, _) => const HomeStats(
          totalBalance: 0,
          currentMonthIncome: 0,
          currentMonthExpense: 0,
        ),
      );
    },
    loading: () => const HomeStats(
      totalBalance: 0,
      currentMonthIncome: 0,
      currentMonthExpense: 0,
    ),
    error: (_, _) => const HomeStats(
      totalBalance: 0,
      currentMonthIncome: 0,
      currentMonthExpense: 0,
    ),
  );
});

/// Provider for recent transactions (last N transactions)
final recentTransactionsProvider =
    Provider.family<List<Transaction>, int>((ref, limit) {
  final transactionsAsync = ref.watch(transactionsProvider);

  return transactionsAsync.when(
    data: (transactions) {
      final sorted = [...transactions]
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return sorted.take(limit).toList();
    },
    loading: () => [],
    error: (_, _) => [],
  );
});

/// Provider for category spending (for charts)
final categorySpendingProvider = Provider<List<CategorySpending>>((ref) {
  final transactionsAsync = ref.watch(transactionsProvider);

  return transactionsAsync.when(
    data: (transactions) {
      // Filter to current month expenses only
      final now = DateTime.now();
      final currentMonth = DateTime(now.year, now.month);
      final nextMonth = DateTime(now.year, now.month + 1);

      final currentMonthExpenses = transactions.where((txn) =>
          txn.type == 'expense' &&
          txn.timestamp.isAfter(currentMonth) &&
          txn.timestamp.isBefore(nextMonth)).toList();

      // Group by category
      final Map<String, CategorySpending> categoryMap = {};
      for (final txn in currentMonthExpenses) {
        final existing = categoryMap[txn.category];
        if (existing != null) {
          categoryMap[txn.category] = CategorySpending(
            category: txn.category,
            amount: existing.amount + txn.amount + txn.fee,
            transactionCount: existing.transactionCount + 1,
          );
        } else {
          categoryMap[txn.category] = CategorySpending(
            category: txn.category,
            amount: txn.amount + txn.fee,
            transactionCount: 1,
          );
        }
      }

      // Sort by amount descending and return top categories
      final spending = categoryMap.values.toList()
        ..sort((a, b) => b.amount.compareTo(a.amount));

      return spending.take(5).toList(); // Top 5 categories
    },
    loading: () => [],
    error: (_, _) => [],
  );
});

/// State notifier for daily finance tip
class DailyTipNotifier extends StateNotifier<DailyTip> {
  static const _tips = [
    "Track every expense, no matter how small",
    "Save at least 10% of your income each month",
    "Review M-Pesa fees to find cheaper payment options",
    "Set spending limits for each category",
    "Check your transaction history weekly",
    "Avoid impulse purchases — wait 24 hours",
    "Use M-Pesa statements to reconcile your budget",
    "Plan for irregular expenses like school fees",
    "Keep an emergency fund of 3-6 months expenses",
    "Compare till vs paybill fees for regular payments",
  ];

  DailyTipNotifier()
      : super(DailyTip(
          tip: _tips[DateTime.now().day % _tips.length],
          fetchedDate: DateTime.now(),
        ));

  void checkAndUpdateTip() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final fetchedDay = DateTime(
      state.fetchedDate.year,
      state.fetchedDate.month,
      state.fetchedDate.day,
    );

    // Only update if it's a new day
    if (!today.isAtSameMomentAs(fetchedDay)) {
      state = DailyTip(
        tip: _tips[now.day % _tips.length],
        fetchedDate: now,
      );
    }
  }
}

/// Provider for daily finance tip (updates once per day)
final dailyTipProvider =
    StateNotifierProvider<DailyTipNotifier, DailyTip>((ref) {
  return DailyTipNotifier();
});

/// Provider for user's name (used in greeting)
/// Reads from the user profile so changes in Settings → Profile
/// automatically update the home screen greeting.
final userNameProvider = Provider<String>((ref) {
  final profile = ref.watch(userProfileProvider);
  return profile.name;
});
