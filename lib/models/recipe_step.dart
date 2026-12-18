/// Технологический шаг приготовления с опциональным таймером
class RecipeStep {
  final String id;
  final int order;
  final String instruction;
  final int? timerSeconds;
  final String? tip;
  final String? section;

  const RecipeStep({
    required this.id,
    required this.order,
    required this.instruction,
    this.timerSeconds,
    this.tip,
    this.section,
  });

  bool get hasTimer => timerSeconds != null && timerSeconds! > 0;
  bool get hasSection => section != null && section!.trim().isNotEmpty;

  RecipeStep copyWith({
    String? id,
    int? order,
    String? instruction,
    int? timerSeconds,
    bool clearTimer = false,
    String? tip,
    bool clearTip = false,
    String? section,
    bool clearSection = false,
  }) {
    return RecipeStep(
      id: id ?? this.id,
      order: order ?? this.order,
      instruction: instruction ?? this.instruction,
      timerSeconds: clearTimer ? null : (timerSeconds ?? this.timerSeconds),
      tip: clearTip ? null : (tip ?? this.tip),
      section: clearSection ? null : (section ?? this.section),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'order': order,
        'instruction': instruction,
        if (timerSeconds != null) 'timerSeconds': timerSeconds,
        if (tip != null) 'tip': tip,
        if (section != null && section!.trim().isNotEmpty)
          'section': section!.trim(),
      };

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    final rawSection = json['section']?.toString().trim();
    return RecipeStep(
      id: json['id']?.toString() ?? '',
      order: (json['order'] as num?)?.toInt() ?? 1,
      instruction: json['instruction']?.toString() ?? '',
      timerSeconds: (json['timerSeconds'] as num?)?.toInt(),
      tip: json['tip']?.toString(),
      section: (rawSection == null || rawSection.isEmpty) ? null : rawSection,
    );
  }
}
