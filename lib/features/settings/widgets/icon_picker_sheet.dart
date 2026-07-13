import 'package:flutter/material.dart';

class IconPickerSheet extends StatefulWidget {
  final String selectedIcon;

  const IconPickerSheet({super.key, required this.selectedIcon});

  @override
  State<IconPickerSheet> createState() => _IconPickerSheetState();
}

class _IconPickerSheetState extends State<IconPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Comprehensive list of financial/category icons
  static const Map<String, IconData> availableIcons = {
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<MapEntry<String, IconData>> get filteredIcons {
    if (_searchQuery.isEmpty) {
      return availableIcons.entries.toList();
    }
    return availableIcons.entries
        .where((entry) => entry.key.toLowerCase().contains(_searchQuery.toLowerCase()))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icons = filteredIcons;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose Icon',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Search field
                    TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search icons...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  setState(() {
                                    _searchController.clear();
                                    _searchQuery = '';
                                  });
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                    ),
                  ],
                ),
              ),

              // Icon count
              if (icons.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    '${icons.length} icons',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),

              const SizedBox(height: 8),

              // Icon grid
              Expanded(
                child: icons.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_off,
                              size: 64,
                              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No icons found',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                        itemCount: icons.length,
                        itemBuilder: (context, index) {
                          final entry = icons[index];
                          final isSelected = entry.key == widget.selectedIcon;

                          return InkWell(
                            onTap: () => Navigator.of(context).pop(entry.key),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                                border: isSelected
                                    ? Border.all(
                                        color: theme.colorScheme.primary,
                                        width: 2,
                                      )
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    entry.value,
                                    size: 32,
                                    color: isSelected
                                        ? theme.colorScheme.primary
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: 4),
                                  if (isSelected)
                                    Icon(
                                      Icons.check_circle,
                                      size: 16,
                                      color: theme.colorScheme.primary,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
