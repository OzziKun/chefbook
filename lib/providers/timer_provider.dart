import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/kitchen_timer.dart';
import '../services/storage_repository.dart';
import '../services/timer_service.dart';

/// Изолированный контроллер кухонных таймеров.
/// Обновляет только виджеты таймеров каждую секунду (ActiveTimerBar и кнопки шагов),
/// не вызывая перерисовку RecipesScreen, HomeShell и MaterialApp.
/// Записывает состояние в StorageRepository ТОЛЬКО при структурных изменениях
/// (старт / пауза / +1 мин / сброс / удаление / завершение), никогда на каждый 1-сек тик!
class TimerProvider extends ChangeNotifier {
  final TimerService timerService;
  final StorageRepository storage;

  List<KitchenTimer> _timers = const [];
  StreamSubscription<List<KitchenTimer>>? _timersSub;
  StreamSubscription<KitchenTimer>? _finishedSub;
  bool _initialized = false;

  TimerProvider({
    TimerService? timerService,
    StorageRepository? storage,
  })  : timerService = timerService ?? TimerService(),
        storage = storage ?? StorageRepository() {
    _timers = List.unmodifiable(this.timerService.timers);
    _timersSub = this.timerService.timersStream.listen((updated) {
      _timers = updated;
      notifyListeners();
    });
    _finishedSub = this.timerService.onTimerFinished.listen((_) {
      // Persist once when a timer finishes
      _persistTimers();
    });
  }

  List<KitchenTimer> get timers => _timers;
  Stream<KitchenTimer> get onTimerFinished => timerService.onTimerFinished;

  int get activeTimersCount =>
      _timers.where((t) => t.isRunning || t.isFinished).length;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    final saved = await storage.loadTimers();
    timerService.restoreTimers(saved);
    _timers = List.unmodifiable(timerService.timers);
    notifyListeners();
  }

  KitchenTimer startTimer({
    required String label,
    required int durationSeconds,
    String? recipeId,
    String? recipeTitle,
  }) {
    final created = timerService.startNewTimer(
      label: label,
      durationSeconds: durationSeconds,
      recipeId: recipeId,
      recipeTitle: recipeTitle,
    );
    _persistTimers();
    return created;
  }

  void toggleTimerPause(String id) {
    timerService.toggleStartPause(id);
    _persistTimers();
  }

  void addTimerSeconds(String id, int deltaSeconds) {
    timerService.addSeconds(id, deltaSeconds);
    _persistTimers();
  }

  void resetTimer(String id) {
    timerService.resetTimer(id);
    _persistTimers();
  }

  void removeTimer(String id) {
    timerService.removeTimer(id);
    _persistTimers();
  }

  KitchenTimer? findStepTimer(String recipeId, String stepLabel) {
    for (final t in _timers) {
      if (t.recipeId == recipeId && t.label == stepLabel) {
        return t;
      }
    }
    return null;
  }

  void _persistTimers() {
    unawaited(storage.saveTimers(timerService.timers));
  }

  @override
  void dispose() {
    _timersSub?.cancel();
    _finishedSub?.cancel();
    super.dispose();
  }
}
