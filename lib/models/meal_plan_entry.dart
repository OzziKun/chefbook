/// Тип приёма пищи или смены заготовок
enum MealType {
  breakfast('Завтрак'),
  lunch('Обед'),
  dinner('Ужин'),
  prep('Заготовка');

  const MealType(this.label);
  final String label;

  static MealType fromString(String? value) {
    return MealType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MealType.dinner,
    );
  }
}

/// Запись в календаре меню и заготовок
class MealPlanEntry {
  final String id;
  final DateTime date;
  final MealType mealType;
  final String recipeId;
  final int servings;
  final String? note;

  const MealPlanEntry({
    required this.id,
    required this.date,
    required this.mealType,
    required this.recipeId,
    this.servings = 4,
    this.note,
  });

  DateTime get normalizedDate => DateTime(date.year, date.month, date.day);

  MealPlanEntry copyWith({
    String? id,
    DateTime? date,
    MealType? mealType,
    String? recipeId,
    int? servings,
    String? note,
    bool clearNote = false,
  }) {
    return MealPlanEntry(
      id: id ?? this.id,
      date: date ?? this.date,
      mealType: mealType ?? this.mealType,
      recipeId: recipeId ?? this.recipeId,
      servings: servings ?? this.servings,
      note: clearNote ? null : (note ?? this.note),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': normalizedDate.toIso8601String(),
        'mealType': mealType.name,
        'recipeId': recipeId,
        'servings': servings,
        if (note != null) 'note': note,
      };

  factory MealPlanEntry.fromJson(Map<String, dynamic> json) {
    final parsed =
        DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now();
    return MealPlanEntry(
      id: json['id']?.toString() ?? '',
      date: DateTime(parsed.year, parsed.month, parsed.day),
      mealType: MealType.fromString(json['mealType']?.toString()),
      recipeId: json['recipeId']?.toString() ?? '',
      servings: ((json['servings'] as num?)?.toInt() ?? 4).clamp(1, 999),
      note: json['note']?.toString(),
    );
  }
}
