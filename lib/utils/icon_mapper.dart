import 'package:material_ui/material_ui.dart';

/// Статический маппинг строковых ключей иконок в константные IconData
/// (100% совместим с `--tree-shake-icons` на Android и Web).
abstract final class ChefIconMapper {
  static const Map<String, IconData> icons = {
    'restaurant': Icons.restaurant_rounded,
    'layers': Icons.layers_rounded,
    'soup_kitchen': Icons.soup_kitchen_rounded,
    'dinner_dining': Icons.dinner_dining_rounded,
    'eco': Icons.eco_rounded,
    'rice_bowl': Icons.rice_bowl_rounded,
    'blender': Icons.blender_rounded,
    'bakery_dining': Icons.bakery_dining_rounded,
    'cake': Icons.cake_rounded,
    'local_cafe': Icons.local_cafe_rounded,
    'free_breakfast': Icons.free_breakfast_rounded,
    'set_meal': Icons.set_meal_rounded,
    'local_pizza': Icons.local_pizza_rounded,
    'ramen_dining': Icons.ramen_dining_rounded,
    'kebab_dining': Icons.kebab_dining_rounded,
    'icecream': Icons.icecream_rounded,
    'local_bar': Icons.local_bar_rounded,
    'egg_alt': Icons.egg_alt_rounded,
    'science': Icons.science_rounded,
    'kitchen': Icons.kitchen_rounded,
    'outdoor_grill': Icons.outdoor_grill_rounded,
    'tapas': Icons.tapas_rounded,
    'home': Icons.home_rounded,
    'storefront': Icons.storefront_rounded,
    'local_fire_department': Icons.local_fire_department_rounded,
    'room_service': Icons.room_service_rounded,
    'menu_book': Icons.menu_book_rounded,
  };

  static IconData fromName(String? name) {
    if (name == null) return Icons.restaurant_rounded;
    return icons[name] ?? Icons.restaurant_rounded;
  }

  static List<String> get availableNames => icons.keys.toList(growable: false);
}
