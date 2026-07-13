import 'package:flutter/material.dart';

class DrawerDestination {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String route;

  const DrawerDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.route,
  });
}
