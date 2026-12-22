import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../l10n/app_strings.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import '../providers/app_provider.dart';
import '../services/hands_free_cook_service.dart';
import '../services/voice_platform_adapter.dart';
import '../services/voice_platform_factory.dart';
import '../theme/chef_theme.dart';
import '../utils/formatters.dart';
import '../widgets/active_timer_bar.dart';
import '../widgets/food_photo_studio_sheet.dart';
import '../widgets/viral_recipe_share_sheet.dart';

/// Полноэкранный режим готовки «Без рук» (телефон на магнитном держателе, руки в тесте):
/// - WakeLock, крупный шрифт шага (24px+), огромные кнопки навигации (68px)
/// - Мгновенные локальные голосовые команды («Дальше», «Назад», «Повтори», «Таймер 10 минут», «Стоп»)
/// - Вопросы к ИИ-су-шефу («Шеф, сколько муки?») с голосовой озвучкой ответа (TTS)
/// - Финишный экран с 1-тап переходом в «ИИ-фото студию» и «ИЗИ, лови!» карточку для Инсты
class HandsFreeCookScreen extends StatefulWidget {
  final Recipe recipe;
  final double scaleFactor;
  final VoicePlatformAdapter? voiceAdapter;
  final HandsFreeCookService? cookService;

  const HandsFreeCookScreen({
    super.key,
    required this.recipe,
    this.scaleFactor = 1.0,
    this.voiceAdapter,
    this.cookService,
  });

  @override
  State<HandsFreeCookScreen> createState() => _HandsFreeCookScreenState();
}

class _HandsFreeCookScreenState extends State<HandsFreeCookScreen> {
  late final VoicePlatformAdapter _adapter;
  late final bool _ownsAdapter;
  late final HandsFreeCookService _cookService;

  StreamSubscription<VoiceTranscriptEvent>? _transcriptSub;
  StreamSubscription<bool>? _listeningSub;
  StreamSubscription<bool>? _speakingSub;
  StreamSubscription<String>? _errorSub;
  Timer? _restartMicTimer;

  int _currentStepIndex = 0;
  bool _isFinished = false;
  bool _micEnabled = false;
  bool _isListening = false;
  bool _ttsEnabled = true;
  bool _isAskingChef = false;
  bool _isSpeakingPause = false;
  String _liveTranscript = '';
  String? _lastCommandFeedback;
  String? _chefAnswer;

  List<RecipeStep> get _steps => widget.recipe.steps;

  String _ttsLocale(AppStrings s) => s.isEn ? 'en-US' : 'ru-RU';

  @override
  void initState() {
    super.initState();
    _ownsAdapter = widget.voiceAdapter == null;
    _adapter = widget.voiceAdapter ?? createVoicePlatformAdapter();
    _cookService = widget.cookService ??
        HandsFreeCookService(
          aiService: context.read<AppProvider>().aiService,
        );

    unawaited(_setWakeLock(true));

    _transcriptSub = _adapter.transcriptStream.listen(_onTranscript);
    _listeningSub = _adapter.listeningStateStream.listen((listening) {
      if (!mounted) return;
      if (listening) {
        _restartMicTimer?.cancel();
      }
      setState(() => _isListening = listening);
      if (!listening && _micEnabled && !_isSpeakingPause && !_isFinished) {
        _scheduleMicRestart();
      }
    });
    _speakingSub = _adapter.speakingStateStream.listen((speaking) {
      if (!mounted) return;
      if (!speaking && _isSpeakingPause) {
        _restartMicTimer?.cancel();
        setState(() => _isSpeakingPause = false);
        if (_micEnabled && !_isFinished) {
          _scheduleMicRestart(delayMs: 450);
        }
      }
    });
    _errorSub = _adapter.errorStream.listen((err) {
      if (!mounted) return;
      final lower = err.toLowerCase();
      final isIdleNoise = lower.contains('no speech') ||
          lower.contains('no match') ||
          lower.contains('timeout') ||
          lower.contains('busy');
      final isFatal = lower.contains('unavailable') ||
          lower.contains('permission') ||
          lower.contains('not allowed');
      if (isFatal) {
        _restartMicTimer?.cancel();
        setState(() {
          _micEnabled = false;
          _isListening = false;
          _lastCommandFeedback = '⚠ $err';
        });
        return;
      }
      if (!isIdleNoise) {
        setState(() => _lastCommandFeedback = '⚠ $err');
      }
      if (_micEnabled && !_isSpeakingPause && !_isFinished) {
        _scheduleMicRestart(delayMs: isIdleNoise ? 900 : 1500);
      }
    });
  }

  Future<void> _setWakeLock(bool enabled) async {
    try {
      await WakelockPlus.toggle(enable: enabled);
    } catch (_) {}
  }

  @override
  void dispose() {
    _restartMicTimer?.cancel();
    _transcriptSub?.cancel();
    _listeningSub?.cancel();
    _speakingSub?.cancel();
    _errorSub?.cancel();
    unawaited(_adapter.stopSpeaking());
    unawaited(_adapter.cancelSpeech());
    if (_ownsAdapter) {
      unawaited(_adapter.dispose());
    }
    unawaited(_setWakeLock(false));
    super.dispose();
  }

  void _scheduleMicRestart({int delayMs = 600}) {
    _restartMicTimer?.cancel();
    _restartMicTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted ||
          !_micEnabled ||
          _isSpeakingPause ||
          _isFinished ||
          _isListening) {
        return;
      }
      final s = AppStrings.read(context);
      unawaited(_adapter.startSpeech(localeId: _ttsLocale(s)));
    });
  }

  Future<void> _toggleMic(AppStrings s) async {
    HapticFeedback.selectionClick();
    if (_micEnabled) {
      _restartMicTimer?.cancel();
      setState(() {
        _micEnabled = false;
        _isListening = false;
        _liveTranscript = '';
      });
      await _adapter.stopSpeech();
      return;
    }

    final ok = await _adapter.requestPermission();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.isEn
                ? 'Microphone permission is needed for Hands-free commands.'
                : 'Разрешите доступ к микрофону для управления голосом.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _micEnabled = true;
      _lastCommandFeedback = s.isEn
          ? 'Say: "Next", "Back", "Repeat", "Timer 10 min", or "Chef, ..."'
          : 'Скажите: «Дальше», «Назад», «Повтори», «Таймер 10 мин» или «Шеф, ...»';
    });
    await _adapter.startSpeech(localeId: _ttsLocale(s));
  }

  Future<void> _interruptAndListen(AppStrings s) async {
    HapticFeedback.selectionClick();
    _restartMicTimer?.cancel();
    await _adapter.stopSpeaking();
    if (!mounted) return;
    setState(() {
      _isSpeakingPause = false;
      _liveTranscript = '';
      _lastCommandFeedback = s.isEn
          ? '👂 Listening for your command...'
          : '👂 Слушаю команду...';
    });
    if (!_micEnabled) {
      await _toggleMic(s);
    } else if (!_isFinished && !_isListening) {
      await _adapter.startSpeech(localeId: _ttsLocale(s));
    }
  }

  Future<void> _speakText(String text, AppStrings s) async {
    if (!_ttsEnabled || text.trim().isEmpty) return;
    _restartMicTimer?.cancel();
    setState(() {
      _isSpeakingPause = true;
      _liveTranscript = '';
    });
    if (_micEnabled) {
      // cancelSpeech discards buffered audio so Android won't emit late onResults echo
      await _adapter.cancelSpeech();
    }
    await _adapter.speak(text, localeId: _ttsLocale(s));
    final approxMs = (text.length * 110).clamp(3000, 45000);
    _restartMicTimer = Timer(Duration(milliseconds: approxMs), () {
      if (!mounted) return;
      if (_isSpeakingPause) {
        setState(() => _isSpeakingPause = false);
      }
      if (_micEnabled && !_isFinished && !_isListening) {
        unawaited(_adapter.startSpeech(localeId: _ttsLocale(s)));
      }
    });
  }

  void _onTranscript(VoiceTranscriptEvent event) {
    if (!mounted || _isSpeakingPause) return;
    setState(() => _liveTranscript = event.text);
    if (!event.isFinal) return;
    final cmd = HandsFreeCommandParser.parse(event.text);
    unawaited(_executeCommand(cmd));
  }

  Future<void> _executeCommand(HandsFreeCommand cmd) async {
    final s = AppStrings.read(context);
    switch (cmd.type) {
      case HandsFreeCommandType.nextStep:
        setState(() => _lastCommandFeedback = s.isEn ? '→ Next step' : '→ Следующий шаг');
        _goNext(s);
      case HandsFreeCommandType.previousStep:
        setState(() => _lastCommandFeedback = s.isEn ? '← Previous step' : '← Предыдущий шаг');
        _goPrev(s);
      case HandsFreeCommandType.repeatStep:
        setState(() => _lastCommandFeedback = s.isEn ? '🔊 Repeating step' : '🔊 Повторяю шаг');
        _readCurrentStep(s);
      case HandsFreeCommandType.startTimer:
        final sec = cmd.durationSeconds ??
            (_steps.isNotEmpty ? _steps[_currentStepIndex].timerSeconds : null);
        if (sec != null && sec > 0) {
          _startStepTimer(sec, s);
          setState(
            () => _lastCommandFeedback = s.isEn
                ? '⏱ Timer set: ${ChefFormatters.formatTimerSeconds(sec)}'
                : '⏱ Таймер запущен: ${ChefFormatters.formatTimerSeconds(sec)}',
          );
          unawaited(
            _speakText(
              s.isEn
                  ? 'Timer started for ${sec >= 60 ? '${(sec / 60).round()} minutes' : '$sec seconds'}.'
                  : 'Таймер запущен на ${sec >= 60 ? '${(sec / 60).round()} мин' : '$sec сек'}.',
              s,
            ),
          );
        } else {
          setState(
            () => _lastCommandFeedback = s.isEn
                ? 'Specify timer duration, e.g. "Timer 10 minutes"'
                : 'Уточните время: например, «Таймер 10 минут»',
          );
        }
      case HandsFreeCommandType.stopAll:
        await _adapter.stopSpeaking();
        _isSpeakingPause = false;
        setState(() => _lastCommandFeedback = s.isEn ? 'Paused speaking' : 'Озвучка остановлена');
      case HandsFreeCommandType.finishCooking:
        await _adapter.stopSpeaking();
        setState(() {
          _isFinished = true;
          _lastCommandFeedback = s.isEn ? '🎉 Dish ready!' : '🎉 Блюдо готово!';
        });
      case HandsFreeCommandType.wakeAck:
        setState(
          () => _lastCommandFeedback = s.isEn
              ? '👂 Listening! Say a command or question'
              : '👂 Слушаю! Скажите команду или вопрос',
        );
        unawaited(_speakText(s.isEn ? 'Listening' : 'Слушаю', s));
      case HandsFreeCommandType.askChef:
        await _askChef(cmd.question ?? cmd.rawText, s);
      case HandsFreeCommandType.unknown:
        break;
    }
  }

  void _goPrev(AppStrings s) {
    if (_isFinished) {
      setState(() => _isFinished = false);
      return;
    }
    if (_currentStepIndex <= 0) return;
    HapticFeedback.lightImpact();
    setState(() {
      _currentStepIndex--;
      _chefAnswer = null;
    });
    _readCurrentStep(s);
  }

  void _goNext(AppStrings s) {
    if (_steps.isEmpty || _currentStepIndex >= _steps.length - 1) {
      HapticFeedback.mediumImpact();
      setState(() => _isFinished = true);
      unawaited(
        _speakText(
          s.isEn
              ? 'Dish is ready! Snap a photo and share your creation.'
              : 'Блюдо готово! Сделайте фото и поделитесь рецептом.',
          s,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _currentStepIndex++;
      _chefAnswer = null;
    });
    _readCurrentStep(s);
  }

  void _readCurrentStep(AppStrings s) {
    if (_steps.isEmpty) return;
    final step = _steps[_currentStepIndex];
    final prefix = s.isEn
        ? 'Step ${_currentStepIndex + 1} of ${_steps.length}. '
        : 'Шаг ${_currentStepIndex + 1} из ${_steps.length}. ';
    unawaited(_speakText('$prefix${step.instruction}', s));
  }

  void _startStepTimer(int seconds, AppStrings s) {
    context.read<AppProvider>().startTimer(
          label: s.isEn
              ? 'Step ${_currentStepIndex + 1}'
              : 'Шаг ${_currentStepIndex + 1}',
          durationSeconds: seconds,
          recipeId: widget.recipe.id,
          recipeTitle: widget.recipe.title,
        );
  }

  Future<void> _askChef(String question, AppStrings s) async {
    if (question.trim().isEmpty || _isAskingChef) return;
    setState(() {
      _isAskingChef = true;
      _lastCommandFeedback = '«$question»';
    });
    final provider = context.read<AppProvider>();
    final res = await _cookService.answerChefQuestion(
      recipe: widget.recipe,
      currentStepIndex: _currentStepIndex,
      scaleFactor: widget.scaleFactor,
      question: question,
      settings: provider.settings,
    );
    if (!mounted) return;
    if (res.usedAi) {
      await provider.consumeFreeAiCreditIfNeeded();
      if (!mounted) return;
    }
    setState(() {
      _isAskingChef = false;
      _chefAnswer = res.answer;
    });
    unawaited(_speakText(res.answer, s));
  }

  Future<void> _promptAskChefDialog(AppStrings s) async {
    final ctrl = TextEditingController();
    final question = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.isEn ? 'Ask Chef AI' : 'Спросить ИИ-шефа'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: s.isEn
                ? 'e.g. How much flour? Substitute for cream?'
                : 'Например: сколько муки? Чем заменить сливки?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(s.isEn ? 'Ask' : 'Спросить'),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
    if (question != null && question.isNotEmpty && mounted) {
      await _askChef(question, s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final s = AppStrings.forCode(provider.settings.localeCode);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.recipe.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: _ttsEnabled
                ? (s.isEn ? 'Mute voice' : 'Выключить озвучку')
                : (s.isEn ? 'Enable voice' : 'Включить озвучку'),
            onPressed: () {
              final next = !_ttsEnabled;
              if (!next) {
                _restartMicTimer?.cancel();
                unawaited(_adapter.stopSpeaking());
              }
              setState(() {
                _ttsEnabled = next;
                if (!next) _isSpeakingPause = false;
              });
            },
            icon: Icon(
              _ttsEnabled
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
              color: _ttsEnabled ? cs.primary : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonalIcon(
              key: const Key('hands_free_mic_toggle'),
              onPressed: () => _toggleMic(s),
              icon: Icon(
                _micEnabled ? Icons.mic_rounded : Icons.mic_none_rounded,
                size: 18,
                color: _micEnabled ? cs.primary : null,
              ),
              label: Text(
                _micEnabled
                    ? (s.isEn ? 'Hands-free ON' : 'Без рук: ВКЛ')
                    : (s.isEn ? 'Mic' : 'Голос'),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_steps.isNotEmpty && !_isFinished)
            LinearProgressIndicator(
              value: (_currentStepIndex + 1) / _steps.length,
              minHeight: 5,
            ),
          const ActiveTimerBar(),
          Expanded(
            child: _isFinished
                ? _buildFinishCard(context, cs, s)
                : _buildStepBody(context, cs, s),
          ),
          if (!_isFinished) _buildGiantControls(context, cs, s),
        ],
      ),
    );
  }

  Widget _buildStepBody(BuildContext context, ColorScheme cs, AppStrings s) {
    if (_steps.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            s.isEn
                ? 'This recipe has no step-by-step instructions yet.'
                : 'В этом рецепте пока нет пошаговых инструкций.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }

    final step = _steps[_currentStepIndex];
    final relevantIngs = _matchingIngredientsForStep(step.instruction);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(ChefTokens.radiusPill),
              ),
              child: Text(
                s.isEn
                    ? 'STEP ${_currentStepIndex + 1} / ${_steps.length}'
                    : 'ШАГ ${_currentStepIndex + 1} ИЗ ${_steps.length}',
                style: TextStyle(
                  color: cs.onPrimaryContainer,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            if (step.section != null && step.section!.trim().isNotEmpty) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    step.section!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (_isListening)
              Icon(Icons.graphic_eq_rounded, color: cs.primary, size: 22),
          ],
        ),
        if (_isSpeakingPause) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.tonalIcon(
              key: const Key('hands_free_interrupt_btn'),
              onPressed: () => _interruptAndListen(s),
              icon: const Icon(Icons.record_voice_over_rounded, size: 20),
              label: Text(
                s.isEn
                    ? '🔊 Speaking… Tap to interrupt'
                    : '🔊 Говорю… Нажмите, чтобы перебить',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        if (_lastCommandFeedback != null || _liveTranscript.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(ChefTokens.radiusSm),
            ),
            child: Text(
              _liveTranscript.isNotEmpty
                  ? '🎙 «$_liveTranscript»'
                  : _lastCommandFeedback!,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ],
        const SizedBox(height: 22),
        Text(
          step.instruction,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontSize: 25,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
        ),
        if (step.tip != null && step.tip!.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            color: cs.secondaryContainer.withValues(alpha: 0.5),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.tips_and_updates_rounded, color: cs.secondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      step.tip!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (relevantIngs.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ing in relevantIngs)
                Chip(
                  avatar: const Icon(Icons.kitchen_outlined, size: 16),
                  label: Text(
                    ing.amount > 0
                        ? '${ing.name} · ${ChefFormatters.formatNumber(ing.amount * widget.scaleFactor)} ${ing.unit}'
                        : ing.name,
                  ),
                ),
            ],
          ),
        ],
        if (step.timerSeconds != null && step.timerSeconds! > 0) ...[
          const SizedBox(height: 22),
          SizedBox(
            height: 58,
            child: FilledButton.tonalIcon(
              onPressed: () => _startStepTimer(step.timerSeconds!, s),
              icon: const Icon(Icons.timer_rounded, size: 24),
              label: Text(
                s.isEn
                    ? 'Start timer · ${ChefFormatters.formatTimerSeconds(step.timerSeconds!)}'
                    : 'Запустить таймер · ${ChefFormatters.formatTimerSeconds(step.timerSeconds!)}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        if (_isAskingChef || _chefAnswer != null) ...[
          const SizedBox(height: 18),
          Card(
            color: cs.tertiaryContainer.withValues(alpha: 0.65),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_awesome_rounded, color: cs.tertiary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _isAskingChef
                        ? Text(
                            s.isEn ? 'Chef is thinking...' : 'Шеф думает...',
                            style: Theme.of(context).textTheme.bodyMedium,
                          )
                        : Text(
                            _chefAnswer!,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('ask_chef_dialog_btn'),
            onPressed: () => _promptAskChefDialog(s),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: Text(s.isEn ? 'Ask Chef AI' : 'Спросить Шефа'),
          ),
        ),
      ],
    );
  }

  Widget _buildGiantControls(
    BuildContext context,
    ColorScheme cs,
    AppStrings s,
  ) {
    final isLast = _steps.isEmpty || _currentStepIndex >= _steps.length - 1;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          border: Border(top: BorderSide(color: cs.outlineVariant)),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 68,
                child: OutlinedButton.icon(
                  key: const Key('cook_prev_step_btn'),
                  onPressed: _currentStepIndex > 0 ? () => _goPrev(s) : null,
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  label: Text(
                    s.isEn ? 'Back' : 'Назад',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 68,
              width: 68,
              child: FilledButton.tonal(
                key: const Key('cook_repeat_step_btn'),
                onPressed: () => _isSpeakingPause
                    ? _interruptAndListen(s)
                    : _readCurrentStep(s),
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                ),
                child: Icon(
                  _isSpeakingPause
                      ? Icons.stop_rounded
                      : Icons.volume_up_rounded,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: SizedBox(
                height: 68,
                child: FilledButton.icon(
                  key: const Key('cook_next_step_btn'),
                  onPressed: () => _goNext(s),
                  icon: Icon(
                    isLast
                        ? Icons.celebration_rounded
                        : Icons.arrow_forward_rounded,
                    size: 24,
                  ),
                  label: Text(
                    isLast
                        ? (s.isEn ? 'Done!' : 'Готово!')
                        : (s.isEn ? 'Next' : 'Дальше'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFinishCard(BuildContext context, ColorScheme cs, AppStrings s) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.celebration_rounded,
                  size: 44,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                s.isEn ? 'Dish is ready! 🎉' : 'Блюдо готово! 🎉',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                s.isEn
                    ? 'Snap your dish, polish lighting with AI, post to Instagram, and share the recipe card in 1 tap.'
                    : 'Снимите блюдо на столе, улучшите свет с ИИ, выложите в Инсту и отправьте рецепт друзьям в 1 тап.',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  key: const Key('finish_open_photo_studio_btn'),
                  onPressed: () => FoodPhotoStudioSheet.show(
                    context,
                    recipe: widget.recipe,
                    scaleFactor: widget.scaleFactor,
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(
                    s.isEn
                        ? 'Snap dish & enhance with AI'
                        : 'Снять блюдо и улучшить с ИИ',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.tonalIcon(
                  key: const Key('finish_open_viral_share_btn'),
                  onPressed: () => ViralRecipeShareSheet.show(
                    context,
                    recipe: widget.recipe,
                    scaleFactor: widget.scaleFactor,
                  ),
                  icon: const Icon(Icons.rocket_launch_rounded),
                  label: Text(
                    s.isEn
                        ? 'Easy, catch! Share to Instagram'
                        : 'ИЗИ, лови! Отправить в Инсту',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => setState(() => _isFinished = false),
                icon: const Icon(Icons.arrow_back_rounded, size: 18),
                label: Text(s.isEn ? 'Back to steps' : 'Вернуться к шагам'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Ingredient> _matchingIngredientsForStep(String instruction) {
    final lower = instruction.toLowerCase().replaceAll('ё', 'е');
    return widget.recipe.ingredients
        .where((ing) {
          final firstWord = ing.name
              .toLowerCase()
              .replaceAll('ё', 'е')
              .split(RegExp(r'\s+'))
              .firstWhere((w) => w.length >= 3, orElse: () => '');
          if (firstWord.isEmpty) return false;
          final stem = firstWord.length > 4
              ? firstWord.substring(0, firstWord.length - 1)
              : firstWord;
          return lower.contains(stem);
        })
        .take(4)
        .toList();
  }
}
