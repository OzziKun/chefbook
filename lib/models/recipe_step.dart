/// Технологический шаг приготовления с опциональным таймером
class RecipeStep {
  final String id;
  final int order;
  final String instruction;
  final int? timerSeconds;
  final String? tip;

  const RecipeStep({
    required this.id,
    required this.order,
    required this.instruction,
    this.timerSeconds,
    this.tip,
  });

  bool get hasTimer => timerSeconds != null && timerSeconds! > 0;

  RecipeStep copyWith({
    String? id,
    int? order,
    String? instruction,
    int? timerSeconds,
    bool clearTimer = false,
    String? tip,
    bool clearTip = false,
  }) {
    return RecipeStep(
      id: id ?? this.id,
      order: order ?? this.order,
      instruction: instruction ?? this.instruction,
      timerSeconds: clearTimer ? null : (timerSeconds ?? this.timerSeconds),
      tip: clearTip ? null : (tip ?? this.tip),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'order': order,
        'instruction': instruction,
        if (timerSeconds != null) 'timerSeconds': timerSeconds,
        if (tip != null) 'tip': tip,
      };

  factory RecipeStep.fromJson(Map<String, dynamic> json) => RecipeStep(
        id: json['id']?.toString() ?? '',
        order: (json['order'] as num?)?.toInt() ?? 1,
        instruction: json['instruction']?.toString() ?? '',
        timerSeconds: (json['timerSeconds'] as num?)?.toInt(),
        tip: json['tip']?.toString(),
      );
}
