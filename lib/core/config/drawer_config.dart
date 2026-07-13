import 'package:flutter/material.dart';
import 'package:smartpesa/core/routes/app_router.dart';

class DrawerDestination {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String route;

  const DrawerDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.route,
  });
}

const List<DrawerDestination> drawerDestinations = [
  DrawerDestination(
    icon: Icons.bolt_outlined,
    selectedIcon: Icons.bolt,
    label: 'Fuliza',
    route: AppRoutes.fuliza,
  ),
  DrawerDestination(
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
    label: 'Transaction Costs',
    route: AppRoutes.transactionCosts,
  ),
  DrawerDestination(
    icon: Icons.handshake_outlined,
    selectedIcon: Icons.handshake,
    label: 'Loans',
    route: AppRoutes.loans,
  ),
  DrawerDestination(
    icon: Icons.category_outlined,
    selectedIcon: Icons.category,
    label: 'Categories',
    route: AppRoutes.categories,
  ),
  DrawerDestination(
    icon: Icons.swap_horiz_outlined,
    selectedIcon: Icons.swap_horiz,
    label: 'Transfer',
    route: AppRoutes.transfer,
  ),
  DrawerDestination(
    icon: Icons.delete_outline,
    selectedIcon: Icons.delete,
    label: 'Trash',
    route: AppRoutes.trash,
  ),
];
