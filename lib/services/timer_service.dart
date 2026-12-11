import 'dart:async';

import 'package:uuid/uuid.dart';

import '../models/kitchen_timer.dart';

/// Мультитаймерный движок для кухни с точным targetEndTime и потоком завершения
class TimerService {
  static const _uuid = Uuid();

  final List<KitchenTimer> _timers = [];
  final StreamController<List<KitchenTimer>> _timersController =
      StreamController<List<KitchenTimer>>.broadcast();
  final StreamController<KitchenTimer> _finishedController =
      StreamController<KitchenTimer>.broadcast();

  Timer? _ticker;

  List<KitchenTimer> get timers => List.unmodifiable(_timers);
  Stream<List<KitchenTimer>> get timersStream => _timersController.stream;
  Stream<KitchenTimer> get onTimerFinished => _finishedController.stream;

  void restoreTimers(List<KitchenTimer> saved) {
    _timers.clear();
    final now = DateTime.now().toUtc();
    for (final t in saved) {
      if (t.isRunning && t.targetEndTime != null) {
        final rem = t.targetEndTime!.difference(now).inSeconds;
        if (rem <= 0) {
          _timers.add(
            t.copyWith(
              remainingSeconds: 0,
              isRunning: false,
              isFinished: true,
              clearTargetEndTime: true,
            ),
          );
        } else {
          _timers.add(t.copyWith(remainingSeconds: rem));
        }
      } else {
        _timers.add(t);
      }
    }
    _syncTicker();
    _emit();
  }

  KitchenTimer startNewTimer({
    required String label,
    required int durationSeconds,
    String? recipeId,
    String? recipeTitle,
  }) {
    final safeSeconds = durationSeconds.clamp(1, 86400);
    final endTime = DateTime.now().toUtc().add(Duration(seconds: safeSeconds));
    final timer = KitchenTimer(
      id: _uuid.v4(),
      label: label,
      recipeId: recipeId,
      recipeTitle: recipeTitle,
      totalSeconds: safeSeconds,
      remainingSeconds: safeSeconds,
      isRunning: true,
      isFinished: false,
      targetEndTime: endTime,
    );
    _timers.insert(0, timer);
    _syncTicker();
    _emit();
    return timer;
  }

  void toggleStartPause(String id) {
    final index = _timers.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final t = _timers[index];

    if (t.isFinished) {
      resetTimer(id);
      return;
    }

    if (t.isRunning) {
      _timers[index] = t.copyWith(
        isRunning: false,
        clearTargetEndTime: true,
      );
    } else {
      final rem = t.remainingSeconds > 0 ? t.remainingSeconds : t.totalSeconds;
      _timers[index] = t.copyWith(
        remainingSeconds: rem,
        isRunning: true,
        isFinished: false,
        targetEndTime: DateTime.now().toUtc().add(Duration(seconds: rem)),
      );
    }
    _syncTicker();
    _emit();
  }

  void addSeconds(String id, int deltaSeconds) {
    final index = _timers.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final t = _timers[index];
    final nextRem = (t.remainingSeconds + deltaSeconds).clamp(1, 86400);
    final nextTotal = nextRem > t.totalSeconds ? nextRem : t.totalSeconds;
    _timers[index] = t.copyWith(
      totalSeconds: nextTotal,
      remainingSeconds: nextRem,
      isFinished: false,
      isRunning: true,
      targetEndTime: DateTime.now().toUtc().add(Duration(seconds: nextRem)),
    );
    _syncTicker();
    _emit();
  }

  void resetTimer(String id) {
    final index = _timers.indexWhere((t) => t.id == id);
    if (index < 0) return;
    final t = _timers[index];
    _timers[index] = t.copyWith(
      remainingSeconds: t.totalSeconds,
      isRunning: false,
      isFinished: false,
      clearTargetEndTime: true,
    );
    _syncTicker();
    _emit();
  }

  void removeTimer(String id) {
    _timers.removeWhere((t) => t.id == id);
    _syncTicker();
    _emit();
  }

  void _syncTicker() {
    final anyRunning = _timers.any((t) => t.isRunning);
    if (anyRunning && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    } else if (!anyRunning && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _onTick() {
    final now = DateTime.now().toUtc();
    bool changed = false;

    for (var i = 0; i < _timers.length; i++) {
      final t = _timers[i];
      if (!t.isRunning) continue;

      final rem = t.targetEndTime != null
          ? t.targetEndTime!.difference(now).inSeconds
          : t.remainingSeconds - 1;

      if (rem <= 0) {
        final finished = t.copyWith(
          remainingSeconds: 0,
          isRunning: false,
          isFinished: true,
          clearTargetEndTime: true,
        );
        _timers[i] = finished;
        _finishedController.add(finished);
        changed = true;
      } else if (rem != t.remainingSeconds) {
        _timers[i] = t.copyWith(remainingSeconds: rem);
        changed = true;
      }
    }

    if (changed) {
      _syncTicker();
      _emit();
    }
  }

  void _emit() {
    if (!_timersController.isClosed) {
      _timersController.add(List.unmodifiable(_timers));
    }
  }

  void dispose() {
    _ticker?.cancel();
    _timersController.close();
    _finishedController.close();
  }
}
