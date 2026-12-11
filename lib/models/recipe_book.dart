/// Изолированная книга / кухня / ресторан (например: «Дом», «Ресторан Fuji», «Сезонное меню»)
class RecipeBook {
  static const String personalId = 'book_personal';
  static const String fujiId = 'book_fuji';

  final String id;
  final String name;
  final String iconName;
  final int colorValue;

  /// Если true — рецепты и заготовки этой книги скрыты с главного экрана и общего поиска,
  /// но остаются в базе и открываются в 1 тап по плитке самой книги.
  final bool hiddenFromOverview;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RecipeBook({
    required this.id,
    required this.name,
    this.iconName = 'restaurant',
    this.colorValue = 0xFFF06A3E,
    this.hiddenFromOverview = false,
    this.sortOrder = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isSystem => id == personalId;

  static RecipeBook defaultPersonal({String localeCode = 'ru'}) {
    final epoch = DateTime.utc(2026, 1, 1);
    return RecipeBook(
      id: personalId,
      name: localeCode == 'en' ? 'Home' : 'Дом',
      iconName: 'home',
      colorValue: 0xFFF06A3E,
      hiddenFromOverview: false,
      sortOrder: 0,
      createdAt: epoch,
      updatedAt: epoch,
    );
  }

  static RecipeBook defaultFuji() {
    final now = DateTime.now().toUtc();
    return RecipeBook(
      id: fujiId,
      name: 'Fuji',
      iconName: 'ramen_dining',
      colorValue: 0xFFE11D48,
      hiddenFromOverview: true,
      sortOrder: 1,
      createdAt: now,
      updatedAt: now,
    );
  }

  RecipeBook copyWith({
    String? id,
    String? name,
    String? iconName,
    int? colorValue,
    bool? hiddenFromOverview,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RecipeBook(
      id: id ?? this.id,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorValue: colorValue ?? this.colorValue,
      hiddenFromOverview: hiddenFromOverview ?? this.hiddenFromOverview,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'iconName': iconName,
        'colorValue': colorValue,
        'hiddenFromOverview': hiddenFromOverview,
        'sortOrder': sortOrder,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory RecipeBook.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return RecipeBook(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Book',
      iconName: json['iconName']?.toString() ?? 'restaurant',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFF06A3E,
      hiddenFromOverview: json['hiddenFromOverview'] == true,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toUtc() ??
              now,
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toUtc() ??
              now,
    );
  }
}
