import 'ingredient.dart';
import 'nutrition_info.dart';
import 'recipe_book.dart';
import 'recipe_step.dart';

/// Рецепт или заготовка (полуфабрикат / ПФ)
class Recipe {
  final String id;
  final String title;
  final String description;
  final String? bookId;
  final List<String> categoryIds;
  final List<String> tagIds;
  final String? photoUrl;
  final String? photoBase64;
  final int placeholderColorIndex;
  final int prepTimeMinutes;
  final int cookTimeMinutes;
  final int servings;
  final double? targetYieldGrams;
  final bool isFavorite;
  final bool isPrep;
  final bool isImported;
  final String? sourceUrl;
  final List<Ingredient> ingredients;
  final List<RecipeStep> steps;
  final NutritionInfo? manualNutritionOverride;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastViewedAt;
  final int viewCount;

  const Recipe({
    required this.id,
    required this.title,
    this.description = '',
    this.bookId,
    this.categoryIds = const [],
    this.tagIds = const [],
    this.photoUrl,
    this.photoBase64,
    this.placeholderColorIndex = 0,
    this.prepTimeMinutes = 0,
    this.cookTimeMinutes = 0,
    this.servings = 4,
    this.targetYieldGrams,
    this.isFavorite = false,
    this.isPrep = false,
    this.isImported = false,
    this.sourceUrl,
    this.ingredients = const [],
    this.steps = const [],
    this.manualNutritionOverride,
    required this.createdAt,
    required this.updatedAt,
    this.lastViewedAt,
    this.viewCount = 0,
  });

  String get effectiveBookId =>
      (bookId == null || bookId!.trim().isEmpty)
          ? RecipeBook.personalId
          : bookId!;

  int get totalTimeMinutes => prepTimeMinutes + cookTimeMinutes;

  bool get hasPhoto =>
      (photoBase64 != null && photoBase64!.isNotEmpty) ||
      (photoUrl != null && photoUrl!.isNotEmpty);

  Recipe copyWith({
    String? id,
    String? title,
    String? description,
    String? bookId,
    bool clearBookId = false,
    List<String>? categoryIds,
    List<String>? tagIds,
    String? photoUrl,
    bool clearPhotoUrl = false,
    String? photoBase64,
    bool clearPhotoBase64 = false,
    int? placeholderColorIndex,
    int? prepTimeMinutes,
    int? cookTimeMinutes,
    int? servings,
    double? targetYieldGrams,
    bool clearTargetYield = false,
    bool? isFavorite,
    bool? isPrep,
    bool? isImported,
    String? sourceUrl,
    bool clearSourceUrl = false,
    List<Ingredient>? ingredients,
    List<RecipeStep>? steps,
    NutritionInfo? manualNutritionOverride,
    bool clearManualNutrition = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastViewedAt,
    int? viewCount,
  }) {
    return Recipe(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      bookId: clearBookId ? null : (bookId ?? this.bookId),
      categoryIds: categoryIds ?? this.categoryIds,
      tagIds: tagIds ?? this.tagIds,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      photoBase64: clearPhotoBase64 ? null : (photoBase64 ?? this.photoBase64),
      placeholderColorIndex:
          placeholderColorIndex ?? this.placeholderColorIndex,
      prepTimeMinutes: prepTimeMinutes ?? this.prepTimeMinutes,
      cookTimeMinutes: cookTimeMinutes ?? this.cookTimeMinutes,
      servings: servings ?? this.servings,
      targetYieldGrams: clearTargetYield
          ? null
          : (targetYieldGrams ?? this.targetYieldGrams),
      isFavorite: isFavorite ?? this.isFavorite,
      isPrep: isPrep ?? this.isPrep,
      isImported: isImported ?? this.isImported,
      sourceUrl: clearSourceUrl ? null : (sourceUrl ?? this.sourceUrl),
      ingredients: ingredients ?? this.ingredients,
      steps: steps ?? this.steps,
      manualNutritionOverride: clearManualNutrition
          ? null
          : (manualNutritionOverride ?? this.manualNutritionOverride),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastViewedAt: lastViewedAt ?? this.lastViewedAt,
      viewCount: viewCount ?? this.viewCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        if (bookId != null && bookId!.isNotEmpty) 'bookId': bookId,
        'categoryIds': categoryIds,
        'tagIds': tagIds,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (photoBase64 != null) 'photoBase64': photoBase64,
        'placeholderColorIndex': placeholderColorIndex,
        'prepTimeMinutes': prepTimeMinutes,
        'cookTimeMinutes': cookTimeMinutes,
        'servings': servings,
        if (targetYieldGrams != null) 'targetYieldGrams': targetYieldGrams,
        'isFavorite': isFavorite,
        'isPrep': isPrep,
        if (isImported) 'isImported': isImported,
        if (sourceUrl != null) 'sourceUrl': sourceUrl,
        'ingredients': ingredients.map((e) => e.toJson()).toList(),
        'steps': steps.map((e) => e.toJson()).toList(),
        if (manualNutritionOverride != null)
          'manualNutritionOverride': manualNutritionOverride!.toJson(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        if (lastViewedAt != null)
          'lastViewedAt': lastViewedAt!.toUtc().toIso8601String(),
        'viewCount': viewCount,
      };

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return Recipe(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Без названия',
      description: json['description']?.toString() ?? '',
      bookId: json['bookId']?.toString(),
      categoryIds: (json['categoryIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      tagIds: (json['tagIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      photoUrl: json['photoUrl']?.toString(),
      photoBase64: json['photoBase64']?.toString(),
      placeholderColorIndex:
          (json['placeholderColorIndex'] as num?)?.toInt() ?? 0,
      prepTimeMinutes: (json['prepTimeMinutes'] as num?)?.toInt() ?? 0,
      cookTimeMinutes: (json['cookTimeMinutes'] as num?)?.toInt() ?? 0,
      servings: ((json['servings'] as num?)?.toInt() ?? 4).clamp(1, 999),
      targetYieldGrams: (json['targetYieldGrams'] as num?)?.toDouble(),
      isFavorite: json['isFavorite'] == true,
      isPrep: json['isPrep'] == true,
      isImported: json['isImported'] == true,
      sourceUrl: json['sourceUrl']?.toString(),
      ingredients: (json['ingredients'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => Ingredient.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      steps: (json['steps'] as List<dynamic>?)
              ?.whereType<Map>()
              .map((e) => RecipeStep.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          const [],
      manualNutritionOverride: json['manualNutritionOverride'] is Map
          ? NutritionInfo.fromJson(
              Map<String, dynamic>.from(json['manualNutritionOverride'] as Map),
            )
          : null,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toUtc() ??
              now,
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toUtc() ??
              now,
      lastViewedAt:
          DateTime.tryParse(json['lastViewedAt']?.toString() ?? '')?.toUtc(),
      viewCount: (json['viewCount'] as num?)?.toInt() ?? 0,
    );
  }
}
