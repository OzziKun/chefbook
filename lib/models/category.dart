/// Категория рецептов
class Category {
  final String id;
  final String name;
  final String iconName;
  final int colorValue;
  final bool isSystem;

  const Category({
    required this.id,
    required this.name,
    this.iconName = 'restaurant',
    this.colorValue = 0xFFF06A3E,
    this.isSystem = false,
  });

  Category copyWith({
    String? id,
    String? name,
    String? iconName,
    int? colorValue,
    bool? isSystem,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorValue: colorValue ?? this.colorValue,
      isSystem: isSystem ?? this.isSystem,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconName': iconName,
        'colorValue': colorValue,
        'isSystem': isSystem,
      };

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        iconName: json['iconName']?.toString() ?? 'restaurant',
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFF06A3E,
        isSystem: json['isSystem'] == true,
      );
}
