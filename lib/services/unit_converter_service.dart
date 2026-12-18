import '../data/nutrition_database.dart';
import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import 'nutrition_service.dart';

/// Результат пересчёта количества и единицы для отображения (Metric <-> US/Imperial)
class ConvertedMeasure {
  final double amount;
  final String unit;
  final String displayAmount;

  const ConvertedMeasure({
    required this.amount,
    required this.unit,
    required this.displayAmount,
  });
}

/// Умный конвертер мер (г/мл/°C <-> cups/tbsp/tsp/oz/°F) на основе плотностей из NutritionDatabase
/// + офлайн-определитель языка рецепта и словарный перевод ингредиентов (RU <-> EN).
abstract final class UnitConverterService {
  static const List<String> editorUnitsRu = [
    'г',
    'кг',
    'мл',
    'л',
    'шт',
    'ст.л.',
    'ч.л.',
    'стакан',
    'зубчик',
    'щепотка',
    'пучок',
    'банк',
    'по вкусу',
    'oz',
    'lb',
  ];

  static const List<String> editorUnitsEn = [
    'g',
    'kg',
    'ml',
    'L',
    'oz',
    'lb',
    'cup',
    'tbsp',
    'tsp',
    'pcs',
    'clove',
    'pinch',
    'bunch',
    'can',
    'to taste',
  ];

  static List<String> editorUnitsForLocale(String localeCode) =>
      localeCode == 'en' ? editorUnitsEn : editorUnitsRu;

  static String defaultUnitForLocale(String localeCode) =>
      localeCode == 'en' ? 'g' : 'г';

  static const Map<String, String> _unitToEn = {
    'г': 'g',
    'гр': 'g',
    'гр.': 'g',
    'g': 'g',
    'gr': 'g',
    'кг': 'kg',
    'kg': 'kg',
    'мл': 'ml',
    'ml': 'ml',
    'л': 'L',
    'l': 'L',
    'шт': 'pcs',
    'шт.': 'pcs',
    'pcs': 'pcs',
    'pc': 'pcs',
    'ч.л.': 'tsp',
    'ч.л': 'tsp',
    'ч л': 'tsp',
    'tsp': 'tsp',
    'ст.л.': 'tbsp',
    'ст.л': 'tbsp',
    'ст л': 'tbsp',
    'tbsp': 'tbsp',
    'стакан': 'cup',
    'стакана': 'cup',
    'стаканов': 'cup',
    'cup': 'cup',
    'cups': 'cup',
    'зубчик': 'clove',
    'зуб.': 'clove',
    'зуб': 'clove',
    'clove': 'clove',
    'щепотка': 'pinch',
    'щепотки': 'pinch',
    'pinch': 'pinch',
    'пучок': 'bunch',
    'пучка': 'bunch',
    'bunch': 'bunch',
    'банк': 'can',
    'банка': 'can',
    'can': 'can',
    'кап.': 'drops',
    'см': 'cm',
    'oz': 'oz',
    'lb': 'lb',
    'по вкусу': 'to taste',
    'to taste': 'to taste',
  };

  static const Map<String, String> _unitToRu = {
    'г': 'г',
    'гр': 'г',
    'гр.': 'г',
    'g': 'г',
    'gr': 'г',
    'кг': 'кг',
    'kg': 'кг',
    'мл': 'мл',
    'ml': 'мл',
    'л': 'л',
    'l': 'л',
    'шт': 'шт',
    'шт.': 'шт',
    'pcs': 'шт',
    'pc': 'шт',
    'ч.л.': 'ч.л.',
    'ч.л': 'ч.л.',
    'tsp': 'ч.л.',
    'ст.л.': 'ст.л.',
    'ст.л': 'ст.л.',
    'tbsp': 'ст.л.',
    'стакан': 'стакан',
    'cup': 'стакан',
    'cups': 'стакан',
    'зубчик': 'зубчик',
    'clove': 'зубчик',
    'щепотка': 'щепотка',
    'pinch': 'щепотка',
    'пучок': 'пучок',
    'bunch': 'пучок',
    'банк': 'банк',
    'банка': 'банк',
    'can': 'банк',
    'drops': 'кап.',
    'cm': 'см',
    'oz': 'oz',
    'lb': 'lb',
    'по вкусу': 'по вкусу',
    'to taste': 'по вкусу',
  };

  /// Определить основной язык текста рецепта ('ru' | 'en' | 'other')
  static String detectRecipeLanguage(Recipe recipe) {
    final buf = StringBuffer()
      ..write(recipe.title)
      ..write(' ')
      ..write(recipe.description)
      ..write(' ');
    for (final i in recipe.ingredients) {
      buf.write(i.name);
      buf.write(' ');
    }
    for (final s in recipe.steps) {
      buf.write(s.instruction);
      buf.write(' ');
    }
    final text = buf.toString();
    final cyrillic = RegExp(r'[а-яА-ЯёЁ]').allMatches(text).length;
    final latin = RegExp(r'[a-zA-Z]').allMatches(text).length;
    if (cyrillic == 0 && latin == 0) return 'ru';
    if (cyrillic >= latin) return 'ru';
    return 'en';
  }

  /// Нужен ли перевод рецепта относительно выбранного языка приложения
  static bool needsTranslation(Recipe recipe, String targetLocale) {
    final target = AppSettings.normalizeLocaleCode(targetLocale);
    final detected = detectRecipeLanguage(recipe);
    return detected != target;
  }

  /// Локализовать подпись единицы измерения для отображения
  static String localizeUnit(String unit, String localeCode) {
    final low = unit.trim().toLowerCase();
    if (low.isEmpty) return '';
    if (localeCode == 'en') {
      return _unitToEn[low] ?? unit;
    }
    return _unitToRu[low] ?? unit;
  }

  /// Конвертировать количество и единицу ингредиента в целевую систему мер (Metric <-> US/Imperial)
  static ConvertedMeasure convertIngredient({
    required Ingredient ingredient,
    required double scaledAmount,
    required MeasurementSystem targetSystem,
    required String localeCode,
    NutritionService? nutritionService,
  }) {
    final rawUnit = ingredient.unit.trim();
    final low = rawUnit.toLowerCase();
    if (scaledAmount <= 0 || low == 'по вкусу' || low == 'to taste') {
      return ConvertedMeasure(
        amount: 0,
        unit: localizeUnit(rawUnit, localeCode),
        displayAmount: '',
      );
    }

    final service = nutritionService ?? NutritionService();
    final entry = service.findEntry(ingredient.name);
    final density = (entry?.densityGPerMl ?? 1.0).clamp(0.25, 2.5);
    final tbspG = entry?.tablespoonGrams ?? (15.0 * density);
    final tspG = entry?.teaspoonGrams ?? (5.0 * density);
    final cupMl = 240.0;
    final cupG = cupMl * density;

    if (targetSystem == MeasurementSystem.metric) {
      // Перевод US/Imperial -> Metric
      switch (low) {
        case 'cup':
        case 'cups':
        case 'стакан':
          if (_isLiquid(entry, ingredient.name)) {
            final ml = scaledAmount * cupMl;
            return _formatMetricLiquid(ml, localeCode);
          }
          final g = scaledAmount * cupG;
          return _formatMetricWeight(g, localeCode);
        case 'oz':
          return _formatMetricWeight(scaledAmount * 28.35, localeCode);
        case 'lb':
          return _formatMetricWeight(scaledAmount * 453.59, localeCode);
        case 'fl oz':
          return _formatMetricLiquid(scaledAmount * 29.57, localeCode);
        default:
          return ConvertedMeasure(
            amount: scaledAmount,
            unit: localizeUnit(rawUnit, localeCode),
            displayAmount: _formatCleanNumber(scaledAmount),
          );
      }
    }

    // Перевод Metric -> US / Imperial (cups / tbsp / tsp / oz / lb)
    if (low == 'г' || low == 'гр' || low == 'g' || low == 'кг' || low == 'kg') {
      final grams = (low == 'кг' || low == 'kg')
          ? scaledAmount * 1000.0
          : scaledAmount;
      return _gramsToImperial(
        grams: grams,
        cupG: cupG,
        tbspG: tbspG,
        tspG: tspG,
        preferWeight: _preferWeightOzLb(entry, ingredient.name),
      );
    }

    if (low == 'мл' || low == 'ml' || low == 'л' || low == 'l') {
      final ml = (low == 'л' || low == 'l')
          ? scaledAmount * 1000.0
          : scaledAmount;
      return _mlToImperial(ml);
    }

    // Остальные единицы (шт, ч.л., ст.л., стакан, щепотка и т.д.) просто локализуем под EN/US
    return ConvertedMeasure(
      amount: scaledAmount,
      unit: _unitToEn[low] ?? rawUnit,
      displayAmount: _formatCulinaryFraction(scaledAmount),
    );
  }

  static bool _isLiquid(NutritionDbEntry? entry, String name) {
    final low = name.toLowerCase();
    const liquidHints = [
      'вода', 'water', 'молоко', 'milk', 'сливки', 'cream', 'масло растит',
      'oil', 'уксус', 'vinegar', 'вино', 'wine', 'бульон', 'broth', 'stock',
      'сок', 'juice', 'соус', 'sauce', 'мирин', 'mirin', 'саке', 'sake',
      'кефир', 'йогурт', 'кокосовое молоко',
    ];
    if (liquidHints.any(low.contains)) return true;
    final cat = (entry?.category ?? '').toLowerCase();
    return cat.contains('напит') || cat.contains('масла');
  }

  static bool _preferWeightOzLb(NutritionDbEntry? entry, String name) {
    final cat = (entry?.category ?? '').toLowerCase();
    if (cat.contains('мясо') || cat.contains('рыба')) return true;
    final low = name.toLowerCase();
    const weightHints = [
      'говяд', 'свин', 'куриц', 'индейк', 'рыб', 'лосос', 'креветк',
      'beef', 'pork', 'chicken', 'salmon', 'shrimp', 'steak', 'филе',
      'фарш', 'баклажан', 'картоф', 'цуккини', 'zucchini', 'mushroom', 'гриб',
    ];
    return weightHints.any(low.contains);
  }

  static ConvertedMeasure _gramsToImperial({
    required double grams,
    required double cupG,
    required double tbspG,
    required double tspG,
    required bool preferWeight,
  }) {
    // Для мяса/рыбы/крупных овощей в США используют oz и lb, а не cups
    if (preferWeight) {
      final oz = grams / 28.3495;
      if (oz >= 16.0) {
        final lb = grams / 453.592;
        return ConvertedMeasure(
          amount: lb,
          unit: 'lb',
          displayAmount: _formatCulinaryFraction(lb),
        );
      }
      return ConvertedMeasure(
        amount: oz,
        unit: 'oz',
        displayAmount: _formatCleanNumber(oz),
      );
    }

    // Для сыпучих/специй/соусов: tsp -> tbsp -> cups
    if (grams < tbspG * 0.85) {
      final tsp = grams / tspG;
      return ConvertedMeasure(
        amount: tsp,
        unit: 'tsp',
        displayAmount: _formatCulinaryFraction(tsp),
      );
    }
    if (grams < cupG * 0.22) {
      final tbsp = grams / tbspG;
      return ConvertedMeasure(
        amount: tbsp,
        unit: 'tbsp',
        displayAmount: _formatCulinaryFraction(tbsp),
      );
    }
    final cups = grams / cupG;
    return ConvertedMeasure(
      amount: cups,
      unit: cups > 1.05 ? 'cups' : 'cup',
      displayAmount: _formatCulinaryFraction(cups),
    );
  }

  static ConvertedMeasure _mlToImperial(double ml) {
    if (ml < 12) {
      final tsp = ml / 5.0;
      return ConvertedMeasure(
        amount: tsp,
        unit: 'tsp',
        displayAmount: _formatCulinaryFraction(tsp),
      );
    }
    if (ml < 55) {
      final tbsp = ml / 15.0;
      return ConvertedMeasure(
        amount: tbsp,
        unit: 'tbsp',
        displayAmount: _formatCulinaryFraction(tbsp),
      );
    }
    final cups = ml / 240.0;
    return ConvertedMeasure(
      amount: cups,
      unit: cups > 1.05 ? 'cups' : 'cup',
      displayAmount: _formatCulinaryFraction(cups),
    );
  }

  static ConvertedMeasure _formatMetricWeight(double grams, String localeCode) {
    if (grams >= 1000) {
      final kg = grams / 1000.0;
      return ConvertedMeasure(
        amount: kg,
        unit: localeCode == 'en' ? 'kg' : 'кг',
        displayAmount: _formatCleanNumber(kg),
      );
    }
    final rounded = grams >= 20 ? (grams / 5).round() * 5.0 : grams;
    return ConvertedMeasure(
      amount: rounded,
      unit: localeCode == 'en' ? 'g' : 'г',
      displayAmount: _formatCleanNumber(rounded),
    );
  }

  static ConvertedMeasure _formatMetricLiquid(double ml, String localeCode) {
    if (ml >= 1000) {
      final liters = ml / 1000.0;
      return ConvertedMeasure(
        amount: liters,
        unit: localeCode == 'en' ? 'L' : 'л',
        displayAmount: _formatCleanNumber(liters),
      );
    }
    final rounded = ml >= 20 ? (ml / 5).round() * 5.0 : ml;
    return ConvertedMeasure(
      amount: rounded,
      unit: localeCode == 'en' ? 'ml' : 'мл',
      displayAmount: _formatCleanNumber(rounded),
    );
  }

  /// Конвертация температур в тексте шага (°C <-> °F)
  static String convertStepTemperatures(
    String text,
    MeasurementSystem targetSystem,
  ) {
    if (targetSystem == MeasurementSystem.imperial) {
      return text.replaceAllMapped(
        RegExp(r'(\d{2,3})\s*(?:°\s*[CС]|градус\w*\s*[CС]?)', caseSensitive: false),
        (m) {
          final c = int.tryParse(m.group(1) ?? '');
          if (c == null || c < 40 || c > 320) return m.group(0)!;
          final f = ((c * 9 / 5 + 32) / 5).round() * 5;
          return '$f°F ($c°C)';
        },
      );
    }
    return text.replaceAllMapped(
      RegExp(r'(\d{3})\s*°\s*F\b', caseSensitive: false),
      (m) {
        final f = int.tryParse(m.group(1) ?? '');
        if (f == null || f < 100 || f > 600) return m.group(0)!;
        final c = (((f - 32) * 5 / 9) / 5).round() * 5;
        return '$c°C ($f°F)';
      },
    );
  }

  /// Офлайн-перевод ингредиентов и единиц рецепта по двуязычной базе NutritionDatabase (RU <-> EN).
  /// Используется мгновенно без ИИ-ключа (или когда ИИ недоступен).
  static Recipe translateIngredientsOffline(
    Recipe recipe, {
    required String targetLocale,
    NutritionService? nutritionService,
  }) {
    final target = AppSettings.normalizeLocaleCode(targetLocale);
    final service = nutritionService ?? NutritionService();

    final translatedIngredients = recipe.ingredients.map((ing) {
      final entry = service.findEntry(ing.name);
      String nextName = ing.name;
      if (entry != null) {
        if (target == 'en') {
          final enAlias = entry.aliases.firstWhere(
            (a) => RegExp(r'^[a-zA-Z0-9\s\-(),.%]+$').hasMatch(a.trim()),
            orElse: () => '',
          );
          if (enAlias.isNotEmpty) {
            nextName = _capitalize(enAlias.trim());
          }
        } else {
          if (RegExp(r'[а-яА-ЯёЁ]').hasMatch(entry.canonicalName)) {
            nextName = entry.canonicalName;
          }
        }
      }
      final nextUnit = localizeUnit(ing.unit, target);
      final nextNote = _translateNoteOffline(ing.note, target);
      return ing.copyWith(name: nextName, unit: nextUnit, note: nextNote);
    }).toList();

    final translatedSteps = recipe.steps
        .map((st) => RecipeStep(
              id: st.id,
              order: st.order,
              instruction: st.instruction,
              timerSeconds: st.timerSeconds,
              tip: st.tip,
              section: st.section,
            ))
        .toList();

    return recipe.copyWith(
      ingredients: translatedIngredients,
      steps: translatedSteps,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  static const Map<String, String> _notesRuToEn = {
    'по вкусу': 'to taste',
    'для подачи': 'for serving',
    'к подаче': 'for serving',
    'заготовка': 'prep',
    'п/ф': 'prep',
    'по желанию': 'optional',
    'опционально': 'optional',
    'мелко нарезать': 'finely chopped',
    'мелко порубить': 'finely chopped',
    'нарезать кубиком': 'diced',
    'нарезать соломкой': 'julienned',
    'натереть': 'grated',
    'тёртый': 'grated',
    'тёртая': 'grated',
    'на крупной тёрке': 'coarsely grated',
    'на мелкой тёрке': 'finely grated',
    'комнатной температуры': 'room temperature',
    'охлаждённый': 'chilled',
    'охлаждённая': 'chilled',
    'охлаждённое': 'chilled',
    'холодная': 'cold',
    'холодный': 'cold',
    'тёплая': 'warm',
    'тёплый': 'warm',
    'кипяток': 'boiling water',
    'растопить': 'melted',
    'растопленное': 'melted',
    'размягчённое': 'softened',
    'очищенный': 'peeled',
    'очищенная': 'peeled',
    'свежий': 'fresh',
    'свежая': 'fresh',
    'молотый': 'ground',
    'измельчить': 'crushed',
    'для жарки': 'for frying',
    'для смазывания': 'for greasing',
    'для декора': 'for garnish',
    'для украшения': 'for garnish',
  };

  static final Map<String, String> _notesEnToRu = {
    'to taste': 'по вкусу',
    'for serving': 'для подачи',
    'prep': 'заготовка',
    'optional': 'по желанию',
    'finely chopped': 'мелко нарезать',
    'chopped': 'нарезать',
    'diced': 'нарезать кубиком',
    'sliced': 'нарезать ломтиками',
    'julienned': 'нарезать соломкой',
    'grated': 'натереть',
    'coarsely grated': 'на крупной тёрке',
    'finely grated': 'на мелкой тёрке',
    'room temperature': 'комнатной температуры',
    'chilled': 'охлаждённый',
    'cold': 'холодный',
    'warm': 'тёплый',
    'boiling water': 'кипяток',
    'melted': 'растопленное',
    'softened': 'размягчённое',
    'peeled': 'очищенный',
    'fresh': 'свежий',
    'ground': 'молотый',
    'crushed': 'измельчить',
    'for frying': 'для жарки',
    'for greasing': 'для смазывания',
    'for garnish': 'для украшения',
  };

  static String? _translateNoteOffline(String? note, String targetLocale) {
    if (note == null || note.trim().isEmpty) return note;
    final trimmed = note.trim();
    final low = trimmed.toLowerCase();
    final dict = targetLocale == 'en' ? _notesRuToEn : _notesEnToRu;
    if (dict.containsKey(low)) {
      return dict[low];
    }
    var updated = trimmed;
    for (final entry in dict.entries) {
      final re = RegExp(RegExp.escape(entry.key), caseSensitive: false);
      if (re.hasMatch(updated)) {
        updated = updated.replaceAll(re, entry.value);
      }
    }
    return updated;
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  static String _formatCleanNumber(double value) {
    if ((value - value.roundToDouble()).abs() < 0.05) {
      return value.round().toString();
    }
    return value.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
  }

  static String _formatCulinaryFraction(double value) {
    if (value <= 0) return '0';
    final whole = value.floor();
    final frac = value - whole;

    // Ближайшая кулинарная дробь (0, 1/8, 1/4, 1/3, 1/2, 2/3, 3/4, 1)
    const stops = [
      (0.0, ''),
      (0.125, '⅛'),
      (0.25, '¼'),
      (0.333, '⅓'),
      (0.5, '½'),
      (0.667, '⅔'),
      (0.75, '¾'),
      (1.0, '1'),
    ];
    var best = stops.first;
    var bestDist = (frac - best.$1).abs();
    for (final s in stops.skip(1)) {
      final d = (frac - s.$1).abs();
      if (d < bestDist) {
        best = s;
        bestDist = d;
      }
    }
    if (best.$2 == '1') {
      return '${whole + 1}';
    }
    if (whole == 0) {
      return best.$2.isEmpty ? '⅛' : best.$2;
    }
    return best.$2.isEmpty ? '$whole' : '$whole ${best.$2}';
  }
}
