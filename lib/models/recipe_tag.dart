/// Метка (тег) для фильтрации рецептов
class RecipeTag {
  final String id;
  final String name;
  final int colorValue;

  const RecipeTag({
    required this.id,
    required this.name,
    this.colorValue = 0xFF38BDF8,
  });

  RecipeTag copyWith({
    String? id,
    String? name,
    int? colorValue,
  }) {
    return RecipeTag(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'colorValue': colorValue,
      };

  factory RecipeTag.fromJson(Map<String, dynamic> json) => RecipeTag(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF38BDF8,
      );
}
