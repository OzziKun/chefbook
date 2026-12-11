/// Пищевая ценность (КБЖУ)
class NutritionInfo {
  final double calories;
  final double protein;
  final double fat;
  final double carbs;

  const NutritionInfo({
    this.calories = 0,
    this.protein = 0,
    this.fat = 0,
    this.carbs = 0,
  });

  static const NutritionInfo zero = NutritionInfo();

  bool get isEmpty =>
      calories <= 0 && protein <= 0 && fat <= 0 && carbs <= 0;

  NutritionInfo operator +(NutritionInfo other) => NutritionInfo(
        calories: calories + other.calories,
        protein: protein + other.protein,
        fat: fat + other.fat,
        carbs: carbs + other.carbs,
      );

  NutritionInfo scale(double factor) => NutritionInfo(
        calories: calories * factor,
        protein: protein * factor,
        fat: fat * factor,
        carbs: carbs * factor,
      );

  NutritionInfo copyWith({
    double? calories,
    double? protein,
    double? fat,
    double? carbs,
  }) {
    return NutritionInfo(
      calories: calories ?? this.calories,
      protein: protein ?? this.protein,
      fat: fat ?? this.fat,
      carbs: carbs ?? this.carbs,
    );
  }

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'protein': protein,
        'fat': fat,
        'carbs': carbs,
      };

  factory NutritionInfo.fromJson(Map<String, dynamic> json) => NutritionInfo(
        calories: (json['calories'] as num?)?.toDouble() ?? 0,
        protein: (json['protein'] as num?)?.toDouble() ?? 0,
        fat: (json['fat'] as num?)?.toDouble() ?? 0,
        carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
      );
}

/// Результат расчёта пищевой ценности рецепта
class NutritionCalculationResult {
  final NutritionInfo total;
  final NutritionInfo per100g;
  final NutritionInfo perServing;
  final double totalRawWeightGrams;
  final double totalNettoWeightGrams;
  final double totalCookedWeightGrams;
  final double effectiveYieldGrams;
  final int matchedIngredientsCount;
  final int unmatchedIngredientsCount;
  final List<String> unmatchedNames;
  final bool isManualOverride;
  final bool isAiAssisted;
  final bool hasCircularSubRecipe;

  const NutritionCalculationResult({
    required this.total,
    required this.per100g,
    required this.perServing,
    required this.totalRawWeightGrams,
    double? totalNettoWeightGrams,
    double? totalCookedWeightGrams,
    required this.effectiveYieldGrams,
    required this.matchedIngredientsCount,
    required this.unmatchedIngredientsCount,
    required this.unmatchedNames,
    this.isManualOverride = false,
    this.isAiAssisted = false,
    this.hasCircularSubRecipe = false,
  })  : totalNettoWeightGrams = totalNettoWeightGrams ?? totalRawWeightGrams,
        totalCookedWeightGrams = totalCookedWeightGrams ?? effectiveYieldGrams;

  static const NutritionCalculationResult empty = NutritionCalculationResult(
    total: NutritionInfo.zero,
    per100g: NutritionInfo.zero,
    perServing: NutritionInfo.zero,
    totalRawWeightGrams: 0,
    totalNettoWeightGrams: 0,
    totalCookedWeightGrams: 0,
    effectiveYieldGrams: 0,
    matchedIngredientsCount: 0,
    unmatchedIngredientsCount: 0,
    unmatchedNames: [],
  );
}
