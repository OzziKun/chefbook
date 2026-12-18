import 'nutrition_info.dart';

/// Ингредиент рецепта (обычный продукт или вложенная заготовка/полуфабрикат)
/// с поддержкой ТТК-потерь: холодная обработка (Брутто → Нетто) и горячая обработка (ужарка/уварка).
class Ingredient {
  final String id;
  final String name;
  final double amount;
  final String unit;
  final String? subRecipeId;
  final NutritionInfo? nutritionPer100gOverride;
  final String? note;
  final String? section;

  /// Процент потерь при холодной обработке (очистка/разделка: Брутто → Нетто), 0..95.
  final double coldLossPercent;

  /// Процент потерь при горячей обработке (ужарка/уварка: Нетто → Выход).
  /// Положительное значение = ужарка (например, 28% для мяса).
  /// Отрицательное значение = привар/увеличение веса (например, -150% для крупы/пасты).
  final double hotLossPercent;

  const Ingredient({
    required this.id,
    required this.name,
    required this.amount,
    required this.unit,
    this.subRecipeId,
    this.nutritionPer100gOverride,
    this.note,
    this.section,
    this.coldLossPercent = 0.0,
    this.hotLossPercent = 0.0,
  });

  bool get isSubRecipe => subRecipeId != null && subRecipeId!.isNotEmpty;
  bool get hasLosses => coldLossPercent != 0.0 || hotLossPercent != 0.0;
  bool get hasSection => section != null && section!.trim().isNotEmpty;

  Ingredient copyWith({
    String? id,
    String? name,
    double? amount,
    String? unit,
    String? subRecipeId,
    bool clearSubRecipeId = false,
    NutritionInfo? nutritionPer100gOverride,
    bool clearNutritionOverride = false,
    String? note,
    bool clearNote = false,
    String? section,
    bool clearSection = false,
    double? coldLossPercent,
    double? hotLossPercent,
  }) {
    return Ingredient(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      unit: unit ?? this.unit,
      subRecipeId: clearSubRecipeId ? null : (subRecipeId ?? this.subRecipeId),
      nutritionPer100gOverride: clearNutritionOverride
          ? null
          : (nutritionPer100gOverride ?? this.nutritionPer100gOverride),
      note: clearNote ? null : (note ?? this.note),
      section: clearSection ? null : (section ?? this.section),
      coldLossPercent: coldLossPercent ?? this.coldLossPercent,
      hotLossPercent: hotLossPercent ?? this.hotLossPercent,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'unit': unit,
        if (subRecipeId != null) 'subRecipeId': subRecipeId,
        if (nutritionPer100gOverride != null)
          'nutritionPer100gOverride': nutritionPer100gOverride!.toJson(),
        if (note != null) 'note': note,
        if (section != null && section!.trim().isNotEmpty)
          'section': section!.trim(),
        if (coldLossPercent != 0.0) 'coldLossPercent': coldLossPercent,
        if (hotLossPercent != 0.0) 'hotLossPercent': hotLossPercent,
      };

  factory Ingredient.fromJson(Map<String, dynamic> json) {
    final rawSection = json['section']?.toString().trim();
    return Ingredient(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      unit: json['unit']?.toString() ?? 'г',
      subRecipeId: json['subRecipeId']?.toString(),
      nutritionPer100gOverride: json['nutritionPer100gOverride'] is Map
          ? NutritionInfo.fromJson(
              Map<String, dynamic>.from(
                json['nutritionPer100gOverride'] as Map,
              ),
            )
          : null,
      note: json['note']?.toString(),
      section: (rawSection == null || rawSection.isEmpty) ? null : rawSection,
      coldLossPercent: (json['coldLossPercent'] as num?)?.toDouble() ?? 0.0,
      hotLossPercent: (json['hotLossPercent'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
