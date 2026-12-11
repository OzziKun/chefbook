import 'package:uuid/uuid.dart';

import '../models/ingredient.dart';

/// Парсер строк ингредиентов (RU/EN), ISO-8601 длительностей и автотаймеров из текста шагов
abstract final class IngredientParser {
  static const _uuid = Uuid();

  static const Map<String, String> _unitNormalization = {
    'г': 'г',
    'гр': 'г',
    'гр.': 'г',
    'грамм': 'г',
    'грамма': 'г',
    'граммов': 'г',
    'g': 'г',
    'gr': 'г',
    'gram': 'г',
    'grams': 'г',
    'кг': 'кг',
    'килограмм': 'кг',
    'kg': 'кг',
    'мл': 'мл',
    'ml': 'мл',
    'л': 'л',
    'литр': 'л',
    'литра': 'л',
    'литров': 'л',
    'l': 'л',
    'liter': 'л',
    'liters': 'л',
    'ст.л.': 'ст.л.',
    'ст.л': 'ст.л.',
    'ст л': 'ст.л.',
    'ст. л.': 'ст.л.',
    'ст. л': 'ст.л.',
    'столовая ложка': 'ст.л.',
    'столовые ложки': 'ст.л.',
    'столовых ложек': 'ст.л.',
    'tbsp': 'ст.л.',
    'tbsp.': 'ст.л.',
    'tablespoon': 'ст.л.',
    'tablespoons': 'ст.л.',
    'ч.л.': 'ч.л.',
    'ч.л': 'ч.л.',
    'ч л': 'ч.л.',
    'ч. л.': 'ч.л.',
    'ч. л': 'ч.л.',
    'чайная ложка': 'ч.л.',
    'чайные ложки': 'ч.л.',
    'чайных ложек': 'ч.л.',
    'tsp': 'ч.л.',
    'tsp.': 'ч.л.',
    'teaspoon': 'ч.л.',
    'teaspoons': 'ч.л.',
    'стакан': 'стакан',
    'стакана': 'стакан',
    'стаканов': 'стакан',
    'ст.': 'стакан',
    'cup': 'стакан',
    'cups': 'стакан',
    'шт': 'шт',
    'шт.': 'шт',
    'штук': 'шт',
    'штуки': 'шт',
    'pcs': 'шт',
    'pc': 'шт',
    'piece': 'шт',
    'pieces': 'шт',
    'зубчик': 'зубчик',
    'зубчика': 'зубчик',
    'зубчиков': 'зубчик',
    'зуб.': 'зубчик',
    'зуб': 'зубчик',
    'clove': 'зубчик',
    'cloves': 'зубчик',
    'щепотка': 'щепотка',
    'щепотки': 'щепотка',
    'щепоток': 'щепотка',
    'pinch': 'щепотка',
    'пучок': 'пучок',
    'пучка': 'пучок',
    'bunch': 'пучок',
    'банка': 'банк',
    'банки': 'банк',
    'банк': 'банк',
    'can': 'банк',
    'cans': 'банк',
    'oz': 'oz',
    'ounce': 'oz',
    'ounces': 'oz',
    'lb': 'lb',
    'lbs': 'lb',
    'pound': 'lb',
    'pounds': 'lb',
    'по вкусу': 'по вкусу',
    'to taste': 'по вкусу',
  };

  static const Map<String, String> _unicodeFractions = {
    '½': ' 0.5',
    '⅓': ' 0.33',
    '⅔': ' 0.67',
    '¼': ' 0.25',
    '¾': ' 0.75',
    '⅛': ' 0.125',
    '⅜': ' 0.375',
    '⅝': ' 0.625',
    '⅞': ' 0.875',
  };

  /// Парсит ISO-8601 длительность (`PT1H20M`, `PT45M`, `P0DT0H15M`) в минуты
  static int parseIsoDurationMinutes(String? iso) {
    if (iso == null || iso.trim().isEmpty) return 0;
    final trimmed = iso.trim().toUpperCase();
    final match = RegExp(
      r'^P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$',
    ).firstMatch(trimmed);
    if (match != null) {
      final days = int.tryParse(match.group(1) ?? '') ?? 0;
      final hours = int.tryParse(match.group(2) ?? '') ?? 0;
      final mins = int.tryParse(match.group(3) ?? '') ?? 0;
      final secs = int.tryParse(match.group(4) ?? '') ?? 0;
      return days * 1440 + hours * 60 + mins + (secs >= 30 ? 1 : 0);
    }
    // Если пришла просто строка вроде "45 мин" или "30"
    final plainNum = RegExp(r'(\d+)').firstMatch(trimmed);
    return int.tryParse(plainNum?.group(1) ?? '') ?? 0;
  }

  /// Автоизвлечение времени таймера (в секундах) из текста шага (RU и EN)
  static int? extractTimerSeconds(String text) {
    final lower = text.toLowerCase().replaceAll('ё', 'е');

    // Составной формат: "1 час 20 минут" / "1 hour 30 mins"
    final compoundRu = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:час\w*|ч\.?)\s*(\d+)\s*(?:мин\w*|м\.?)',
    ).firstMatch(lower);
    if (compoundRu != null) {
      final h = _parseNum(compoundRu.group(1) ?? '0');
      final m = _parseNum(compoundRu.group(2) ?? '0');
      final sec = (h * 3600 + m * 60).round();
      if (sec > 0) return sec;
    }

    final compoundEn = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:hours?|hrs?)\s*(\d+)\s*(?:minutes?|mins?)',
    ).firstMatch(lower);
    if (compoundEn != null) {
      final h = _parseNum(compoundEn.group(1) ?? '0');
      final m = _parseNum(compoundEn.group(2) ?? '0');
      final sec = (h * 3600 + m * 60).round();
      if (sec > 0) return sec;
    }

    // Одиночный формат RU: "15 минут", "18-20 мин", "45 секунд", "1.5 часа"
    final singleRu = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:[-–—]\s*(\d+(?:[.,]\d+)?)\s*)?(час\w*|мин\w*|сек\w*)',
    ).firstMatch(lower);
    if (singleRu != null) {
      final first = _parseNum(singleRu.group(1) ?? '0');
      final second = singleRu.group(2) != null ? _parseNum(singleRu.group(2)!) : null;
      final value = second != null ? (first + second) / 2 : first;
      final unit = singleRu.group(3) ?? '';
      if (value > 0) {
        if (unit.startsWith('час')) return (value * 3600).round();
        if (unit.startsWith('мин')) return (value * 60).round();
        if (unit.startsWith('сек')) return value.round();
      }
    }

    // Одиночный формат EN: "15 minutes", "10-12 mins", "45 seconds", "1 hour"
    final singleEn = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:[-–—]\s*(\d+(?:[.,]\d+)?)\s*)?(hours?|hrs?|minutes?|mins?|seconds?|secs?)',
    ).firstMatch(lower);
    if (singleEn != null) {
      final first = _parseNum(singleEn.group(1) ?? '0');
      final second = singleEn.group(2) != null ? _parseNum(singleEn.group(2)!) : null;
      final value = second != null ? (first + second) / 2 : first;
      final unit = singleEn.group(3) ?? '';
      if (value > 0) {
        if (unit.startsWith('h')) return (value * 3600).round();
        if (unit.startsWith('m')) return (value * 60).round();
        if (unit.startsWith('s')) return value.round();
      }
    }

    return null;
  }

  /// Парсит строку ингредиента:
  /// - "200 г муки (просеянной)"
  /// - "Мука пшеничная — 200 г"
  /// - "1 1/2 tbsp olive oil (extra virgin)"
  /// - "Соль по вкусу"
  static Ingredient parseLine(String rawLine, {String? id}) {
    var line = rawLine.trim();
    line = line.replaceFirst(RegExp(r'^(?:[\-\•\*\–\—\·]|\d+[\.\)])\s+'), '').trim();

    // Извлекаем уточнение в скобках
    String? note;
    final parenMatch = RegExp(r'\(([^)]+)\)').firstMatch(line);
    if (parenMatch != null) {
      note = parenMatch.group(1)?.trim();
      line = line.replaceFirst(parenMatch.group(0)!, ' ').trim();
    }

    // Заменяем юникод-дроби (например "1½" -> "1 0.5")
    for (final entry in _unicodeFractions.entries) {
      line = line.replaceAll(entry.key, entry.value);
    }
    line = line.replaceAll(RegExp(r'\s+'), ' ').trim();

    // Вариант 1: "Название — 200 г" или "Название: 2 ст.л."
    final dashSplit = RegExp(r'^(.+?)\s*(?:—|–|:| - )\s*(.+)$').firstMatch(line);
    if (dashSplit != null) {
      final left = dashSplit.group(1)!.trim();
      final right = dashSplit.group(2)!.trim();
      final parsedRight = _parseQtyAndUnit(right);
      if (parsedRight != null) {
        return Ingredient(
          id: id ?? _uuid.v4(),
          name: _cleanName(left),
          amount: parsedRight.amount,
          unit: parsedRight.unit,
          note: note,
        );
      }
    }

    // Вариант 2: "200 г муки" / "1 1/2 tbsp olive oil" / "2 яйца"
    final leading = _parseLeadingQtyUnitName(line);
    if (leading != null) {
      return Ingredient(
        id: id ?? _uuid.v4(),
        name: _cleanName(leading.rest),
        amount: leading.amount,
        unit: leading.unit,
        note: note,
      );
    }

    // Вариант 3: "Соль по вкусу"
    final lower = line.toLowerCase();
    if (lower.contains('по вкусу') || lower.contains('to taste')) {
      final cleaned = line
          .replaceAll(RegExp(r'по вкусу|to taste', caseSensitive: false), '')
          .replaceAll(RegExp(r'[—–:\-]+$'), '')
          .trim();
      return Ingredient(
        id: id ?? _uuid.v4(),
        name: _cleanName(cleaned.isEmpty ? line : cleaned),
        amount: 0,
        unit: 'по вкусу',
        note: note,
      );
    }

    return Ingredient(
      id: id ?? _uuid.v4(),
      name: _cleanName(line),
      amount: 0,
      unit: 'по вкусу',
      note: note,
    );
  }

  /// Парсит пару ("мука", "200 г") из API вроде TheMealDB
  static Ingredient parseNameAndMeasure(
    String name,
    String measure, {
    String? id,
  }) {
    final cleanedName = _cleanName(name);
    var cleanedMeasure = measure.trim();
    for (final entry in _unicodeFractions.entries) {
      cleanedMeasure = cleanedMeasure.replaceAll(entry.key, entry.value);
    }
    final parsed = _parseQtyAndUnit(cleanedMeasure);
    if (parsed != null) {
      return Ingredient(
        id: id ?? _uuid.v4(),
        name: cleanedName,
        amount: parsed.amount,
        unit: parsed.unit,
      );
    }
    return Ingredient(
      id: id ?? _uuid.v4(),
      name: cleanedName,
      amount: 0,
      unit: cleanedMeasure.isEmpty ? 'по вкусу' : cleanedMeasure,
    );
  }

  static String normalizeUnit(String raw) {
    final lower = raw.trim().toLowerCase().replaceAll('ё', 'е');
    return _unitNormalization[lower] ?? raw.trim();
  }

  static _ParsedQtyUnit? _parseQtyAndUnit(String input) {
    final s = input.trim();
    if (s.isEmpty) return null;
    final lower = s.toLowerCase();
    if (lower == 'по вкусу' || lower == 'to taste') {
      return const _ParsedQtyUnit(0, 'по вкусу', '');
    }

    final match = _qtyRegex.firstMatch(s);
    if (match == null) return null;

    final amount = _parseQuantityToken(match.group(1)!);
    final rest = s.substring(match.end).trim();
    final extracted = _extractLeadingUnit(rest);
    return _ParsedQtyUnit(
      amount,
      extracted.unit.isEmpty ? 'шт' : extracted.unit,
      extracted.rest,
    );
  }

  static _ParsedQtyUnit? _parseLeadingQtyUnitName(String input) {
    final match = _qtyRegex.firstMatch(input);
    if (match == null) return null;

    final amount = _parseQuantityToken(match.group(1)!);
    final afterNum = input.substring(match.end).trim();
    if (afterNum.isEmpty) return null;

    final extracted = _extractLeadingUnit(afterNum);
    if (extracted.rest.isEmpty) return null;

    return _ParsedQtyUnit(
      amount,
      extracted.unit.isEmpty ? 'шт' : extracted.unit,
      extracted.rest,
    );
  }

  static final RegExp _qtyRegex = RegExp(
    r'^(\d+\s+\d+\s*/\s*\d+|\d+\s*/\s*\d+|\d+(?:[.,]\d+)?\s*[-–—]\s*\d+(?:[.,]\d+)?|\d+\s+0\.\d+|\d+(?:[.,]\d+)?)',
  );

  static double _parseQuantityToken(String token) {
    final s = token.trim();
    // Диапазон "2-3" -> 2.5
    final rangeMatch =
        RegExp(r'^(\d+(?:[.,]\d+)?)\s*[-–—]\s*(\d+(?:[.,]\d+)?)$').firstMatch(s);
    if (rangeMatch != null) {
      return (_parseNum(rangeMatch.group(1)!) + _parseNum(rangeMatch.group(2)!)) / 2;
    }
    // Смешанная дробь "1 1/2"
    final mixedMatch = RegExp(r'^(\d+)\s+(\d+)\s*/\s*(\d+)$').firstMatch(s);
    if (mixedMatch != null) {
      final whole = double.tryParse(mixedMatch.group(1)!) ?? 0;
      final num = double.tryParse(mixedMatch.group(2)!) ?? 0;
      final den = double.tryParse(mixedMatch.group(3)!) ?? 1;
      return whole + (den != 0 ? num / den : 0);
    }
    // Смешанная юникод-дробь "1 0.5"
    final mixedDecMatch = RegExp(r'^(\d+)\s+(0\.\d+)$').firstMatch(s);
    if (mixedDecMatch != null) {
      return _parseNum(mixedDecMatch.group(1)!) + _parseNum(mixedDecMatch.group(2)!);
    }
    // Простая дробь "1/2"
    final fracMatch = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(s);
    if (fracMatch != null) {
      final num = double.tryParse(fracMatch.group(1)!) ?? 0;
      final den = double.tryParse(fracMatch.group(2)!) ?? 1;
      return den != 0 ? num / den : 0;
    }
    return _parseNum(s);
  }

  static double _parseNum(String s) =>
      double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

  static _UnitSplit _extractLeadingUnit(String text) {
    final lower = text.toLowerCase();
    // Проверяем от самых длинных ключей к коротким
    final sortedKeys = _unitNormalization.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));

    for (final key in sortedKeys) {
      if (lower.startsWith(key)) {
        final afterIdx = key.length;
        if (afterIdx == lower.length ||
            RegExp(r'[\s,\.]').hasMatch(lower[afterIdx])) {
          final rest = text.substring(afterIdx).replaceFirst(RegExp(r'^[\.\s,]+'), '');
          return _UnitSplit(_unitNormalization[key]!, rest);
        }
      }
    }
    return _UnitSplit('', text);
  }

  static String _cleanName(String raw) {
    var cleaned = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    cleaned = cleaned.replaceAll(RegExp(r'^[,;:\-\—\–]+\s*'), '');
    cleaned = cleaned.replaceAll(RegExp(r'\s*[,;:\-\—\–]+$'), '');
    if (cleaned.isEmpty) return 'Ингредиент';
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }
}

class _ParsedQtyUnit {
  final double amount;
  final String unit;
  final String rest;
  const _ParsedQtyUnit(this.amount, this.unit, this.rest);
}

class _UnitSplit {
  final String unit;
  final String rest;
  const _UnitSplit(this.unit, this.rest);
}
