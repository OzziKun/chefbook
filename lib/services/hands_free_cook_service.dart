import '../models/app_settings.dart';
import '../models/ingredient.dart';
import '../models/recipe.dart';
import 'ai_service.dart';
import 'ingredient_parser.dart';

enum HandsFreeCommandType {
  nextStep,
  previousStep,
  repeatStep,
  startTimer,
  stopAll,
  finishCooking,
  wakeAck,
  askChef,
  unknown,
}

class HandsFreeCommand {
  final HandsFreeCommandType type;
  final int? durationSeconds;
  final String? question;
  final String rawText;

  const HandsFreeCommand({
    required this.type,
    required this.rawText,
    this.durationSeconds,
    this.question,
  });
}

/// Детерминированный парсер голосовых команд для режима «Без рук» (RU + EN):
/// мгновенные локальные команды ($0 токенов, 0 мс задержки) + маршрутизация вопросов к ИИ-шефу.
abstract final class HandsFreeCommandParser {
  static HandsFreeCommand parse(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return const HandsFreeCommand(
        type: HandsFreeCommandType.unknown,
        rawText: '',
      );
    }

    final lower = trimmed.toLowerCase().replaceAll('ё', 'е');

    // 0. Одиночное обращение «Шеф» / «Эй, шеф» / «Chef» → отклик «Слушаю!»
    if (RegExp(
      r'^(?:(?:эй|hey|окей|ok)[,!\s]+)?(?:шеф|помощник|chef)[,!.\s]*$',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.wakeAck,
        rawText: trimmed,
      );
    }

    // 1. Обращение к шефу с хвостом → сначала проверяем локальную команду, иначе askChef
    final wakeMatch = RegExp(
      r'^(?:(?:эй|hey|окей|ok)[,!\s]+)?(?:шеф|помощник|chef)[,:\s]+(.+)$',
      caseSensitive: false,
    ).firstMatch(lower);
    if (wakeMatch != null) {
      final q = trimmed
          .substring(trimmed.length - wakeMatch.group(1)!.length)
          .trim();
      if (q.isEmpty) {
        return HandsFreeCommand(
          type: HandsFreeCommandType.wakeAck,
          rawText: trimmed,
        );
      }
      final tailCmd = parse(q);
      if (tailCmd.type == HandsFreeCommandType.nextStep ||
          tailCmd.type == HandsFreeCommandType.previousStep ||
          tailCmd.type == HandsFreeCommandType.repeatStep ||
          tailCmd.type == HandsFreeCommandType.startTimer ||
          tailCmd.type == HandsFreeCommandType.stopAll ||
          tailCmd.type == HandsFreeCommandType.finishCooking) {
        return tailCmd;
      }
      return HandsFreeCommand(
        type: HandsFreeCommandType.askChef,
        question: q,
        rawText: trimmed,
      );
    }

    final looksLikeQuestion = lower.contains('?') ||
        RegExp(
          r'^(?:сколько|чем\s+заменить|можно\s+ли|какая\s+температур|какой\s+огонь|почему|как\s+понять|что\s+если|how\s+much|how\s+many|what\s+can\s+i\s+sub|what\s+temp|can\s+i\s+use|why\s+)',
          caseSensitive: false,
        ).hasMatch(lower);
    if (looksLikeQuestion) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.askChef,
        question: trimmed,
        rawText: trimmed,
      );
    }

    // 2. Команды таймера («таймер 10 минут», «поставь таймер на 5 минут», «засеки полчаса», «timer 10 min»)
    if (RegExp(
      r'(?:^|[^\p{L}\p{N}])(?:таймер|засеки|timer)(?:$|[^\p{L}\p{N}])',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(lower)) {
      int? sec;
      if (lower.contains('полчаса') || lower.contains('half hour') || lower.contains('half an hour')) {
        sec = 1800;
      } else if (lower.contains('полминуты') || lower.contains('half a minute')) {
        sec = 30;
      } else {
        sec = IngredientParser.extractTimerSeconds(lower);
      }
      return HandsFreeCommand(
        type: HandsFreeCommandType.startTimer,
        durationSeconds: (sec != null && sec > 0) ? sec : null,
        rawText: trimmed,
      );
    }

    // 3. Финиш готовки
    if (RegExp(
      r'(?:блюдо\s+готово|закончить\s+готовк|готово\s+все|финиш|finish\s+cooking|done\s+cooking|all\s+done)',
      caseSensitive: false,
    ).hasMatch(lower)) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.finishCooking,
        rawText: trimmed,
      );
    }

    // 4. Остановить речь / пауза
    if (RegExp(
      r'(?:^|[^\p{L}\p{N}])(?:стоп|пауза|тихо|хватит|молчи|stop|pause|quiet|silence)(?:$|[^\p{L}\p{N}])',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(lower)) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.stopAll,
        rawText: trimmed,
      );
    }

    // 5. Назад / предыдущий шаг
    if (RegExp(
      r'(?:^|[^\p{L}\p{N}])(?:назад|предыдущ\p{L}*|вернись|back|previous)(?:$|[^\p{L}\p{N}])',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(lower)) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.previousStep,
        rawText: trimmed,
      );
    }

    // 6. Повторить / прочитать шаг
    if (RegExp(
      r'(?:^|[^\p{L}\p{N}])(?:повтори\p{L}*|прочитай\p{L}*|еще\s+раз|repeat|read\s+again|read\s+step)(?:$|[^\p{L}\p{N}])',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(lower)) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.repeatStep,
        rawText: trimmed,
      );
    }

    // 7. Дальше / следующий шаг
    if (RegExp(
      r'(?:^|[^\p{L}\p{N}])(?:дальше|следующ\p{L}*|вперед|next|forward|continue)(?:$|[^\p{L}\p{N}])',
      unicode: true,
      caseSensitive: false,
    ).hasMatch(lower)) {
      return HandsFreeCommand(
        type: HandsFreeCommandType.nextStep,
        rawText: trimmed,
      );
    }

    return HandsFreeCommand(
      type: HandsFreeCommandType.unknown,
      rawText: trimmed,
    );
  }
}

/// Оркестратор ответов су-шефа в режиме готовки без рук:
/// быстрый офлайн-поиск ингредиентов с учётом масштаба + опциональный ИИ-ответ.
class HandsFreeCookService {
  final AiService _aiService;

  HandsFreeCookService({AiService? aiService})
      : _aiService = aiService ?? AiService();

  Future<({String answer, bool usedAi})> answerChefQuestion({
    required Recipe recipe,
    required int currentStepIndex,
    required double scaleFactor,
    required String question,
    required AppSettings settings,
  }) async {
    final isEn = settings.isEnglish;
    final localMatch = _tryMatchLocalIngredient(
      recipe: recipe,
      scaleFactor: scaleFactor,
      question: question,
      isEn: isEn,
    );

    if (localMatch != null &&
        RegExp(
          r'(?:сколько|how\s+much|how\s+many|количество)',
          caseSensitive: false,
        ).hasMatch(question)) {
      return (answer: localMatch, usedAi: false);
    }

    String? aiError;
    if (settings.hasEffectiveAiAccess) {
      final aiRes = await _aiService.askChefDuringCooking(
        recipe: recipe,
        currentStepIndex: currentStepIndex,
        scaleFactor: scaleFactor,
        question: question,
        settings: settings,
      );
      if (aiRes.answer != null && aiRes.answer!.trim().isNotEmpty) {
        return (answer: aiRes.answer!.trim(), usedAi: true);
      }
      aiError = aiRes.error?.trim();
    }

    if (localMatch != null) {
      return (answer: localMatch, usedAi: false);
    }

    final safeIdx = recipe.steps.isEmpty
        ? 0
        : currentStepIndex.clamp(0, recipe.steps.length - 1);
    final stepHint = recipe.steps.isNotEmpty
        ? recipe.steps[safeIdx].instruction
        : '';
    if (!settings.hasEffectiveAiAccess) {
      final exhausted = settings.isUsingTrialAiCredits &&
          settings.freeAiCreditsRemaining <= 0;
      return (
        answer: exhausted
            ? (isEn
                ? 'Free AI trial credits used up (0/${AppSettings.defaultFreeAiCredits}). Reset counter in Settings or add your own key. Current step: $stepHint'
                : 'Бесплатные AI-запросы закончились (0/${AppSettings.defaultFreeAiCredits}). Сбросьте счётчик в Настройках или добавьте свой ключ. Текущий шаг: $stepHint')
            : (isEn
                ? 'Add an AI key in Settings for smart cooking tips. Current step: $stepHint'
                : 'Добавьте AI-ключ в Настройках для умных советов шефа. Текущий шаг: $stepHint'),
        usedAi: false,
      );
    }

    final errDetail = (aiError != null && aiError.isNotEmpty)
        ? (aiError.length > 120 ? '${aiError.substring(0, 117)}...' : aiError)
        : null;
    return (
      answer: isEn
          ? (errDetail != null
              ? 'Could not reach AI Chef ($errDetail). Current step: $stepHint'
              : 'Could not reach AI Chef right now. Current step: $stepHint')
          : (errDetail != null
              ? 'Нет связи с ИИ-шефом ($errDetail). Текущий шаг: $stepHint'
              : 'Сейчас нет связи с ИИ-шефом. Текущий шаг: $stepHint'),
      usedAi: false,
    );
  }

  String? _tryMatchLocalIngredient({
    required Recipe recipe,
    required double scaleFactor,
    required String question,
    required bool isEn,
  }) {
    final normQ = question.toLowerCase().replaceAll('ё', 'е');
    final qWords = normQ
        .split(RegExp(r'[^a-zа-я0-9]+'))
        .where((w) => w.length >= 3)
        .toList();
    if (qWords.isEmpty) return null;

    Ingredient? best;
    var bestScore = 0;

    for (final ing in recipe.ingredients) {
      final normName = ing.name.toLowerCase().replaceAll('ё', 'е');
      final iWords = normName
          .split(RegExp(r'[^a-zа-я0-9]+'))
          .where((w) => w.length >= 3)
          .toList();
      var score = 0;
      for (final qw in qWords) {
        final qStem = qw.length >= 4 ? qw.substring(0, qw.length - 1) : qw;
        for (final iw in iWords) {
          final iStem = iw.length >= 4 ? iw.substring(0, iw.length - 1) : iw;
          if (iw.startsWith(qStem) || qw.startsWith(iStem)) {
            score += 2;
          }
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = ing;
      }
    }

    if (best == null || bestScore == 0) return null;
    final scaled = best.amount * scaleFactor;
    final amtStr = scaled > 0
        ? (scaled == scaled.roundToDouble()
            ? scaled.round().toString()
            : scaled.toStringAsFixed(1))
        : '';
    final qty = amtStr.isNotEmpty
        ? '$amtStr ${best.unit}'.trim()
        : (best.unit.isNotEmpty ? best.unit : (isEn ? 'to taste' : 'по вкусу'));
    return isEn
        ? 'You need $qty of ${best.name}.'
        : 'Нужно ${best.name}: $qty.';
  }
}
