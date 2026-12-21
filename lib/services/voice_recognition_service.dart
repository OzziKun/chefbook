import '../models/app_settings.dart';
import '../models/recipe.dart';
import 'ai_service.dart';
import 'ingredient_parser.dart';
import 'recipe_importer_service.dart';
import 'voice_platform_adapter.dart';
import 'voice_platform_factory.dart';

class VoiceParseResult {
  final Recipe? recipe;
  final String rawTranscript;
  final String normalizedTranscript;
  final VoiceRecognitionMode effectiveMode;
  final bool usedFallbackNoKey;
  final String? warning;
  final String? error;

  const VoiceParseResult({
    this.recipe,
    required this.rawTranscript,
    required this.normalizedTranscript,
    required this.effectiveMode,
    this.usedFallbackNoKey = false,
    this.warning,
    this.error,
  });
}

/// Двухрежимный сервис голосового ввода ChefBook:
/// - Бесплатный (по умолчанию): нативное распознавание речи устройства + локальная кулинарная нормализация
/// - AI Pro: запись аудио -> Gemini multimodal / OpenAI Whisper + структурирование техкарты
class VoiceRecognitionService {
  final VoicePlatformAdapter adapter;
  final AiService aiService;
  final RecipeImporterService importerService;

  VoiceRecognitionService({
    VoicePlatformAdapter? adapter,
    AiService? aiService,
    RecipeImporterService? importerService,
  })  : adapter = adapter ?? createVoicePlatformAdapter(),
        aiService = aiService ?? AiService(),
        importerService =
            importerService ?? RecipeImporterService(aiService: aiService);

  Stream<VoiceTranscriptEvent> get transcriptStream => adapter.transcriptStream;
  Stream<String> get errorStream => adapter.errorStream;
  Stream<bool> get listeningStateStream => adapter.listeningStateStream;

  Future<VoiceCapabilities> getCapabilities() => adapter.getCapabilities();
  Future<bool> requestPermission() => adapter.requestPermission();
  Future<void> startSpeech({required String localeId}) =>
      adapter.startSpeech(localeId: localeId);
  Future<void> stopSpeech() => adapter.stopSpeech();
  Future<void> cancelSpeech() => adapter.cancelSpeech();
  Future<void> startAudioRecording() => adapter.startAudioRecording();
  Future<VoiceRecordedAudio?> stopAudioRecording() =>
      adapter.stopAudioRecording();
  Future<void> cancelAudioRecording() => adapter.cancelAudioRecording();
  Future<void> dispose() => adapter.dispose();

  /// Превращает диктовку/текст в структурированный рецепт (Free локально или AI Pro)
  Future<VoiceParseResult> parseDictatedTranscript({
    required String transcript,
    required AppSettings settings,
    VoiceRecognitionMode? modeOverride,
  }) async {
    final isEn = settings.isEnglish;
    final raw = transcript.trim();
    if (raw.isEmpty) {
      return VoiceParseResult(
        rawTranscript: '',
        normalizedTranscript: '',
        effectiveMode: modeOverride ?? settings.voiceRecognitionMode,
        error: isEn
            ? 'Transcript is empty. Speak or type a recipe first.'
            : 'Текст диктовки пуст. Продиктуйте или введите рецепт.',
      );
    }

    final mode = modeOverride ?? settings.voiceRecognitionMode;
    final normalized = normalizeSpokenRecipeText(
      raw,
      localeCode: settings.localeCode,
    );

    if (mode.isAiPro) {
      if (!settings.hasEffectiveAiAccess) {
        final local = importerService.parsePlainTextToRecipe(normalized);
        return VoiceParseResult(
          recipe: local,
          rawTranscript: raw,
          normalizedTranscript: normalized,
          effectiveMode: VoiceRecognitionMode.deviceFree,
          usedFallbackNoKey: true,
          warning: settings.isUsingTrialAiCredits &&
                  settings.freeAiCreditsRemaining <= 0
              ? (isEn
                  ? 'Free AI trial credits used up — used free local parser instead.'
                  : 'Бесплатные AI-запросы закончились — применён локальный разбор.')
              : (isEn
                  ? 'AI Pro needs an API key — used free local parser instead.'
                  : 'Для AI Pro нужен API-ключ — использован бесплатный локальный разбор.'),
        );
      }

      final aiRecipe = await aiService.extractOrTranslateRecipe(
        rawContent: raw,
        settings: settings,
        translateToRussian: false,
        targetLocale: null,
      );
      if (aiRecipe != null) {
        return VoiceParseResult(
          recipe: aiRecipe,
          rawTranscript: raw,
          normalizedTranscript: normalized,
          effectiveMode: VoiceRecognitionMode.aiPro,
        );
      }

      final fallback = importerService.parsePlainTextToRecipe(normalized);
      return VoiceParseResult(
        recipe: fallback,
        rawTranscript: raw,
        normalizedTranscript: normalized,
        effectiveMode: VoiceRecognitionMode.deviceFree,
        warning: isEn
            ? 'AI request did not return a recipe — applied free local parser.'
            : 'ИИ не ответил или не распознал структуру — применён локальный разбор.',
      );
    }

    final localRecipe = importerService.parsePlainTextToRecipe(normalized);
    return VoiceParseResult(
      recipe: localRecipe,
      rawTranscript: raw,
      normalizedTranscript: normalized,
      effectiveMode: VoiceRecognitionMode.deviceFree,
    );
  }

  /// Обрабатывает записанное аудио в режиме AI Pro -> транскрипт + техкарта
  Future<VoiceParseResult> processRecordedAudio({
    required VoiceRecordedAudio audio,
    required AppSettings settings,
  }) async {
    final isEn = settings.isEnglish;
    if (!settings.hasEffectiveAiAccess) {
      return VoiceParseResult(
        rawTranscript: '',
        normalizedTranscript: '',
        effectiveMode: VoiceRecognitionMode.deviceFree,
        usedFallbackNoKey: true,
        error: settings.isUsingTrialAiCredits &&
                settings.freeAiCreditsRemaining <= 0
            ? (isEn
                ? 'Free AI trial credits used up (0/${AppSettings.defaultFreeAiCredits}). Reset counter in Settings or add your own API key.'
                : 'Бесплатные AI-запросы закончились (0/${AppSettings.defaultFreeAiCredits}). Сбросьте счётчик в Настройках или добавьте свой ключ.')
            : (isEn
                ? 'Add an AI API key in Settings to transcribe audio in AI Pro mode.'
                : 'Добавьте AI API-ключ в Настройках для распознавания аудио в AI Pro.'),
      );
    }

    final extracted = await aiService.extractRecipeFromAudio(
      base64Audio: audio.base64Data,
      mimeType: audio.mimeType,
      settings: settings,
      localeCode: settings.localeCode,
    );

    final transcript = (extracted.transcript ?? '').trim();
    if (extracted.recipe != null) {
      final effectiveTranscript =
          transcript.isNotEmpty ? transcript : extracted.recipe!.title;
      return VoiceParseResult(
        recipe: extracted.recipe,
        rawTranscript: effectiveTranscript,
        normalizedTranscript: normalizeSpokenRecipeText(
          effectiveTranscript,
          localeCode: settings.localeCode,
        ),
        effectiveMode: VoiceRecognitionMode.aiPro,
      );
    }

    if (transcript.isNotEmpty) {
      final normalized = normalizeSpokenRecipeText(
        transcript,
        localeCode: settings.localeCode,
      );
      final local = importerService.parsePlainTextToRecipe(normalized);
      return VoiceParseResult(
        recipe: local,
        rawTranscript: transcript,
        normalizedTranscript: normalized,
        effectiveMode: VoiceRecognitionMode.deviceFree,
        warning: extracted.error ??
            (isEn
                ? 'Audio transcribed — structured using local parser.'
                : 'Аудио расшифровано — техкарта собрана локальным парсером.'),
      );
    }

    return VoiceParseResult(
      rawTranscript: '',
      normalizedTranscript: '',
      effectiveMode: VoiceRecognitionMode.aiPro,
      error: extracted.error ??
          (isEn
              ? 'Could not recognize recipe from audio.'
              : 'Не удалось распознать рецепт из аудио.'),
    );
  }

  Future<({String? text, String? error})> transcribeAudioForText({
    required VoiceRecordedAudio audio,
    required AppSettings settings,
  }) {
    return aiService.transcribeAudioToText(
      base64Audio: audio.base64Data,
      mimeType: audio.mimeType,
      settings: settings,
      localeCode: settings.localeCode,
    );
  }

  /// Нормализует разговорную RU/EN кулинарную диктовку для чистого локального разбора
  static String normalizeSpokenRecipeText(
    String raw, {
    String localeCode = 'ru',
  }) {
    var text = raw.replaceAll('\r\n', '\n').trim();
    if (text.isEmpty) return '';

    // 1. Разговорные дроби и разговорные меры (RU + EN)
    text = _replaceColloquialFractions(text);

    // 2. Словесные числа перед единицами измерения и временем (RU + EN)
    text = _replaceSpokenNumbersBeforeUnits(text);

    // 3. Нормализация длинных словесных названий единиц измерения
    text = _normalizeSpokenUnits(text);

    // 4. Структурные переносы строк для заголовков Ингредиенты / Приготовление / Для ...
    text = _insertStructuralBreaks(text);

    // 5. Разделение перечислений ингредиентов через запятую в блоке ингредиентов
    return _splitCommaIngredientsInIngredientsSection(text);
  }

  static String _replaceColloquialFractions(String input) {
    var s = input;
    const pre = r'(?<![а-яёa-z0-9])';
    const post = r'(?![а-яёa-z0-9])';

    final rules = <(RegExp, String)>[
      (RegExp('$preпол\\s*кило(?:грамма|грамм)?$post', caseSensitive: false), '500 г'),
      (RegExp('$preпол[- ]?литра$post', caseSensitive: false), '500 мл'),
      (RegExp('$preпол[- ]?литр$post', caseSensitive: false), '500 мл'),
      (RegExp('$preполтора\\s+(?:кг|кило(?:грамма|грамм)?)$post', caseSensitive: false), '1.5 кг'),
      (RegExp('$preполтора\\s+литра$post', caseSensitive: false), '1.5 л'),
      (RegExp('$preпол[- ]?стакана$post', caseSensitive: false), '0.5 стакан'),
      (RegExp('$preпол[- ]?чайной\\s+лож(?:ки|ек)$post', caseSensitive: false), '0.5 ч.л.'),
      (RegExp('$preпол[- ]?столовой\\s+лож(?:ки|ек)$post', caseSensitive: false), '0.5 ст.л.'),
      (RegExp('$preчетверть\\s+чайной\\s+лож(?:ки|ек)$post', caseSensitive: false), '0.25 ч.л.'),
      (RegExp('$preчетверть\\s+столовой\\s+лож(?:ки|ек)$post', caseSensitive: false), '0.25 ст.л.'),
      (RegExp('$preполторы\\s+(?:чайных|чайные)\\s+лож(?:ки|ек)$post', caseSensitive: false), '1.5 ч.л.'),
      (RegExp('$preполторы\\s+(?:столовых|столовые)\\s+лож(?:ки|ек)$post', caseSensitive: false), '1.5 ст.л.'),
      (RegExp('$preпол[- ]?часа$post', caseSensitive: false), '30 минут'),
      (RegExp('$preпол[- ]?минуты$post', caseSensitive: false), '30 секунд'),
      (RegExp('${pre}half\\s+a\\s+kilo(?:gram)?$post', caseSensitive: false), '500 g'),
      (RegExp('${pre}half\\s+a\\s+lit(?:er|re)$post', caseSensitive: false), '500 ml'),
      (RegExp('${pre}half\\s+a\\s+cup$post', caseSensitive: false), '0.5 cup'),
      (RegExp('${pre}half\\s+a\\s+teaspoon$post', caseSensitive: false), '0.5 tsp'),
      (RegExp('${pre}half\\s+a\\s+tablespoon$post', caseSensitive: false), '0.5 tbsp'),
      (RegExp('${pre}quarter\\s+(?:of\\s+a\\s+)?teaspoon$post', caseSensitive: false), '0.25 tsp'),
      (RegExp('${pre}quarter\\s+(?:of\\s+a\\s+)?tablespoon$post', caseSensitive: false), '0.25 tbsp'),
      (RegExp('${pre}half\\s+an\\s+hour$post', caseSensitive: false), '30 minutes'),
    ];

    for (final (regex, replacement) in rules) {
      s = s.replaceAll(regex, replacement);
    }
    return s;
  }

  static final Map<String, int> _ruNumbers = {
    'ноль': 0,
    'один': 1,
    'одна': 1,
    'одну': 1,
    'два': 2,
    'две': 2,
    'три': 3,
    'четыре': 4,
    'пять': 5,
    'шесть': 6,
    'семь': 7,
    'восемь': 8,
    'девять': 9,
    'десять': 10,
    'одиннадцать': 11,
    'двенадцать': 12,
    'тринадцать': 13,
    'четырнадцать': 14,
    'пятнадцать': 15,
    'шестнадцать': 16,
    'семнадцать': 17,
    'восемнадцать': 18,
    'девятнадцать': 19,
    'двадцать': 20,
    'тридцать': 30,
    'сорок': 40,
    'пятьдесят': 50,
    'шестьдесят': 60,
    'семьдесят': 70,
    'восемьдесят': 80,
    'девяносто': 90,
    'сто': 100,
    'двести': 200,
    'триста': 300,
    'четыреста': 400,
    'пятьсот': 500,
    'шестьсот': 600,
    'семьсот': 700,
    'восемьсот': 800,
    'девятьсот': 900,
  };

  static final Map<String, int> _enNumbers = {
    'a': 1,
    'an': 1,
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'thirteen': 13,
    'fourteen': 14,
    'fifteen': 15,
    'sixteen': 16,
    'seventeen': 17,
    'eighteen': 18,
    'nineteen': 19,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'fifty': 50,
    'sixty': 60,
    'seventy': 70,
    'eighty': 80,
    'ninety': 90,
  };

  static String _replaceSpokenNumbersBeforeUnits(String input) {
    final unitCue = RegExp(
      r'^(?:г|гр|грамм(?:а|ов)?|кг|кило(?:грамм(?:а|ов)?)?|мл|миллилитр(?:а|ов)?|л|литр(?:а|ов)?|шт|штук(?:а|и)?|ст\.?л|ч\.?л|столов(?:ая|ые|ых)|чайн(?:ая|ые|ых)|стакан(?:а|ов)?|зубчик(?:а|ов)?|щепот(?:ка|ки|ок)|пуч(?:ок|ка|ков)|мин(?:ут[аы]?)?|сек(?:унд[аы]?)?|час(?:а|ов)?|g|grams?|kg|kilograms?|ml|milliliters?|millilitres?|l|liters?|litres?|tbsp|tsp|tablespoons?|teaspoons?|cups?|cloves?|pinch(?:es)?|bunch(?:es)?|pcs|pieces?|minutes?|mins?|hours?|hrs?|seconds?|secs?)$',
      caseSensitive: false,
    );

    final lines = input.split('\n');
    final outLines = <String>[];
    for (final line in lines) {
      final tokens = line.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
      final rebuilt = <String>[];
      var i = 0;
      while (i < tokens.length) {
        final parsed = _tryParseNumberSequence(tokens, i);
        if (parsed != null && parsed.nextIndex < tokens.length) {
          final nextClean = tokens[parsed.nextIndex]
              .replaceAll(RegExp(r'^[,.;:()]+|[,.;:()]+$'), '')
              .toLowerCase();
          if (unitCue.hasMatch(nextClean)) {
            rebuilt.add('${parsed.value}');
            i = parsed.nextIndex;
            continue;
          }
        }
        rebuilt.add(tokens[i]);
        i++;
      }
      outLines.add(rebuilt.join(' '));
    }
    return outLines.join('\n');
  }

  static ({int value, int nextIndex})? _tryParseNumberSequence(
    List<String> tokens,
    int start,
  ) {
    String cleanWord(int idx) => tokens[idx]
        .replaceAll(RegExp(r'^[,.;:()]+|[,.;:()]+$'), '')
        .toLowerCase();

    var idx = start;
    var total = 0;
    var consumed = 0;

    // English pattern like "two hundred fifty"
    if (idx + 1 < tokens.length &&
        _enNumbers.containsKey(cleanWord(idx)) &&
        cleanWord(idx) != 'a' &&
        cleanWord(idx) != 'an' &&
        cleanWord(idx + 1) == 'hundred') {
      final h = _enNumbers[cleanWord(idx)]!;
      if (h >= 1 && h <= 9) {
        total += h * 100;
        idx += 2;
        consumed += 2;
        if (idx < tokens.length && cleanWord(idx) == 'and') {
          idx++;
          consumed++;
        }
      }
    }

    // Consume Russian numbers or remaining English tens/ones (up to 3 words)
    var steps = 0;
    while (idx < tokens.length && steps < 3) {
      final w = cleanWord(idx);
      if (w == 'a' || w == 'an') {
        if (consumed > 0) break;
        total = 1;
        idx++;
        consumed++;
        break;
      }
      final v = _ruNumbers[w] ?? _enNumbers[w];
      if (v == null) break;
      // Avoid merging two independent small numbers like "one two"
      if (total > 0 && v >= 100) break;
      if (total % 100 != 0 && v >= 10 && v < 100) break;
      if (total % 10 != 0 && v < 10) break;
      total += v;
      idx++;
      consumed++;
      steps++;
    }

    if (consumed == 0) return null;
    return (value: total, nextIndex: idx);
  }

  static String _normalizeSpokenUnits(String input) {
    var s = input;
    const pre = r'(?<![а-яёa-z0-9])';
    const post = r'(?![а-яёa-z0-9])';

    final rules = <(RegExp, String)>[
      (RegExp('$pre(?:граммов|грамма|грамм)$post', caseSensitive: false), 'г'),
      (RegExp('$pre(?:килограммов|килограмма|килограмм)$post', caseSensitive: false), 'кг'),
      (RegExp('$pre(?:миллилитров|миллилитра|миллилитр)$post', caseSensitive: false), 'мл'),
      (RegExp('$pre(?:литров|литра|литр)$post', caseSensitive: false), 'л'),
      (RegExp('$pre(?:столовых|столовая|столовые)\\s+лож(?:ек|ки|ка)$post', caseSensitive: false), 'ст.л.'),
      (RegExp('$pre(?:чайных|чайная|чайные)\\s+лож(?:ек|ки|ка)$post', caseSensitive: false), 'ч.л.'),
      (RegExp('$pre(?:штуки|штука|штук)$post', caseSensitive: false), 'шт'),
      (RegExp('$pre(?:зубчиков|зубчика|зубчик)$post', caseSensitive: false), 'зубчик'),
      (RegExp('$pre(?:щепоток|щепотки|щепотка)$post', caseSensitive: false), 'щепотка'),
      (RegExp('${pre}tablespoons?$post', caseSensitive: false), 'tbsp'),
      (RegExp('${pre}teaspoons?$post', caseSensitive: false), 'tsp'),
      (RegExp('${pre}millilit(?:ers|res|er|re)$post', caseSensitive: false), 'ml'),
      (RegExp('${pre}kilograms?$post', caseSensitive: false), 'kg'),
      (RegExp('${pre}grams?$post', caseSensitive: false), 'g'),
      (RegExp('${pre}lit(?:ers|res|er|re)$post', caseSensitive: false), 'L'),
    ];

    for (final (regex, replacement) in rules) {
      s = s.replaceAll(regex, replacement);
    }
    return s;
  }

  static String _insertStructuralBreaks(String input) {
    var s = input;

    // Заголовок перед "Ингредиенты" / "Ingredients" может заканчиваться точкой, двоеточием или запятой
    s = s.replaceAllMapped(
      RegExp(
        r'(?:^|[.,;:\n]\s*|\s+)(ингредиенты|состав|продукты|ingredients)(?:\s*:)?(?=\s|$)',
        caseSensitive: false,
      ),
      (m) => '\n${m.group(1)!}:\n',
    );

    s = s.replaceAllMapped(
      RegExp(
        r'(?:^|[.,;:\n]\s*|\s+)(способ приготовления|шаги приготовления|приготовление|инструкция|шаги|directions|instructions|steps)(?:\s*:)?(?=\s|$)',
        caseSensitive: false,
      ),
      (m) => '\n${m.group(1)!}:\n',
    );

    // Нумерованные озвученные шаги "Шаг 1", "Step 2"
    s = s.replaceAllMapped(
      RegExp(
        r'(?:^|[.;\n]\s*|\s+)(?:шаг|step)\s+(\d+)\s*[:.)-]?\s*',
        caseSensitive: false,
      ),
      (m) => '\n${m.group(1)}. ',
    );

    // Разделы "для соуса", "для теста", "for the sauce" разбиваем только ДО секции шагов,
    // чтобы не рвать фразы внутри инструкций вроде "соль для бульона".
    final stepHeaderMatch = RegExp(
      r'\n(?:способ приготовления|шаги приготовления|приготовление|инструкция|шаги|directions|instructions|steps):',
      caseSensitive: false,
    ).firstMatch(s);
    final preSteps =
        stepHeaderMatch != null ? s.substring(0, stepHeaderMatch.start) : s;
    final fromSteps =
        stepHeaderMatch != null ? s.substring(stepHeaderMatch.start) : '';

    final normalizedPreSteps = preSteps.replaceAllMapped(
      RegExp(
        r'(?:^|[.;\n]\s*|,\s*|\s+)(для\s+(?:соуса|теста|крема|бисквита|глазури|начинки|подачи|заправки|маринада|подливы|фарша|основы|бульона)|for\s+(?:the\s+)?(?:sauce|dough|batter|cream|sponge|glaze|filling|marinade|dressing|topping|crust|broth))\s*:?\s*',
        caseSensitive: false,
      ),
      (m) => '\n${m.group(1)!.trim()}: ',
    );

    s = '$normalizedPreSteps$fromSteps';
    s = s.replaceAll(RegExp(r':{2,}'), ':');
    return s
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[,.\s:]+'), '').trim())
        .where((l) => l.isNotEmpty)
        .join('\n');
  }

  static String _splitCommaIngredientsInIngredientsSection(String input) {
    final lines = input.split('\n');
    final out = <String>[];
    var inIngredients = false;

    for (final line in lines) {
      final lower = line.toLowerCase();
      if (RegExp(r'^(ингредиенты|состав|продукты|ingredients)\s*:?$')
          .hasMatch(lower)) {
        inIngredients = true;
        out.add(line);
        continue;
      }
      if (RegExp(
        r'^(способ приготовления|шаги приготовления|приготовление|инструкция|шаги|directions|instructions|steps)\s*:?$',
      ).hasMatch(lower)) {
        inIngredients = false;
        out.add(line);
        continue;
      }

      if (inIngredients) {
        final cleanedLine = line.replaceAll(RegExp(r'[.]+$'), '').trim();
        final sectionMatch = RegExp(r'^([^:]{2,40}):\s*(.+)$').firstMatch(cleanedLine);
        if (sectionMatch != null) {
          out.add('${sectionMatch.group(1)!.trim()}:');
          final items = IngredientParser.splitIngredientList(
            sectionMatch.group(2)!.trim(),
          );
          out.addAll(items);
          continue;
        }
        final items = IngredientParser.splitIngredientList(cleanedLine);
        if (items.length > 1) {
          out.addAll(items);
          continue;
        }
        out.add(cleanedLine);
      } else {
        out.add(line);
      }
    }

    return out.where((l) => l.trim().isNotEmpty).join('\n');
  }
}
