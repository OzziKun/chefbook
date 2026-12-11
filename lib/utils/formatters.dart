import 'package:intl/intl.dart';

import '../services/unit_converter_service.dart';

/// Кулинарные и двуязычные (RU/EN) форматтеры ChefBook
abstract final class ChefFormatters {
  /// Грамотная русская плюрализация:
  /// pluralize(1, 'рецепт', 'рецепта', 'рецептов') -> '1 рецепт'
  static String pluralize(
    int count,
    String one,
    String few,
    String many, {
    bool includeNumber = true,
  }) {
    final absCount = count.abs();
    final mod100 = absCount % 100;
    final mod10 = absCount % 10;
    final String word;
    if (mod100 >= 11 && mod100 <= 14) {
      word = many;
    } else if (mod10 == 1) {
      word = one;
    } else if (mod10 >= 2 && mod10 <= 4) {
      word = few;
    } else {
      word = many;
    }
    return includeNumber ? '$count $word' : word;
  }

  static String recipesCount(int count, {String localeCode = 'ru'}) {
    if (localeCode == 'en') {
      return count.abs() == 1 ? '$count recipe' : '$count recipes';
    }
    return pluralize(count, 'рецепт', 'рецепта', 'рецептов');
  }

  static String ingredientsCount(int count, {String localeCode = 'ru'}) {
    if (localeCode == 'en') {
      return count.abs() == 1 ? '$count ingredient' : '$count ingredients';
    }
    return pluralize(count, 'ингредиент', 'ингредиента', 'ингредиентов');
  }

  static String stepsCount(int count, {String localeCode = 'ru'}) {
    if (localeCode == 'en') {
      return count.abs() == 1 ? '$count step' : '$count steps';
    }
    return pluralize(count, 'шаг', 'шага', 'шагов');
  }

  static String servingsCount(int count, {String localeCode = 'ru'}) {
    if (localeCode == 'en') {
      return count.abs() == 1 ? '$count serving' : '$count servings';
    }
    return pluralize(count, 'порция', 'порции', 'порций');
  }

  static String servingsShort(double count, {String localeCode = 'ru'}) {
    final formatted = formatNumber(count);
    return localeCode == 'en' ? '$formatted srv.' : '$formatted порц.';
  }

  /// Форматирование времени приготовления: 15 мин / 1 ч 20 мин / 2 ч (RU) или 15 min / 1 h 20 min (EN)
  static String formatDurationMinutes(
    int totalMinutes, {
    String localeCode = 'ru',
  }) {
    if (totalMinutes <= 0) return '';
    if (localeCode == 'en') {
      if (totalMinutes < 60) return '$totalMinutes min';
      final hours = totalMinutes ~/ 60;
      final minutes = totalMinutes % 60;
      if (minutes == 0) return '$hours h';
      return '$hours h $minutes min';
    }
    if (totalMinutes < 60) return '$totalMinutes мин';
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (minutes == 0) return '$hours ч';
    return '$hours ч $minutes мин';
  }

  /// Форматирование таймера: MM:SS или H:MM:SS
  static String formatTimerSeconds(int totalSeconds) {
    final clamped = totalSeconds.clamp(0, 359999);
    final hours = clamped ~/ 3600;
    final minutes = (clamped % 3600) ~/ 60;
    final seconds = clamped % 60;
    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Умное округление числа без лишнего .0
  static String formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.round().toString();
    }
    final rounded = (value * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return rounded.round().toString();
    }
    return rounded.toStringAsFixed(1);
  }

  /// Умное форматирование количества ингредиента при масштабировании
  static String formatAmount(
    double amount,
    String unit, {
    String localeCode = 'ru',
  }) {
    final normalizedUnit = unit.trim().toLowerCase();
    final displayUnit = UnitConverterService.localizeUnit(unit, localeCode);
    if (amount <= 0) {
      if (normalizedUnit.isEmpty ||
          normalizedUnit == 'по вкусу' ||
          normalizedUnit == 'to taste') {
        return localeCode == 'en' ? 'to taste' : 'по вкусу';
      }
      return displayUnit;
    }

    double rounded;
    if (normalizedUnit == 'г' ||
        normalizedUnit == 'гр' ||
        normalizedUnit == 'g' ||
        normalizedUnit == 'gr' ||
        normalizedUnit == 'мл' ||
        normalizedUnit == 'ml') {
      if (amount >= 100) {
        rounded = amount.roundToDouble();
      } else if (amount >= 10) {
        rounded = (amount * 2).round() / 2;
      } else {
        rounded = (amount * 10).round() / 10;
      }
    } else if (normalizedUnit == 'шт' ||
        normalizedUnit == 'pcs' ||
        normalizedUnit == 'ст.л.' ||
        normalizedUnit == 'tbsp' ||
        normalizedUnit == 'ч.л.' ||
        normalizedUnit == 'tsp' ||
        normalizedUnit == 'стакан' ||
        normalizedUnit == 'cup' ||
        normalizedUnit == 'cups') {
      rounded = (amount * 4).round() / 4;
      if (rounded == 0 && amount > 0) rounded = 0.25;
    } else {
      rounded = (amount * 10).round() / 10;
    }

    final numStr = rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : (rounded * 100 % 10 == 0
            ? rounded.toStringAsFixed(1)
            : rounded.toStringAsFixed(2));
    return displayUnit.trim().isEmpty ? numStr : '$numStr $displayUnit';
  }

  /// Форматирование веса (г / кг или g / kg)
  static String formatWeight(double grams, {String localeCode = 'ru'}) {
    final gUnit = localeCode == 'en' ? 'g' : 'г';
    final kgUnit = localeCode == 'en' ? 'kg' : 'кг';
    if (grams <= 0) return '0 $gUnit';
    if (grams >= 1000) {
      final kg = grams / 1000;
      return '${formatNumber(kg)} $kgUnit (${grams.round()} $gUnit)';
    }
    return '${grams.round()} $gUnit';
  }

  static String formatWeightCompact(double grams, {String localeCode = 'ru'}) {
    final gUnit = localeCode == 'en' ? 'g' : 'г';
    if (grams <= 0) return '0 $gUnit';
    return '${grams.round()} $gUnit';
  }

  /// Относительное время синхронизации / обновления
  static String formatRelativeTime(
    DateTime? dateTime, {
    String localeCode = 'ru',
  }) {
    final isEn = localeCode == 'en';
    if (dateTime == null) {
      return isEn ? 'Not synced yet' : 'Ещё не синхронизировано';
    }
    final diff = DateTime.now().difference(dateTime.toLocal());
    if (diff.inSeconds < 45) return isEn ? 'Just now' : 'Только что';
    if (diff.inMinutes < 60) {
      if (isEn) {
        return '${diff.inMinutes} min ago';
      }
      return '${pluralize(diff.inMinutes, 'минуту', 'минуты', 'минут')} назад';
    }
    if (diff.inHours < 24) {
      if (isEn) {
        return '${diff.inHours} h ago';
      }
      return '${pluralize(diff.inHours, 'час', 'часа', 'часов')} назад';
    }
    return DateFormat('dd.MM.yyyy HH:mm').format(dateTime.toLocal());
  }

  static String formatShortDate(DateTime date, {String localeCode = 'ru'}) {
    final intlLocale = localeCode == 'en' ? 'en_US' : 'ru_RU';
    try {
      return DateFormat('d MMM', intlLocale).format(date.toLocal());
    } catch (_) {
      return DateFormat('dd.MM').format(date.toLocal());
    }
  }

  static String formatMonthYear(DateTime date, {String localeCode = 'ru'}) {
    final intlLocale = localeCode == 'en' ? 'en_US' : 'ru_RU';
    try {
      final raw = DateFormat('LLLL yyyy', intlLocale).format(date.toLocal());
      if (raw.isEmpty) return raw;
      return raw[0].toUpperCase() + raw.substring(1);
    } catch (_) {
      return DateFormat('MM.yyyy').format(date.toLocal());
    }
  }

  static String formatWeekdayShort(DateTime date, {String localeCode = 'ru'}) {
    const daysRu = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    const daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final days = localeCode == 'en' ? daysEn : daysRu;
    return days[(date.weekday - 1).clamp(0, 6)];
  }

  /// Классификация продукта по отделу магазина для списка покупок
  static String classifyShoppingDepartment(String ingredientName) {
    final s = ingredientName.toLowerCase().replaceAll('ё', 'е');

    bool matches(List<String> keys) => keys.any((k) => s.contains(k));

    if (matches([
      'баклажан', 'лук', 'чеснок', 'томат', 'помидор', 'огур', 'перец',
      'морков', 'картоф', 'капуст', 'цветн', 'брокколи', 'шпинат', 'руккол',
      'кинза', 'петрушк', 'укроп', 'базилик', 'мята', 'лайм', 'лимон',
      'апельсин', 'яблок', 'авокадо', 'имбир', 'шампиньон', 'гриб',
      'кабач', 'тыкв', 'свекл', 'сельдер', 'лемонграсс', 'каффир', 'зелен',
      'салат', 'ягод', 'малин', 'клубник', 'черник', 'банан', 'манго',
      'eggplant', 'onion', 'garlic', 'tomato', 'cucumber', 'pepper', 'carrot',
      'potato', 'spinach', 'lime', 'lemon', 'ginger', 'mushroom', 'herb',
    ])) {
      return 'Овощи и зелень';
    }

    if (matches([
      'говяд', 'свинин', 'куриц', 'курин', 'индейк', 'утк', 'баран', 'телят',
      'фарш', 'бекон', 'ветчин', 'лосос', 'семг', 'форел', 'тунец', 'треск',
      'креветк', 'кальмар', 'миди', 'краб', 'рыб', 'икр', 'вырезк', 'стейк',
      'филе', 'beef', 'pork', 'chicken', 'salmon', 'shrimp', 'fish', 'crab',
    ])) {
      return 'Мясо и рыба';
    }

    if (matches([
      'молок', 'сливк', 'масло сливоч', 'сметан', 'творог', 'кефир', 'йогурт',
      'сыр', 'пармезан', 'моцарелл', 'маскарпоне', 'рикотт', 'фет', 'крем-чиз',
      'яйц', 'желтк', 'белк', 'сгущен', 'milk', 'cream', 'butter', 'cheese',
      'egg', 'yogurt',
    ])) {
      return 'Молочное и яйца';
    }

    if (matches([
      'соль', 'перец черн', 'паприк', 'куркум', 'зира', 'кориандр', 'кориц',
      'мускат', 'ваниль', 'разрыхлит', 'сода', 'дрожж', 'розмарин', 'тимьян',
      'орегано', 'карри', 'чили хлоп', 'специ', 'приправ', 'лавровый',
      'salt', 'spice', 'paprika', 'cinnamon', 'vanilla', 'thyme', 'rosemary',
    ])) {
      return 'Специи и пряности';
    }

    if (matches([
      'мук', 'сахар', 'рис', 'греч', 'овсян', 'паста ', 'макарон', 'спагетт',
      'какао', 'шоколад', 'мед', 'сироп', 'масло олив', 'масло подсолн',
      'масло кунжут', 'масло растит', 'кунжут', 'орех', 'миндал', 'кешью',
      'соус', 'мисо', 'мирин', 'уксус', 'кокосов', 'бульон', 'томатная паста',
      'майонез', 'горчиц', 'каперс', 'желатин', 'крахмал', 'хлеб', 'багет',
      'сухар', 'панко', 'тофу', 'нори', 'вино', 'кофе', 'flour', 'sugar',
      'rice', 'pasta', 'chocolate', 'oil', 'sauce', 'miso', 'vinegar',
    ])) {
      return 'Бакалея и соусы';
    }

    return 'Другое';
  }
}
