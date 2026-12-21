import '../data/nutrition_database.dart';
import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import 'ai_service.dart';

/// Движок офлайн-расчёта КБЖУ с конвертацией единиц, рекурсией по ЗАГОТОВКАМ и ИИ-фолбэком
class NutritionService {
  final AiService _aiService;
  final Map<String, NutritionInfo> _customPer100g = {};

  NutritionService({AiService? aiService}) : _aiService = aiService ?? AiService();

  Map<String, NutritionInfo> get customEntries => Map.unmodifiable(_customPer100g);

  void loadCustomEntries(Map<String, NutritionInfo> entries) {
    _customPer100g
      ..clear()
      ..addAll(entries.map((k, v) => MapEntry(normalizeName(k), v)));
  }

  void setCustomEntry(String ingredientName, NutritionInfo per100g) {
    _customPer100g[normalizeName(ingredientName)] = per100g;
  }

  /// Конвертация количества и единицы измерения в граммы
  double convertToGrams(
    double amount,
    String unit, {
    NutritionDbEntry? entry,
    double? subRecipeServingGrams,
  }) {
    if (amount <= 0) return 0;
    final u = unit.trim().toLowerCase().replaceAll('ё', 'е');
    final density = entry?.densityGPerMl ?? 1.0;

    switch (u) {
      case 'г':
      case 'гр':
      case 'гр.':
      case 'g':
      case 'gram':
      case 'grams':
        return amount;
      case 'кг':
      case 'kg':
        return amount * 1000.0;
      case 'мл':
      case 'ml':
        return amount * density;
      case 'л':
      case 'l':
        return amount * 1000.0 * density;
      case 'ст.л.':
      case 'ст.л':
      case 'ст л':
      case 'tbsp':
        return amount * (entry?.tablespoonGrams ?? (15.0 * density));
      case 'ч.л.':
      case 'ч.л':
      case 'ч л':
      case 'tsp':
        return amount * (entry?.teaspoonGrams ?? (5.0 * density));
      case 'стакан':
      case 'ст':
      case 'cup':
        return amount * 240.0 * density;
      case 'шт':
      case 'шт.':
      case 'pcs':
      case 'piece':
      case 'порц':
      case 'порция':
        if (subRecipeServingGrams != null && subRecipeServingGrams > 0) {
          return amount * subRecipeServingGrams;
        }
        return amount * (entry?.averagePieceGrams ?? 80.0);
      case 'зубчик':
      case 'зуб':
      case 'зуб.':
      case 'clove':
        return amount * 5.0;
      case 'щепотка':
      case 'pinch':
        return amount * 1.0;
      case 'пучок':
      case 'bunch':
        return amount * 40.0;
      case 'банк':
      case 'банка':
      case 'can':
        return amount * 400.0;
      case 'oz':
        return amount * 28.3495;
      case 'lb':
        return amount * 453.592;
      case 'по вкусу':
      case 'to taste':
      case '':
        return 0.0;
      default:
        return amount;
    }
  }

  /// Предвычисленный индекс базы продуктов (перестраивается только при изменении размера allEntries)
  static int _indexedEntryCount = -1;
  static final Map<String, NutritionDbEntry> _exactIndex = {};
  static final List<({NutritionDbEntry entry, List<({String text, Set<String> tokens})> candidates})>
      _indexedEntries = [];
  static final Map<String, NutritionDbEntry?> _findEntryCache = {};

  static void _ensureIndexBuilt() {
    final entries = NutritionDatabase.allEntries;
    if (_indexedEntryCount == entries.length) return;
    _indexedEntryCount = entries.length;
    _exactIndex.clear();
    _indexedEntries.clear();
    _findEntryCache.clear();

    for (final entry in entries) {
      final candList = <({String text, Set<String> tokens})>[];
      final seen = <String>{};

      void addCandidate(String raw) {
        final norm = normalizeName(raw);
        if (norm.isEmpty || !seen.add(norm)) return;
        _exactIndex.putIfAbsent(norm, () => entry);
        candList.add((text: norm, tokens: _tokenize(norm)));
      }

      addCandidate(entry.canonicalName);
      for (final alias in entry.aliases) {
        addCandidate(alias);
      }
      _indexedEntries.add((entry: entry, candidates: candList));
    }
  }

  /// Поиск продукта во встроенном справочнике (RU/EN + нечёткое сопоставление токенов с O(1)-индексом и кэшем)
  NutritionDbEntry? findEntry(String ingredientName) {
    final normalized = normalizeName(ingredientName);
    if (normalized.isEmpty) return null;

    _ensureIndexBuilt();

    // 0. Мгновенный кэш уже встречавшихся ингредиентов
    if (_findEntryCache.containsKey(normalized)) {
      return _findEntryCache[normalized];
    }

    // 1. Точное совпадение за O(1)
    final exact = _exactIndex[normalized];
    if (exact != null) {
      _findEntryCache[normalized] = exact;
      return exact;
    }

    // 2. Все значимые токены совпадают или наилучшее подстрочное совпадение (по предвычисленному индексу)
    final queryTokens = _tokenize(normalized);
    NutritionDbEntry? bestMatch;
    int bestScore = 0;

    for (final indexed in _indexedEntries) {
      for (final cand in indexed.candidates) {
        final candidate = cand.text;
        int score = 0;
        if (normalized.contains(candidate) && candidate.length >= 3) {
          score = 60 + candidate.length * 2;
        } else if (candidate.contains(normalized) && normalized.length >= 3) {
          score = 50 + normalized.length * 2;
        } else if (cand.tokens.isNotEmpty && queryTokens.isNotEmpty) {
          var overlap = 0;
          for (final tok in cand.tokens) {
            if (queryTokens.contains(tok)) overlap++;
          }
          if (overlap >= 2 || overlap == cand.tokens.length) {
            score = overlap * 35;
          }
        }
        if (score > bestScore) {
          bestScore = score;
          bestMatch = indexed.entry;
        }
      }
    }

    final result = bestScore >= 35 ? bestMatch : null;
    if (_findEntryCache.length > 2000) {
      _findEntryCache.clear();
    }
    _findEntryCache[normalized] = result;
    return result;
  }

  /// Поиск продуктов для автодополнения в редакторе и на экране «База продуктов»
  List<NutritionDbEntry> searchDatabase(String query, {String? category}) {
    final q = normalizeName(query);
    _ensureIndexBuilt();
    final results = <NutritionDbEntry>[];
    for (final indexed in _indexedEntries) {
      final entry = indexed.entry;
      if (category != null && category.isNotEmpty && entry.category != category) {
        continue;
      }
      if (q.isEmpty) {
        results.add(entry);
        continue;
      }
      var matched = false;
      for (final cand in indexed.candidates) {
        if (cand.text.contains(q)) {
          matched = true;
          break;
        }
      }
      if (matched) results.add(entry);
    }
    return results;
  }

  /// Полный расчёт КБЖУ рецепта с рекурсивным раскрытием ЗАГОТОВОК, защитой от циклов и общим кэшем ПФ
  NutritionCalculationResult calculateRecipeNutrition(
    Recipe recipe,
    Map<String, Recipe> allRecipesById, {
    Set<String>? visitedIds,
    Map<String, NutritionCalculationResult>? sharedCache,
  }) {
    if (sharedCache != null && visitedIds == null) {
      final cached = sharedCache[recipe.id];
      if (cached != null) return cached;
    }

    final visited = <String>{...?visitedIds, recipe.id};

    double rawWeightGrams = 0;
    double nettoWeightGrams = 0;
    double cookedWeightGrams = 0;
    NutritionInfo accumulated = NutritionInfo.zero;
    int matched = 0;
    int unmatched = 0;
    final unmatchedNames = <String>[];
    bool hasCycle = false;

    double applyColdLoss(double brutto, Ingredient ing) {
      if (ing.coldLossPercent == 0.0) return brutto;
      final factor = (1.0 - ing.coldLossPercent / 100.0).clamp(0.05, 5.0);
      return brutto * factor;
    }

    double applyHotLoss(double netto, Ingredient ing) {
      if (ing.hotLossPercent == 0.0) return netto;
      // Положительный % = ужарка (например +28%), отрицательный % = привар крупы/пасты (например -150%)
      final factor = (1.0 - ing.hotLossPercent / 100.0).clamp(0.1, 6.0);
      return netto * factor;
    }

    for (final ingredient in recipe.ingredients) {
      // Ветка А: Вложенная заготовка (субрецепт)
      if (ingredient.isSubRecipe) {
        final subId = ingredient.subRecipeId!;
        if (visited.contains(subId)) {
          hasCycle = true;
          continue;
        }
        final subRecipe = allRecipesById[subId];
        if (subRecipe != null) {
          final subResult = sharedCache?[subId] ??
              calculateRecipeNutrition(
                subRecipe,
                allRecipesById,
                visitedIds: visited,
                sharedCache: sharedCache,
              );
          if (sharedCache != null && !subResult.hasCircularSubRecipe) {
            sharedCache[subId] = subResult;
          }
          if (subResult.hasCircularSubRecipe) hasCycle = true;
          final subServingGrams = subRecipe.servings > 0
              ? subResult.effectiveYieldGrams / subRecipe.servings
              : subResult.effectiveYieldGrams;
          final brutto = convertToGrams(
            ingredient.amount,
            ingredient.unit,
            subRecipeServingGrams: subServingGrams,
          );
          final netto = applyColdLoss(brutto, ingredient);
          final cooked = applyHotLoss(netto, ingredient);
          rawWeightGrams += brutto;
          nettoWeightGrams += netto;
          cookedWeightGrams += cooked;
          accumulated = accumulated + subResult.per100g.scale(netto / 100.0);
          matched++;
          continue;
        }
      }

      // Ветка Б: Ручное КБЖУ прямо на ингредиенте
      if (ingredient.nutritionPer100gOverride != null) {
        final entry = findEntry(ingredient.name);
        final brutto =
            convertToGrams(ingredient.amount, ingredient.unit, entry: entry);
        final netto = applyColdLoss(brutto, ingredient);
        final cooked = applyHotLoss(netto, ingredient);
        rawWeightGrams += brutto;
        nettoWeightGrams += netto;
        cookedWeightGrams += cooked;
        accumulated =
            accumulated + ingredient.nutritionPer100gOverride!.scale(netto / 100.0);
        matched++;
        continue;
      }

      // Ветка В: Пользовательский словарь / ИИ-кэш
      final normName = normalizeName(ingredient.name);
      final customInfo = _customPer100g[normName];
      if (customInfo != null) {
        final brutto = convertToGrams(ingredient.amount, ingredient.unit);
        final netto = applyColdLoss(brutto, ingredient);
        final cooked = applyHotLoss(netto, ingredient);
        rawWeightGrams += brutto;
        nettoWeightGrams += netto;
        cookedWeightGrams += cooked;
        accumulated = accumulated + customInfo.scale(netto / 100.0);
        matched++;
        continue;
      }

      // Ветка Г: Встроенная база 160+ продуктов
      final entry = findEntry(ingredient.name);
      final brutto =
          convertToGrams(ingredient.amount, ingredient.unit, entry: entry);
      final netto = applyColdLoss(brutto, ingredient);
      final cooked = applyHotLoss(netto, ingredient);
      rawWeightGrams += brutto;
      nettoWeightGrams += netto;
      cookedWeightGrams += cooked;

      if (entry != null) {
        accumulated = accumulated + entry.per100g.scale(netto / 100.0);
        matched++;
      } else if (brutto > 0 || ingredient.amount > 0) {
        unmatched++;
        unmatchedNames.add(ingredient.name);
      }
    }

    final effectiveYield = (recipe.targetYieldGrams != null &&
            recipe.targetYieldGrams! > 0)
        ? recipe.targetYieldGrams!
        : cookedWeightGrams;
    final safeServings = recipe.servings > 0 ? recipe.servings : 1;

    // Если повар задал ручное КБЖУ на 100 г для всего рецепта
    if (recipe.manualNutritionOverride != null) {
      final manualPer100 = recipe.manualNutritionOverride!;
      final total = effectiveYield > 0
          ? manualPer100.scale(effectiveYield / 100.0)
          : manualPer100;
      return NutritionCalculationResult(
        total: total,
        per100g: manualPer100,
        perServing: total.scale(1 / safeServings),
        totalRawWeightGrams: rawWeightGrams,
        totalNettoWeightGrams: nettoWeightGrams,
        totalCookedWeightGrams: cookedWeightGrams,
        effectiveYieldGrams: effectiveYield,
        matchedIngredientsCount: matched,
        unmatchedIngredientsCount: unmatched,
        unmatchedNames: unmatchedNames,
        isManualOverride: true,
        hasCircularSubRecipe: hasCycle,
      );
    }

    final per100g = effectiveYield > 0
        ? accumulated.scale(100.0 / effectiveYield)
        : NutritionInfo.zero;
    final perServing = accumulated.scale(1.0 / safeServings);

    return NutritionCalculationResult(
      total: accumulated,
      per100g: per100g,
      perServing: perServing,
      totalRawWeightGrams: rawWeightGrams,
      totalNettoWeightGrams: nettoWeightGrams,
      totalCookedWeightGrams: cookedWeightGrams,
      effectiveYieldGrams: effectiveYield,
      matchedIngredientsCount: matched,
      unmatchedIngredientsCount: unmatched,
      unmatchedNames: unmatchedNames,
      hasCircularSubRecipe: hasCycle,
    );
  }

  /// Расчёт веса одного ингредиента в граммах (для отображения и масштабирования)
  double estimateIngredientGrams(
    Ingredient ingredient,
    Map<String, Recipe> allRecipesById,
  ) {
    if (ingredient.isSubRecipe) {
      final sub = allRecipesById[ingredient.subRecipeId!];
      if (sub != null) {
        final subRes = calculateRecipeNutrition(sub, allRecipesById);
        final servingG = sub.servings > 0
            ? subRes.effectiveYieldGrams / sub.servings
            : subRes.effectiveYieldGrams;
        return convertToGrams(
          ingredient.amount,
          ingredient.unit,
          subRecipeServingGrams: servingG,
        );
      }
    }
    final entry = findEntry(ingredient.name);
    return convertToGrams(ingredient.amount, ingredient.unit, entry: entry);
  }

  /// ИИ-фолбэк для нераспознанных ингредиентов
  Future<Map<String, NutritionInfo>> lookupMissingWithAi({
    required List<String> missingNames,
    required AppSettings settings,
  }) async {
    if (!settings.hasEffectiveAiAccess || missingNames.isEmpty) return {};
    final results = await _aiService.estimateNutritionForIngredients(
      ingredientNames: missingNames,
      settings: settings,
    );
    for (final entry in results.entries) {
      setCustomEntry(entry.key, entry.value);
    }
    return results;
  }

  static final RegExp _parenRegex = RegExp(r'\([^)]*\)');
  static final RegExp _nonWordRegex = RegExp(r'[^a-zа-я0-9%\s\-]');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');
  static final RegExp _tokenSplitRegex = RegExp(r'[\s\-]+');
  static final RegExp _combinedNoiseRegex = RegExp(
    '(?:^|(?<=[\\s\\-]))(?:${_noiseWords.map(RegExp.escape).join('|')})(?=\$|\\s|\\-)',
  );

  static String normalizeName(String raw) {
    var s = raw.toLowerCase().replaceAll('ё', 'е');
    s = s.replaceAll(_parenRegex, ' ');
    s = s.replaceAll(_nonWordRegex, ' ');
    s = s.replaceAll(_combinedNoiseRegex, ' ');
    return s.replaceAll(_multiSpaceRegex, ' ').trim();
  }

  static Set<String> _tokenize(String normalized) {
    return normalized
        .split(_tokenSplitRegex)
        .where((t) => t.length >= 3)
        .toSet();
  }

  static const List<String> _noiseWords = [
    'свежий',
    'свежие',
    'свежая',
    'свежее',
    'охлажденный',
    'охлажденная',
    'нарезанный',
    'мелко',
    'крупно',
    'тертый',
    'очищенный',
    'очищенные',
    'молотый',
    'сухой',
    'сухие',
    'fresh',
    'chopped',
    'diced',
    'minced',
    'sliced',
    'large',
    'medium',
    'small',
    'organic',
    'raw',
  ];
}
