import 'package:flutter/material.dart';
import 'package:smartpesa/core/models/drawer_destination.dart';
import 'package:smartpesa/core/routes/app_router.dart';

const List<DrawerDestination> drawerDestinations = [
  DrawerDestination(
    label: 'Loans',
    icon: Icons.handshake_outlined,
    selectedIcon: Icons.handshake,
    route: AppRoutes.loans,
  ),
  DrawerDestination(
    label: 'Transaction Costs',
    icon: Icons.money_off_outlined,
    selectedIcon: Icons.money_off,
    route: AppRoutes.transactionCosts,
  ),
  DrawerDestination(
    label: 'Categories',
    icon: Icons.category_outlined,
    selectedIcon: Icons.category,
    route: AppRoutes.categories,
  ),
];
