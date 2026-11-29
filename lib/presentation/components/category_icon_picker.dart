import 'package:flutter/material.dart';

/// Helper to parse and render category icons and emojis.
class CategoryIconHelper {
  static const Color dark = Color(0xFF101110);
  static const Color muted = Color(0xFF858982);
  static const Color lime = Color(0xFFB9F36B);

  /// 160+ Curated Material Icons spanning all budgeting, lifestyle, and household categories
  static final Map<String, IconData> materialIconMap = {
    // ─── Finance, Banking & Money ───────────────────────────────────────────
    'account_balance_wallet_rounded': Icons.account_balance_wallet_rounded,
    'account_balance_rounded': Icons.account_balance_rounded,
    'paid_rounded': Icons.paid_rounded,
    'payments_rounded': Icons.payments_rounded,
    'attach_money_rounded': Icons.attach_money_rounded,
    'credit_card_rounded': Icons.credit_card_rounded,
    'savings_rounded': Icons.savings_rounded,
    'trending_up_rounded': Icons.trending_up_rounded,
    'trending_down_rounded': Icons.trending_down_rounded,
    'receipt_long_rounded': Icons.receipt_long_rounded,
    'receipt_rounded': Icons.receipt_rounded,
    'calculate_rounded': Icons.calculate_rounded,
    'point_of_sale_rounded': Icons.point_of_sale_rounded,
    'request_quote_rounded': Icons.request_quote_rounded,
    'pie_chart_rounded': Icons.pie_chart_rounded,
    'show_chart_rounded': Icons.show_chart_rounded,
    'analytics_rounded': Icons.analytics_rounded,
    'bar_chart_rounded': Icons.bar_chart_rounded,
    'monetization_on_rounded': Icons.monetization_on_rounded,
    'price_change_rounded': Icons.price_change_rounded,
    'currency_rupee_rounded': Icons.currency_rupee_rounded,
    'currency_bitcoin_rounded': Icons.currency_bitcoin_rounded,
    'euro_rounded': Icons.euro_rounded,
    'currency_pound_rounded': Icons.currency_pound_rounded,
    'currency_yen_rounded': Icons.currency_yen_rounded,

    // ─── Food, Dining & Groceries ──────────────────────────────────────────
    'restaurant_rounded': Icons.restaurant_rounded,
    'restaurant_menu_rounded': Icons.restaurant_menu_rounded,
    'fastfood_rounded': Icons.fastfood_rounded,
    'local_pizza_rounded': Icons.local_pizza_rounded,
    'local_cafe_rounded': Icons.local_cafe_rounded,
    'local_bar_rounded': Icons.local_bar_rounded,
    'lunch_dining_rounded': Icons.lunch_dining_rounded,
    'dinner_dining_rounded': Icons.dinner_dining_rounded,
    'breakfast_dining_rounded': Icons.breakfast_dining_rounded,
    'bakery_dining_rounded': Icons.bakery_dining_rounded,
    'icecream_rounded': Icons.icecream_rounded,
    'local_grocery_store_rounded': Icons.local_grocery_store_rounded,
    'shopping_cart_rounded': Icons.shopping_cart_rounded,
    'shopping_basket_rounded': Icons.shopping_basket_rounded,
    'kitchen_rounded': Icons.kitchen_rounded,
    'ramen_dining_rounded': Icons.ramen_dining_rounded,
    'liquor_rounded': Icons.liquor_rounded,
    'set_meal_rounded': Icons.set_meal_rounded,
    'takeout_dining_rounded': Icons.takeout_dining_rounded,
    'wine_bar_rounded': Icons.wine_bar_rounded,

    // ─── Transportation, Vehicles & Travel ──────────────────────────────────
    'directions_car_rounded': Icons.directions_car_rounded,
    'directions_bus_rounded': Icons.directions_bus_rounded,
    'directions_subway_rounded': Icons.directions_subway_rounded,
    'directions_transit_rounded': Icons.directions_transit_rounded,
    'directions_bike_rounded': Icons.directions_bike_rounded,
    'directions_boat_rounded': Icons.directions_boat_rounded,
    'two_wheeler_rounded': Icons.two_wheeler_rounded,
    'local_gas_station_rounded': Icons.local_gas_station_rounded,
    'ev_station_rounded': Icons.ev_station_rounded,
    'flight_rounded': Icons.flight_rounded,
    'flight_takeoff_rounded': Icons.flight_takeoff_rounded,
    'flight_land_rounded': Icons.flight_land_rounded,
    'train_rounded': Icons.train_rounded,
    'tram_rounded': Icons.tram_rounded,
    'electric_scooter_rounded': Icons.electric_scooter_rounded,
    'pedal_bike_rounded': Icons.pedal_bike_rounded,
    'car_rental_rounded': Icons.car_rental_rounded,
    'local_taxi_rounded': Icons.local_taxi_rounded,
    'commute_rounded': Icons.commute_rounded,
    'local_parking_rounded': Icons.local_parking_rounded,
    'airport_shuttle_rounded': Icons.airport_shuttle_rounded,
    'sailing_rounded': Icons.sailing_rounded,

    // ─── Shopping, Clothing & Gifts ─────────────────────────────────────────
    'shopping_bag_rounded': Icons.shopping_bag_rounded,
    'storefront_rounded': Icons.storefront_rounded,
    'local_mall_rounded': Icons.local_mall_rounded,
    'loyalty_rounded': Icons.loyalty_rounded,
    'card_giftcard_rounded': Icons.card_giftcard_rounded,
    'sell_rounded': Icons.sell_rounded,
    'redeem_rounded': Icons.redeem_rounded,
    'checkroom_rounded': Icons.checkroom_rounded,
    'watch_rounded': Icons.watch_rounded,
    'diamond_rounded': Icons.diamond_rounded,

    // ─── Home, Housing & Utilities ──────────────────────────────────────────
    'home_rounded': Icons.home_rounded,
    'house_rounded': Icons.house_rounded,
    'cottage_rounded': Icons.cottage_rounded,
    'apartment_rounded': Icons.apartment_rounded,
    'real_estate_agent_rounded': Icons.real_estate_agent_rounded,
    'weekend_rounded': Icons.weekend_rounded,
    'bed_rounded': Icons.bed_rounded,
    'bathtub_rounded': Icons.bathtub_rounded,
    'shower_rounded': Icons.shower_rounded,
    'chair_rounded': Icons.chair_rounded,
    'table_restaurant_rounded': Icons.table_restaurant_rounded,
    'lightbulb_rounded': Icons.lightbulb_rounded,
    'flash_on_rounded': Icons.flash_on_rounded,
    'bolt_rounded': Icons.bolt_rounded,
    'power_rounded': Icons.power_rounded,
    'water_drop_rounded': Icons.water_drop_rounded,
    'wifi_rounded': Icons.wifi_rounded,
    'router_rounded': Icons.router_rounded,
    'cleaning_services_rounded': Icons.cleaning_services_rounded,
    'local_laundry_service_rounded': Icons.local_laundry_service_rounded,
    'plumbing_rounded': Icons.plumbing_rounded,
    'handyman_rounded': Icons.handyman_rounded,
    'build_rounded': Icons.build_rounded,
    'home_repair_service_rounded': Icons.home_repair_service_rounded,
    'security_rounded': Icons.security_rounded,
    'key_rounded': Icons.key_rounded,
    'lock_rounded': Icons.lock_rounded,

    // ─── Health, Medical & Fitness ──────────────────────────────────────────
    'fitness_center_rounded': Icons.fitness_center_rounded,
    'sports_gymnastics_rounded': Icons.sports_gymnastics_rounded,
    'pool_rounded': Icons.pool_rounded,
    'sports_soccer_rounded': Icons.sports_soccer_rounded,
    'sports_basketball_rounded': Icons.sports_basketball_rounded,
    'sports_tennis_rounded': Icons.sports_tennis_rounded,
    'sports_golf_rounded': Icons.sports_golf_rounded,
    'hiking_rounded': Icons.hiking_rounded,
    'spa_rounded': Icons.spa_rounded,
    'self_improvement_rounded': Icons.self_improvement_rounded,
    'hot_tub_rounded': Icons.hot_tub_rounded,
    'medical_services_rounded': Icons.medical_services_rounded,
    'local_hospital_rounded': Icons.local_hospital_rounded,
    'local_pharmacy_rounded': Icons.local_pharmacy_rounded,
    'medication_rounded': Icons.medication_rounded,
    'healing_rounded': Icons.healing_rounded,
    'medical_information_rounded': Icons.medical_information_rounded,
    'psychology_rounded': Icons.psychology_rounded,
    'favorite_rounded': Icons.favorite_rounded,
    'health_and_safety_rounded': Icons.health_and_safety_rounded,

    // ─── Family, Kids, Pets & Community ─────────────────────────────────────
    'family_restroom_rounded': Icons.family_restroom_rounded,
    'child_care_rounded': Icons.child_care_rounded,
    'child_friendly_rounded': Icons.child_friendly_rounded,
    'pets_rounded': Icons.pets_rounded,
    'volunteer_activism_rounded': Icons.volunteer_activism_rounded,
    'handshake_rounded': Icons.handshake_rounded,
    'celebration_rounded': Icons.celebration_rounded,
    'cake_rounded': Icons.cake_rounded,
    'shield_rounded': Icons.shield_rounded,

    // ─── Tech, Gadgets & Digital ────────────────────────────────────────────
    'phone_iphone_rounded': Icons.phone_iphone_rounded,
    'smartphone_rounded': Icons.smartphone_rounded,
    'laptop_mac_rounded': Icons.laptop_mac_rounded,
    'computer_rounded': Icons.computer_rounded,
    'tablet_mac_rounded': Icons.tablet_mac_rounded,
    'devices_rounded': Icons.devices_rounded,
    'camera_alt_rounded': Icons.camera_alt_rounded,
    'tv_rounded': Icons.tv_rounded,
    'headset_rounded': Icons.headset_rounded,
    'headphones_rounded': Icons.headphones_rounded,
    'speaker_rounded': Icons.speaker_rounded,

    // ─── Entertainment, Hobbies & Hobbies ───────────────────────────────────
    'sports_esports_rounded': Icons.sports_esports_rounded,
    'gamepad_rounded': Icons.gamepad_rounded,
    'casino_rounded': Icons.casino_rounded,
    'movie_rounded': Icons.movie_rounded,
    'theaters_rounded': Icons.theaters_rounded,
    'music_note_rounded': Icons.music_note_rounded,
    'palette_rounded': Icons.palette_rounded,
    'brush_rounded': Icons.brush_rounded,
    'theater_comedy_rounded': Icons.theater_comedy_rounded,
    'confirmation_number_rounded': Icons.confirmation_number_rounded,
    'auto_awesome_rounded': Icons.auto_awesome_rounded,

    // ─── Education, Career & Work ───────────────────────────────────────────
    'school_rounded': Icons.school_rounded,
    'menu_book_rounded': Icons.menu_book_rounded,
    'book_rounded': Icons.book_rounded,
    'library_books_rounded': Icons.library_books_rounded,
    'backpack_rounded': Icons.backpack_rounded,
    'work_rounded': Icons.work_rounded,
    'badge_rounded': Icons.badge_rounded,
    'business_center_rounded': Icons.business_center_rounded,
    'co_present_rounded': Icons.co_present_rounded,
    'science_rounded': Icons.science_rounded,
  };

  /// Extracts leading emoji if name starts with an emoji character
  static String? extractLeadingEmoji(String text) {
    if (text.isEmpty) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;

    final emojiRegex = RegExp(
      r'^(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\ud000-\udfff]|\ud83d[\ud000-\udfff]|\ud83e[\ud000-\udfff])',
    );
    final match = emojiRegex.firstMatch(trimmed);
    if (match != null) {
      return match.group(0);
    }
    return null;
  }

  /// Strips leading emoji for clean label display if needed
  static String stripLeadingEmoji(String text) {
    final emoji = extractLeadingEmoji(text);
    if (emoji != null && text.startsWith(emoji)) {
      return text.substring(emoji.length).trim();
    }
    return text;
  }

  /// Parses icon string e.g. "emoji:🍔" or "icon:home_rounded"
  static (bool isEmoji, String? emoji, IconData? icon) parse(String? raw) {
    if (raw == null || raw.isEmpty) return (false, null, null);

    if (raw.startsWith('emoji:')) {
      final emoji = raw.substring(6);
      return (true, emoji, null);
    }

    if (raw.startsWith('icon:')) {
      final iconName = raw.substring(5);
      final icon = materialIconMap[iconName] ?? Icons.category_rounded;
      return (false, null, icon);
    }

    // Direct emoji string check
    final leading = extractLeadingEmoji(raw);
    if (leading != null) {
      return (true, leading, null);
    }

    return (false, null, materialIconMap[raw]);
  }

  /// Builds a rendered icon or emoji widget with proper Apple typography & scaling
  static Widget buildWidget({
    String? rawIcon,
    String? categoryName,
    IconData? fallbackIcon = Icons.category_rounded,
    double size = 20,
    Color? color,
  }) {
    final parsed = parse(rawIcon);
    if (parsed.$1 && parsed.$2 != null) {
      // Emoji
      return Text(
        parsed.$2!,
        style: TextStyle(
          fontSize: size,
          height: 1.1,
          fontFamilyFallback: const ['Apple Color Emoji', 'Noto Color Emoji'],
        ),
      );
    }

    if (parsed.$3 != null) {
      return Icon(parsed.$3, size: size, color: color ?? dark);
    }

    // Check categoryName for leading emoji
    if (categoryName != null) {
      final leadingEmoji = extractLeadingEmoji(categoryName);
      if (leadingEmoji != null) {
        return Text(
          leadingEmoji,
          style: TextStyle(
            fontSize: size,
            height: 1.1,
            fontFamilyFallback: const ['Apple Color Emoji', 'Noto Color Emoji'],
          ),
        );
      }
    }

    return Icon(fallbackIcon ?? Icons.category_rounded, size: size, color: color ?? dark);
  }

  /// Get standard fallback icon for standard bucket / category names
  static IconData getFallbackIcon(String? name) {
    if (name == null) return Icons.category_rounded;
    final lower = name.toLowerCase().trim();
    if (lower.contains('necessary') || lower.contains('needs') || lower.contains('home') || lower.contains('rent')) {
      return Icons.home_rounded;
    }
    if (lower.contains('saving') || lower.contains('invest')) {
      return Icons.account_balance_wallet_rounded;
    }
    if (lower.contains('backup') || lower.contains('emergency') || lower.contains('shield') || lower.contains('insurance')) {
      return Icons.shield_rounded;
    }
    if (lower.contains('give') || lower.contains('giving') || lower.contains('charity') || lower.contains('donation')) {
      return Icons.volunteer_activism_rounded;
    }
    if (lower.contains('lifestyle') || lower.contains('personal') || lower.contains('fun') || lower.contains('entertainment') || lower.contains('leisure')) {
      return Icons.spa_rounded;
    }
    if (lower.contains('goal') || lower.contains('future') || lower.contains('target')) {
      return Icons.flag_rounded;
    }
    if (lower.contains('debt') || lower.contains('loan') || lower.contains('credit') || lower.contains('emi')) {
      return Icons.credit_card_rounded;
    }
    if (lower.contains('food') || lower.contains('grocer') || lower.contains('dining') || lower.contains('snack')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('transport') || lower.contains('fuel') || lower.contains('car') || lower.contains('commute')) {
      return Icons.directions_car_rounded;
    }
    if (lower.contains('bill') || lower.contains('utility') || lower.contains('electric') || lower.contains('water')) {
      return Icons.receipt_long_rounded;
    }
    if (lower.contains('shop') || lower.contains('cloth') || lower.contains('purchase')) {
      return Icons.shopping_bag_rounded;
    }
    if (lower.contains('health') || lower.contains('medic') || lower.contains('gym') || lower.contains('fitness')) {
      return Icons.favorite_rounded;
    }
    if (lower.contains('educat') || lower.contains('school') || lower.contains('book') || lower.contains('course')) {
      return Icons.school_rounded;
    }
    return Icons.category_rounded;
  }

  /// Get category accent color by name or fallback index
  static Color getCategoryColor(String? name, [int index = 0]) {
    if (name != null) {
      final lower = name.toLowerCase().trim();
      if (lower.contains('necessary') || lower.contains('needs')) {
        return const Color(0xFF1E88E5); // Blue
      }
      if (lower.contains('saving') || lower.contains('invest')) {
        return const Color(0xFF2E7D32); // Forest green
      }
      if (lower.contains('backup') || lower.contains('emergency')) {
        return const Color(0xFFF57C00); // Orange
      }
      if (lower.contains('give') || lower.contains('giving')) {
        return const Color(0xFF8E24AA); // Purple
      }
      if (lower.contains('lifestyle') || lower.contains('personal') || lower.contains('fun')) {
        return const Color(0xFFD81B60); // Pink
      }
      if (lower.contains('goal') || lower.contains('target')) {
        return const Color(0xFF00ACC1); // Cyan
      }
      if (lower.contains('debt') || lower.contains('loan')) {
        return const Color(0xFFD32F2F); // Red
      }
    }
    final palette = [
      const Color(0xFF1E88E5),
      const Color(0xFF2E7D32),
      const Color(0xFFF57C00),
      const Color(0xFF8E24AA),
      const Color(0xFFD81B60),
      const Color(0xFF00ACC1),
      const Color(0xFF5E35B1),
      const Color(0xFF43A047),
    ];
    return palette[index % palette.length];
  }
}

/// Modal bottom sheet for picking emojis and icons
class CategoryIconPickerSheet extends StatefulWidget {
  final String? initialIcon;

  const CategoryIconPickerSheet({super.key, this.initialIcon});

  static Future<String?> show(BuildContext context, {String? initialIcon}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CategoryIconPickerSheet(initialIcon: initialIcon),
    );
  }

  @override
  State<CategoryIconPickerSheet> createState() => _CategoryIconPickerSheetState();
}

class _CategoryIconPickerSheetState extends State<CategoryIconPickerSheet> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _customEmojiController = TextEditingController();
  String _searchQuery = '';
  String _selectedEmojiCategory = 'All';

  static const Color dark = Color(0xFF101110);
  static const Color muted = Color(0xFF858982);
  static const Color lime = Color(0xFFB9F36B);
  static const Color bg = Color(0xFFF6F7F4);
  static const Color border = Color(0xFFECEEE9);

  // 450+ Curated Apple style emojis across all essential categories
  static final Map<String, List<String>> _emojiCategories = {
    'Food & Drinks': [
      '🍔', '🍕', '🍟', '🌭', '🍿', '🥪', '🌮', '🌯', '🫔', '🥙', '🧆', '🍜',
      '🍝', '🍣', '🍱', '🥟', '🍤', '🍙', '🍚', '🍛', '🍲', '🥗', '🥘', '🥣',
      '🍳', '🥩', '🍗', '🍖', '🥓', '🥐', '🥖', '🍞', '🥨', '🥯', '🧀', '🥞',
      '🧇', '🍰', '🎂', '🧁', '🥧', '🍨', '🍦', '🍩', '🍪', '🍫', '🍬', '🍭',
      '🍮', '☕', '🍵', '🧃', '🥤', '🧋', '🍼', '🍺', '🍻', '🍷', '🥂', '🍾',
      '🍶', '🍸', '🍹', '🛒', '🍎', '🥑', '🍓', '🍇', '🍉', '🍌', '🍒', '🍍',
      '🥥', '🍋', '🍊', '🍐', '🍑', '🥭', '🥝', '🍅', '🥦', '🌽', '🥕', '🧄',
    ],
    'Vehicles & Travel': [
      '🚗', '🚙', '🚕', '🚌', '🚎', '🏎️', '🚓', '🚑', '🚒', '🚐', '🛻', '🚚',
      '🚛', '🚜', '🏍️', '🛵', '🚲', '🛴', '🛹', '⛽', '🚘', '🚂', '🚆', '🚇',
      '🚊', '🚉', '🚅', '🚈', '🚝', '🚞', '🚋', '✈️', '🛫', '🛬', '🚁', '🛩️',
      '🚢', '⛴️', '🚤', '🛳️', '⛵', '🛥️', '🧳', '🏖️', '🗺️', '🏕️', '🎟️', '🧭',
      '🗼', '🗽', '🏰', '🎡', '🎢', '🏝️', '🏔️', '🌋', '🗻', '🏜️', '⛺', '🛖',
    ],
    'Shopping & Style': [
      '🛍️', '🛒', '👕', '👔', '👗', '👚', '👘', '🥻', '🩱', '🩲', '🩳', '👙',
      '👖', '🧥', '🥼', '🦺', '🧤', '🧣', '🧦', '🧢', '👒', '🎩', '👑', '👟',
      '👞', '🥾', '👠', '👡', '👢', '🩰', '👜', '👛', '👝', '🎒', '💼', '👓',
      '🕶️', '🥽', '💍', '💎', '💄', '💅', '👄', '💈', '💇', '✂️', '🧴', '🪮',
      '🎀', '🎁', '🏷️', '⌚', '📿', '🦯', '🪞', '🪡', '🧵', '🧶',
    ],
    'Home & Utilities': [
      '🏠', '🏡', '🏢', '🏬', '🏣', '🏤', '🏥', '🏦', '🏨', '🏪', '🏫', '🏭',
      '🛋️', '🛏️', '🚪', '🪑', '🪟', '🚿', '🛁', '🚽', '🧹', '🧺', '🧻', '🧼',
      '🧽', '🪴', '🔑', '🗝️', '🔨', '🪓', '🔧', '🪛', '🔩', '🧰', '💡', '🔌',
      '🔋', '🕯️', '📦', '📬', '📮', '🚰', '💧', '⚡', '📶', '📡', '🧾', '🧯',
      '🪠', '🪜', '🧲', '🪤', '🪵', '🪴', '🌸', '💐', '🌷', '🌻',
    ],
    'Entertainment & Tech': [
      '🎮', '🕹️', '👾', '🎲', '🧩', '♟️', '🎯', '🎳', '🎰', '📱', '📲', '💻',
      '🖥️', '🖨️', '⌨️', '🖱️', '💽', '💾', '💿', '📀', '📼', '📷', '📸', '📹',
      '🎥', '📽️', '🎞️', '📞', '📺', '📻', '🎙️', '🎚️', '🎛️', '⏱️', '⏲️', '⏰',
      '🎬', '🍿', '🎪', '🎭', '🎨', '🎟️', '🎫', '🎧', '🎼', '🎵', '🎶', '🎸',
      '🎹', '🎺', '🎻', '🥁', '🪗', '🪕', '🪄', '🪅', '🎏', '🪁',
    ],
    'Health & Fitness': [
      '💊', '💉', '🩺', '🩹', '🧬', '🩸', '🏥', '🚑', '🦷', '🩻', '🧪', '🧫',
      '🧴', '🧼', '🧖', '💆', '🧘', '🏋️', '🤸', '🏃', '🚶', '🧗', '🚴', '🚵',
      '🏊', '🚣', '🏇', '🤺', '🥊', '🥋', '🤿', '🏓', '🏸', '🎾', '⚾', '🏀',
      '⚽', '🏈', '🏉', '🏐', '⛳', '⛷️', '🏂', '🛷', '🥌', '🏹', '🎣', '🩼',
    ],
    'Family & Relationships': [
      '💍', '👰', '🤵', '👶', '👧', '👦', '👩', '👨', '🧑', '🧓', '👴', '👵',
      '🤰', '🤱', '🍼', '🧸', '🪆', '🎈', '🐕', '🐶', '🦮', '🐩', '🐺', '🦊',
      '🐱', '🐈', '🐈‍⬛', '🦁', '🐯', '🐴', '🦄', '🐮', '🐷', '🐰', '🐹', '🐭',
      '🐻', '🐼', '🐨', '🐦', '🦜', '🦉', '🐢', '🐠', '🐟', '🐬', '🐾', '❤️',
      '🌹', '💐', '🎂', '🥳', '💌', '💖', '💝', '🤝', '🫂', '👪',
    ],
    'Money, Savings & Work': [
      '💰', '🪙', '💵', '💴', '💶', '💷', '💸', '💳', '🧾', '💹', '📈', '📉',
      '📊', '🏦', '🏧', '💎', '⚖️', '💼', '📁', '📂', '🗂️', '📅', '📆', '📋',
      '📌', '📍', '📎', '🖇️', '📏', '📐', '✂️', '🔒', '🔓', '🔐', '🔑', '🛡️',
      '🚀', '🌟', '🏆', '🥇', '🥈', '🥉', '🎖️', '🏅', '👑', '🎯', '🏷️', '💼',
    ],
    'Education & Books': [
      '📚', '📖', '📕', '📗', '📘', '📙', '📓', '📔', '📒', '📑', '📜', '🎓',
      '🎒', '✏️', '✒️', '🖋️', '🖊️', '🖌️', '🖍️', '📝', '💡', '🧠', '🔬', '🔭',
      '🗺️', '🧭', '🎨', '🏛️', '🧩', '♟️', '🪴', '🧪', '📐', '🗃️',
    ],
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _customEmojiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Text(
                    'Choose Icon or Emoji',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: dark,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: muted),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Custom Keyboard Emoji Field: Allows typing/pasting ANY Apple emoji
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF6F8F3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E9E0)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.keyboard_outlined, size: 20, color: Color(0xFF5B8A34)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _customEmojiController,
                        style: const TextStyle(fontSize: 18),
                        decoration: const InputDecoration(
                          hintText: 'Type or paste ANY emoji from keyboard...',
                          hintStyle: TextStyle(fontSize: 12, color: muted),
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                        ),
                        onChanged: (val) {
                          final emoji = CategoryIconHelper.extractLeadingEmoji(val.trim());
                          if (emoji != null) {
                            Navigator.pop(context, 'emoji:$emoji');
                          }
                        },
                      ),
                    ),
                    if (_customEmojiController.text.isNotEmpty)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: dark,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {
                          final text = _customEmojiController.text.trim();
                          final emoji = CategoryIconHelper.extractLeadingEmoji(text) ?? (text.isNotEmpty ? text : null);
                          if (emoji != null) {
                            Navigator.pop(context, 'emoji:$emoji');
                          }
                        },
                        child: const Text('Use', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              ),
            ),

            // Search Filter
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search 600+ icons & emojis...',
                  hintStyle: const TextStyle(fontSize: 13, color: muted),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20, color: muted),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? GestureDetector(
                          onTap: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                          child: const Icon(Icons.cancel_rounded, size: 16, color: muted),
                        )
                      : null,
                  filled: true,
                  fillColor: bg,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // Tab Selector
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              height: 40,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: dark,
                  borderRadius: BorderRadius.circular(12),
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.white,
                unselectedLabelColor: muted,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: 'Emojis'),
                  Tab(text: 'Icons'),
                ],
              ),
            ),

            // Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildEmojiTab(),
                  _buildIconTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmojiTab() {
    // Quick Category Filter Pills
    final categoriesList = ['All', ..._emojiCategories.keys];

    final filteredCategories = <String, List<String>>{};

    for (final entry in _emojiCategories.entries) {
      if (_selectedEmojiCategory != 'All' && entry.key != _selectedEmojiCategory) {
        continue;
      }

      if (_searchQuery.isEmpty) {
        filteredCategories[entry.key] = entry.value;
      } else {
        final matched = entry.value.where((emoji) {
          return entry.key.toLowerCase().contains(_searchQuery);
        }).toList();

        if (matched.isNotEmpty) {
          filteredCategories[entry.key] = matched;
        } else if (entry.key.toLowerCase().contains(_searchQuery)) {
          filteredCategories[entry.key] = entry.value;
        }
      }
    }

    return Column(
      children: [
        // Category Pills
        SizedBox(
          height: 38,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: categoriesList.length,
            itemBuilder: (ctx, i) {
              final cat = categoriesList[i];
              final isSel = _selectedEmojiCategory == cat;
              return GestureDetector(
                onTap: () => setState(() => _selectedEmojiCategory = cat),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSel ? dark : bg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isSel ? dark : border),
                  ),
                  child: Center(
                    child: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isSel ? Colors.white : dark,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 4),

        Expanded(
          child: filteredCategories.isEmpty
              ? const Center(
                  child: Text('No emojis found', style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  children: filteredCategories.entries.map((cat) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 14, bottom: 8),
                          child: Text(
                            cat.key,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: muted,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: cat.value.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 6,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 1.0,
                          ),
                          itemBuilder: (ctx, idx) {
                            final emoji = cat.value[idx];
                            final isSelected = widget.initialIcon == 'emoji:$emoji';

                            return Material(
                              color: isSelected ? lime.withValues(alpha: 0.35) : bg,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => Navigator.pop(context, 'emoji:$emoji'),
                                child: Center(
                                  child: Text(
                                    emoji,
                                    style: const TextStyle(
                                      fontSize: 25,
                                      fontFamilyFallback: ['Apple Color Emoji', 'Noto Color Emoji'],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }

  Widget _buildIconTab() {
    final icons = CategoryIconHelper.materialIconMap.entries.where((entry) {
      if (_searchQuery.isEmpty) return true;
      final keyClean = entry.key.replaceAll('_rounded', '').replaceAll('_', ' ');
      return keyClean.contains(_searchQuery) || entry.key.contains(_searchQuery);
    }).toList();

    if (icons.isEmpty) {
      return const Center(
        child: Text('No icons found', style: TextStyle(color: muted, fontWeight: FontWeight.w600)),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: icons.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.0,
      ),
      itemBuilder: (ctx, idx) {
        final entry = icons[idx];
        final isSelected = widget.initialIcon == 'icon:${entry.key}';

        return Material(
          color: isSelected ? lime.withValues(alpha: 0.35) : bg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.pop(context, 'icon:${entry.key}'),
            child: Center(
              child: Icon(entry.value, size: 24, color: dark),
            ),
          ),
        );
      },
    );
  }
}
