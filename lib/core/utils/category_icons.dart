import 'package:flutter/material.dart';

/// Maps category icon name strings (from database) to Material IconData
IconData getCategoryIcon(String iconName) {
  final iconMap = {
    'restaurant': Icons.restaurant,
    'directions_bus': Icons.directions_bus,
    'shopping_cart': Icons.shopping_cart,
    'receipt_long': Icons.receipt_long,
    'movie': Icons.movie,
    'local_hospital': Icons.local_hospital,
    'school': Icons.school,
    'face': Icons.face,
    'more_horiz': Icons.more_horiz,
    'payments': Icons.payments,
    'business': Icons.business,
    'card_giftcard': Icons.card_giftcard,
    'attach_money': Icons.attach_money,
  };

  return iconMap[iconName] ?? Icons.more_horiz;
}
