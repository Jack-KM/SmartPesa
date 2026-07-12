import 'package:flutter/material.dart';

// Import feature screens that are NOT tab screens (drawer destinations only)
import 'package:smartpesa/features/loans/screens/loans_screen.dart';
import 'package:smartpesa/features/transaction_costs/screens/transaction_costs_screen.dart';
import 'package:smartpesa/features/settings/screens/categories_management_screen.dart';
import 'package:smartpesa/features/fuliza/screens/fuliza_screen.dart';

class AppRoutes {
  static const String loans = '/loans';
  static const String transactionCosts = '/transaction-costs';
  static const String categories = '/categories';
  static const String fuliza = '/fuliza';

  static final Map<String, WidgetBuilder> routes = {
    loans: (_) => const LoansScreen(),
    transactionCosts: (_) => const TransactionCostsScreen(),
    categories: (_) => const CategoriesManagementScreen(),
    fuliza: (_) => const FulizaScreen(),
  };
}
