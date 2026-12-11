/// Позиция в списке покупок
class ShoppingItem {
  final String id;
  final String name;
  final double amount;
  final String unit;
  final String category;
  final bool isChecked;
  final String? recipeId;
  final String? recipeTitle;

  const ShoppingItem({
    required this.id,
    required this.name,
    this.amount = 0,
    this.unit = 'г',
    this.category = 'Другое',
    this.isChecked = false,
    this.recipeId,
    this.recipeTitle,
  });

  ShoppingItem copyWith({
    String? id,
    String? name,
    double? amount,
    String? unit,
    String? category,
    bool? isChecked,
    String? recipeId,
    String? recipeTitle,
  }) {
    return ShoppingItem(
      id: id ?? this.id,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      unit: unit ?? this.unit,
      category: category ?? this.category,
      isChecked: isChecked ?? this.isChecked,
      recipeId: recipeId ?? this.recipeId,
      recipeTitle: recipeTitle ?? this.recipeTitle,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'amount': amount,
        'unit': unit,
        'category': category,
        'isChecked': isChecked,
        if (recipeId != null) 'recipeId': recipeId,
        if (recipeTitle != null) 'recipeTitle': recipeTitle,
      };

  factory ShoppingItem.fromJson(Map<String, dynamic> json) => ShoppingItem(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toDouble() ?? 0,
        unit: json['unit']?.toString() ?? 'г',
        category: json['category']?.toString() ?? 'Другое',
        isChecked: json['isChecked'] == true,
        recipeId: json['recipeId']?.toString(),
        recipeTitle: json['recipeTitle']?.toString(),
      );
}
