/// Кухонный таймер с поддержкой одновременного отсчёта и точного targetEndTime
class KitchenTimer {
  final String id;
  final String label;
  final String? recipeId;
  final String? recipeTitle;
  final int totalSeconds;
  final int remainingSeconds;
  final bool isRunning;
  final bool isFinished;
  final DateTime? targetEndTime;

  const KitchenTimer({
    required this.id,
    required this.label,
    this.recipeId,
    this.recipeTitle,
    required this.totalSeconds,
    required this.remainingSeconds,
    this.isRunning = false,
    this.isFinished = false,
    this.targetEndTime,
  });

  double get progress {
    if (totalSeconds <= 0) return 1.0;
    return (1.0 - (remainingSeconds / totalSeconds)).clamp(0.0, 1.0);
  }

  KitchenTimer copyWith({
    String? id,
    String? label,
    String? recipeId,
    String? recipeTitle,
    int? totalSeconds,
    int? remainingSeconds,
    bool? isRunning,
    bool? isFinished,
    DateTime? targetEndTime,
    bool clearTargetEndTime = false,
  }) {
    return KitchenTimer(
      id: id ?? this.id,
      label: label ?? this.label,
      recipeId: recipeId ?? this.recipeId,
      recipeTitle: recipeTitle ?? this.recipeTitle,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isRunning: isRunning ?? this.isRunning,
      isFinished: isFinished ?? this.isFinished,
      targetEndTime: clearTargetEndTime
          ? null
          : (targetEndTime ?? this.targetEndTime),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        if (recipeId != null) 'recipeId': recipeId,
        if (recipeTitle != null) 'recipeTitle': recipeTitle,
        'totalSeconds': totalSeconds,
        'remainingSeconds': remainingSeconds,
        'isRunning': isRunning,
        'isFinished': isFinished,
        if (targetEndTime != null)
          'targetEndTime': targetEndTime!.toUtc().toIso8601String(),
      };

  factory KitchenTimer.fromJson(Map<String, dynamic> json) => KitchenTimer(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ?? 'Таймер',
        recipeId: json['recipeId']?.toString(),
        recipeTitle: json['recipeTitle']?.toString(),
        totalSeconds: ((json['totalSeconds'] as num?)?.toInt() ?? 60).clamp(1, 86400),
        remainingSeconds:
            ((json['remainingSeconds'] as num?)?.toInt() ?? 0).clamp(0, 86400),
        isRunning: json['isRunning'] == true,
        isFinished: json['isFinished'] == true,
        targetEndTime:
            DateTime.tryParse(json['targetEndTime']?.toString() ?? '')?.toUtc(),
      );
}
