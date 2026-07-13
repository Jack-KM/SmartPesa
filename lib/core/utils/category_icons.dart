import 'package:flutter/material.dart';

/// Maps category icon name strings (from database) to Material IconData
/// This mapping supports 100+ icons available in the icon picker
IconData getCategoryIcon(String iconName) {
  final iconMap = {
    // Food & Dining
    'restaurant': Icons.restaurant,
    'fastfood': Icons.fastfood,
    'local_cafe': Icons.local_cafe,
    'local_pizza': Icons.local_pizza,
    'local_dining': Icons.local_dining,
    'bakery_dining': Icons.bakery_dining,
    'ramen_dining': Icons.ramen_dining,

    // Shopping
    'shopping_cart': Icons.shopping_cart,
    'shopping_bag': Icons.shopping_bag,
    'storefront': Icons.storefront,
    'local_grocery_store': Icons.local_grocery_store,
    'local_mall': Icons.local_mall,
    'store': Icons.store,

    // Transport
    'directions_bus': Icons.directions_bus,
    'directions_car': Icons.directions_car,
    'local_taxi': Icons.local_taxi,
    'train': Icons.train,
    'flight': Icons.flight,
    'directions_subway': Icons.directions_subway,
    'directions_bike': Icons.directions_bike,
    'directions_walk': Icons.directions_walk,
    'two_wheeler': Icons.two_wheeler,
    'local_gas_station': Icons.local_gas_station,

    // Entertainment
    'movie': Icons.movie,
    'sports_esports': Icons.sports_esports,
    'music_note': Icons.music_note,
    'theater_comedy': Icons.theater_comedy,
    'sports_soccer': Icons.sports_soccer,
    'sports_basketball': Icons.sports_basketball,
    'celebration': Icons.celebration,
    'nightlife': Icons.nightlife,

    // Bills & Utilities
    'receipt_long': Icons.receipt_long,
    'bolt': Icons.bolt,
    'water_drop': Icons.water_drop,
    'phone': Icons.phone,
    'wifi': Icons.wifi,
    'router': Icons.router,
    'light': Icons.light,
    'sunny': Icons.sunny,

    // Healthcare
    'local_hospital': Icons.local_hospital,
    'medication': Icons.medication,
    'health_and_safety': Icons.health_and_safety,
    'medical_services': Icons.medical_services,
    'vaccines': Icons.vaccines,
    'healing': Icons.healing,

    // Education
    'school': Icons.school,
    'book': Icons.book,
    'laptop': Icons.laptop,
    'menu_book': Icons.menu_book,
    'library_books': Icons.library_books,

    // Personal Care
    'face': Icons.face,
    'spa': Icons.spa,
    'self_improvement': Icons.self_improvement,
    'fitness_center': Icons.fitness_center,
    'cut': Icons.cut,

    // Finance
    'payments': Icons.payments,
    'attach_money': Icons.attach_money,
    'account_balance': Icons.account_balance,
    'account_balance_wallet': Icons.account_balance_wallet,
    'credit_card': Icons.credit_card,
    'savings': Icons.savings,
    'currency_exchange': Icons.currency_exchange,

    // Business & Work
    'business': Icons.business,
    'work': Icons.work,
    'business_center': Icons.business_center,
    'apartment': Icons.apartment,
    'corporate_fare': Icons.corporate_fare,

    // Gifts & Events
    'card_giftcard': Icons.card_giftcard,
    'cake': Icons.cake,
    'redeem': Icons.redeem,

    // Home & Family
    'home': Icons.home,
    'family_restroom': Icons.family_restroom,
    'child_care': Icons.child_care,
    'pets': Icons.pets,
    'swap_horiz': Icons.swap_horiz,

    // Technology
    'computer': Icons.computer,
    'smartphone': Icons.smartphone,
    'tablet': Icons.tablet,
    'headphones': Icons.headphones,
    'camera': Icons.camera,
    'videogame_asset': Icons.videogame_asset,

    // Loans & Investments
    'handshake': Icons.handshake,
    'trending_up': Icons.trending_up,
    'trending_down': Icons.trending_down,
    'show_chart': Icons.show_chart,
    'arrow_upward': Icons.arrow_upward,
    'arrow_downward': Icons.arrow_downward,

    // Miscellaneous
    'more_horiz': Icons.more_horiz,
    'category': Icons.category,
    'star': Icons.star,
    'favorite': Icons.favorite,
    'local_laundry_service': Icons.local_laundry_service,
    'dry_cleaning': Icons.dry_cleaning,
    'local_shipping': Icons.local_shipping,
    'local_offer': Icons.local_offer,
    'construction': Icons.construction,
    'cleaning_services': Icons.cleaning_services,
  };

  return iconMap[iconName] ?? Icons.more_horiz;
}

/// All icon names available in the icon picker, grouped loosely by area.
const List<String> availableCategoryIcons = [
  // Food & Dining
  'restaurant',
  'fastfood',
  'local_cafe',
  'local_pizza',
  'local_dining',
  'bakery_dining',
  'ramen_dining',
  // Shopping
  'shopping_cart',
  'shopping_bag',
  'storefront',
  'local_grocery_store',
  'local_mall',
  'store',
  // Transport
  'directions_bus',
  'directions_car',
  'local_taxi',
  'train',
  'flight',
  'directions_subway',
  'directions_bike',
  'directions_walk',
  'two_wheeler',
  'local_gas_station',
  // Entertainment
  'movie',
  'sports_esports',
  'music_note',
  'theater_comedy',
  'sports_soccer',
  'sports_basketball',
  'celebration',
  'nightlife',
  // Bills & Utilities
  'receipt_long',
  'bolt',
  'water_drop',
  'phone',
  'wifi',
  'router',
  'light',
  'sunny',
  // Healthcare
  'local_hospital',
  'medication',
  'health_and_safety',
  'medical_services',
  'vaccines',
  'healing',
  // Education
  'school',
  'book',
  'laptop',
  'menu_book',
  'library_books',
  // Personal Care
  'face',
  'spa',
  'self_improvement',
  'fitness_center',
  'cut',
  // Finance
  'payments',
  'attach_money',
  'account_balance',
  'account_balance_wallet',
  'credit_card',
  'savings',
  'currency_exchange',
  // Business & Work
  'business',
  'work',
  'business_center',
  'apartment',
  'corporate_fare',
  // Gifts & Events
  'card_giftcard',
  'cake',
  'redeem',
  // Home & Family
  'home',
  'family_restroom',
  'child_care',
  'pets',
  // Technology
  'computer',
  'smartphone',
  'tablet',
  'headphones',
  'camera',
  'videogame_asset',
  // Loans & Investments
  'handshake',
  'trending_up',
  'trending_down',
  'show_chart',
  'arrow_upward',
  'arrow_downward',
  // Miscellaneous
  'more_horiz',
  'category',
  'star',
  'favorite',
  'local_laundry_service',
  'dry_cleaning',
  'local_shipping',
  'local_offer',
  'construction',
  'cleaning_services',
];
