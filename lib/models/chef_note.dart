/// Заметка шефа (пропорции, проработки, поставщики, идеи меню)
class ChefNote {
  final String id;
  final String title;
  final String content;
  final String tag;
  final bool isPinned;
  final int colorIndex;
  final String? linkedRecipeId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ChefNote({
    required this.id,
    required this.title,
    required this.content,
    this.tag = 'Проработки',
    this.isPinned = false,
    this.colorIndex = 0,
    this.linkedRecipeId,
    required this.createdAt,
    required this.updatedAt,
  });

  ChefNote copyWith({
    String? id,
    String? title,
    String? content,
    String? tag,
    bool? isPinned,
    int? colorIndex,
    String? linkedRecipeId,
    bool clearLinkedRecipeId = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ChefNote(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      tag: tag ?? this.tag,
      isPinned: isPinned ?? this.isPinned,
      colorIndex: colorIndex ?? this.colorIndex,
      linkedRecipeId: clearLinkedRecipeId
          ? null
          : (linkedRecipeId ?? this.linkedRecipeId),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'tag': tag,
        'isPinned': isPinned,
        'colorIndex': colorIndex,
        if (linkedRecipeId != null) 'linkedRecipeId': linkedRecipeId,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory ChefNote.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return ChefNote(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      tag: json['tag']?.toString() ?? 'Проработки',
      isPinned: json['isPinned'] == true,
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      linkedRecipeId: json['linkedRecipeId']?.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toUtc() ??
              now,
      updatedAt:
          DateTime.tryParse(json['updatedAt']?.toString() ?? '')?.toUtc() ??
              now,
    );
  }
}
