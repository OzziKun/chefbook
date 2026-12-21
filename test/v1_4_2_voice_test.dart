import 'dart:async';
import 'dart:convert';

import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/backup_payload.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/screens/settings_screen.dart';
import 'package:chef_recipe_box/services/ai_service.dart';
import 'package:chef_recipe_box/services/voice_platform_adapter.dart';
import 'package:chef_recipe_box/services/voice_recognition_service.dart';
import 'package:chef_recipe_box/widgets/voice_dictation_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeVoicePlatformAdapter implements VoicePlatformAdapter {
  final VoiceCapabilities capabilities;
  final bool permissionGranted;
  final VoiceRecordedAudio? nextRecordedAudio;

  final _transcriptCtrl = StreamController<VoiceTranscriptEvent>.broadcast();
  final _errorCtrl = StreamController<String>.broadcast();
  final _listeningCtrl = StreamController<bool>.broadcast();
  final _speakingCtrl = StreamController<bool>.broadcast();

  String? lastStartedLocale;
  bool speechStarted = false;
  int startSpeechCount = 0;
  bool audioStarted = false;
  final List<String> spokenTexts = [];

  FakeVoicePlatformAdapter({
    this.capabilities = const VoiceCapabilities(
      speechAvailable: true,
      audioRecordingAvailable: true,
    ),
    this.permissionGranted = true,
    this.nextRecordedAudio,
  });

  void emitTranscript(String text, {bool isFinal = true}) {
    _transcriptCtrl.add(VoiceTranscriptEvent(text: text, isFinal: isFinal));
  }

  void emitListening(bool listening) {
    _listeningCtrl.add(listening);
  }

  void emitError(String error) {
    _errorCtrl.add(error);
  }

  void emitSpeaking(bool speaking) {
    _speakingCtrl.add(speaking);
  }

  @override
  Stream<VoiceTranscriptEvent> get transcriptStream => _transcriptCtrl.stream;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Stream<bool> get listeningStateStream => _listeningCtrl.stream;

  @override
  Stream<bool> get speakingStateStream => _speakingCtrl.stream;

  @override
  Future<VoiceCapabilities> getCapabilities() async => capabilities;

  @override
  Future<bool> requestPermission() async => permissionGranted;

  @override
  Future<void> startSpeech({required String localeId}) async {
    speechStarted = true;
    startSpeechCount++;
    lastStartedLocale = localeId;
    _listeningCtrl.add(true);
  }

  @override
  Future<void> stopSpeech() async {
    speechStarted = false;
    _listeningCtrl.add(false);
  }

  @override
  Future<void> cancelSpeech() async {
    speechStarted = false;
    _listeningCtrl.add(false);
  }

  @override
  Future<void> startAudioRecording() async {
    audioStarted = true;
    _listeningCtrl.add(true);
  }

  @override
  Future<VoiceRecordedAudio?> stopAudioRecording() async {
    audioStarted = false;
    _listeningCtrl.add(false);
    return nextRecordedAudio ??
        VoiceRecordedAudio(
          base64Data: base64Encode(utf8.encode('fake-audio-bytes')),
          mimeType: 'audio/mp4',
          durationMs: 2400,
        );
  }

  @override
  Future<void> cancelAudioRecording() async {
    audioStarted = false;
    _listeningCtrl.add(false);
  }

  @override
  Future<void> speak(String text, {required String localeId}) async {
    spokenTexts.add(text);
  }

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<void> dispose() async {
    await _transcriptCtrl.close();
    await _errorCtrl.close();
    await _listeningCtrl.close();
    await _speakingCtrl.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('VoiceRecognitionMode Settings & Backup Sync', () {
    test('AppSettings defaults to deviceFree and round-trips through JSON', () {
      const defaults = AppSettings();
      expect(defaults.voiceRecognitionMode, VoiceRecognitionMode.deviceFree);
      expect(defaults.voiceRecognitionMode.isAiPro, isFalse);

      final updated = defaults.copyWith(
        voiceRecognitionMode: VoiceRecognitionMode.aiPro,
      );
      final encoded = updated.toJson();
      expect(encoded['voiceRecognitionMode'], 'aiPro');

      final decoded = AppSettings.fromJson(encoded);
      expect(decoded.voiceRecognitionMode, VoiceRecognitionMode.aiPro);
      expect(decoded.voiceRecognitionMode.isAiPro, isTrue);

      expect(
        VoiceRecognitionMode.fromString('unknown_mode'),
        VoiceRecognitionMode.deviceFree,
      );
    });

    test('AppProvider buildSafeSettingsMap and importBackupJson sync voiceRecognitionMode',
        () async {
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      addTearDown(app.dispose);

      expect(
        app.settings.voiceRecognitionMode,
        VoiceRecognitionMode.deviceFree,
      );
      await app.setVoiceRecognitionMode(VoiceRecognitionMode.aiPro);
      expect(app.settings.voiceRecognitionMode, VoiceRecognitionMode.aiPro);

      final safe = app.buildSafeSettingsMap();
      expect(safe['voiceRecognitionMode'], 'aiPro');

      // Reset to free locally, then restore newer remote payload with aiPro
      await app.setVoiceRecognitionMode(VoiceRecognitionMode.deviceFree);
      expect(
        app.settings.voiceRecognitionMode,
        VoiceRecognitionMode.deviceFree,
      );

      final futureTs = DateTime.now().toUtc().add(const Duration(minutes: 5));
      final payload = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: futureTs,
        appVersion: '1.4.2',
        recipes: const [],
        categories: const [],
        tags: const [],
        shoppingItems: const [],
        mealPlanEntries: const [],
        notes: const [],
        safeSettings: {
          ...safe,
          'settingsUpdatedAt': futureTs.toIso8601String(),
        },
      );
      await app.importBackupJson(
        jsonEncode(payload.toJson()),
        merge: true,
      );
      expect(app.settings.voiceRecognitionMode, VoiceRecognitionMode.aiPro);
    });
  });

  group('Free Spoken Normalization & Local Parsing', () {
    test('RU spoken culinary dictation with fractions, numbers, sections & timer',
        () async {
      final fake = FakeVoicePlatformAdapter();
      final service = VoiceRecognitionService(adapter: fake);
      addTearDown(service.dispose);

      const spoken =
          'Домашний борщ. Ингредиенты: для бульона триста грамм говядины, пол-литра воды, для заправки полкило картофеля, пол чайной ложки соли. Приготовление: варить картофель полчаса и добавить соль для бульона.';

      final normalized = VoiceRecognitionService.normalizeSpokenRecipeText(
        spoken,
        localeCode: 'ru',
      );
      expect(normalized, contains('300 г говядины'));
      expect(normalized, contains('500 мл воды'));
      expect(normalized, contains('500 г картофеля'));
      expect(normalized, contains('0.5 ч.л. соли'));
      expect(normalized, contains('30 минут'));

      final res = await service.parseDictatedTranscript(
        transcript: spoken,
        settings: const AppSettings(localeCode: 'ru'),
      );
      expect(res.effectiveMode, VoiceRecognitionMode.deviceFree);
      expect(res.recipe, isNotNull);
      final recipe = res.recipe!;
      expect(recipe.title, 'Домашний борщ');
      expect(recipe.ingredients.length, 4);
      expect(recipe.ingredients[0].amount, 300);
      expect(recipe.ingredients[0].unit, 'г');
      expect(recipe.ingredients[0].section?.toLowerCase(), 'для бульона');
      expect(recipe.ingredients[2].amount, 500);
      expect(recipe.ingredients[2].section?.toLowerCase(), 'для заправки');
      expect(recipe.steps.length, 1);
      expect(recipe.steps.first.timerSeconds, 1800);
    });

    test('EN spoken culinary dictation parses amounts, units, sections & timer',
        () async {
      final fake = FakeVoicePlatformAdapter();
      final service = VoiceRecognitionService(adapter: fake);
      addTearDown(service.dispose);

      const spoken =
          'Pasta Pomodoro. Ingredients: two hundred grams spaghetti, for the sauce two hundred fifty grams tomatoes, half a teaspoon salt. Steps: simmer sauce for half an hour.';

      final res = await service.parseDictatedTranscript(
        transcript: spoken,
        settings: const AppSettings(localeCode: 'en'),
      );
      expect(res.effectiveMode, VoiceRecognitionMode.deviceFree);
      expect(res.normalizedTranscript, contains('200 g spaghetti'));
      expect(res.normalizedTranscript, contains('0.5 tsp salt'));
      expect(res.normalizedTranscript, contains('30 minutes'));
      final recipe = res.recipe!;
      expect(recipe.title, 'Pasta Pomodoro');
      expect(recipe.ingredients.length, 3);
      expect(recipe.ingredients[0].amount, 200);
      expect(recipe.ingredients[0].unit, 'г');
      expect(recipe.ingredients[1].amount, 250);
      expect(recipe.ingredients[1].section?.toLowerCase(), 'for the sauce');
      expect(recipe.ingredients[2].amount, 0.5);
      expect(recipe.ingredients[2].unit, 'ч.л.');
      expect(recipe.steps.single.timerSeconds, 1800);
    });
  });

  group('AI Pro Audio & Test Endpoint (MockClient)', () {
    test('Gemini extractRecipeFromAudio sends inlineData and returns transcript + sectioned recipe',
        () async {
      Map<String, dynamic>? capturedBody;
      final client = MockClient((request) async {
        expect(request.url.host, 'generativelanguage.googleapis.com');
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'transcript':
                            'Медовик. Для коржей 300 г муки, 100 г масла. Выпекать 15 минут.',
                        'title': 'Медовик',
                        'description': 'Нежный торт',
                        'prepTimeMinutes': 20,
                        'cookTimeMinutes': 15,
                        'servings': 8,
                        'ingredients': [
                          {
                            'name': 'Мука',
                            'amount': 300,
                            'unit': 'г',
                            'section': 'Для коржей',
                          },
                          {
                            'name': 'Масло сливочное',
                            'amount': 100,
                            'unit': 'г',
                            'section': 'Для коржей',
                          },
                        ],
                        'steps': [
                          {
                            'instruction': 'Выпекать коржи 15 минут',
                            'timerSeconds': 900,
                            'section': 'Для коржей',
                          },
                        ],
                      }),
                    },
                  ],
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final ai = AiService(client: client);
      final res = await ai.extractRecipeFromAudio(
        base64Audio: base64Encode(utf8.encode('audio-payload')),
        mimeType: 'audio/mp4',
        settings: const AppSettings(
          localeCode: 'ru',
          aiProvider: AiProvider.gemini,
          aiApiKey: 'test-gemini-key',
          voiceRecognitionMode: VoiceRecognitionMode.aiPro,
        ),
      );

      expect(res.error, isNull);
      expect(res.transcript, contains('Медовик'));
      expect(res.recipe, isNotNull);
      expect(res.recipe!.title, 'Медовик');
      expect(res.recipe!.ingredients.first.section, 'Для коржей');
      expect(res.recipe!.steps.first.timerSeconds, 900);

      final parts =
          ((capturedBody!['contents'] as List).first as Map)['parts'] as List;
      final inlineData = (parts.first as Map)['inlineData'] as Map;
      expect(inlineData['mimeType'], 'audio/mp4');
      expect(inlineData['data'], base64Encode(utf8.encode('audio-payload')));
    });

    test('OpenAI extractRecipeFromAudio calls Whisper multipart then GPT chat completions',
        () async {
      final calledPaths = <String>[];
      final client = MockClient((request) async {
        calledPaths.add(request.url.path);
        if (request.url.path == '/v1/audio/transcriptions') {
          expect(request.headers['Authorization'], 'Bearer sk-test-openai');
          return http.Response(
            jsonEncode({
              'text': 'Паста карбонара. Ингредиенты: 200 г спагетти, 100 г бекона.',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'title': 'Паста карбонара',
                    'description': 'Классика',
                    'prepTimeMinutes': 5,
                    'cookTimeMinutes': 12,
                    'servings': 2,
                    'ingredients': [
                      {'name': 'Спагетти', 'amount': 200, 'unit': 'г'},
                      {'name': 'Бекон', 'amount': 100, 'unit': 'г'},
                    ],
                    'steps': [
                      {'instruction': 'Отварить пасту 10 минут', 'timerSeconds': 600},
                    ],
                  }),
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final ai = AiService(client: client);
      final res = await ai.extractRecipeFromAudio(
        base64Audio: base64Encode(utf8.encode('whisper-bytes')),
        mimeType: 'audio/webm;codecs=opus',
        settings: const AppSettings(
          localeCode: 'ru',
          aiProvider: AiProvider.openai,
          aiApiKey: 'sk-test-openai',
          voiceRecognitionMode: VoiceRecognitionMode.aiPro,
        ),
      );

      expect(
        calledPaths,
        ['/v1/audio/transcriptions', '/v1/chat/completions'],
      );
      expect(res.error, isNull);
      expect(res.transcript, contains('Паста карбонара'));
      expect(res.recipe!.title, 'Паста карбонара');
      expect(res.recipe!.ingredients.length, 2);
    });

    test('AI Pro falls back gracefully to Free local parser when API key is missing',
        () async {
      final service = VoiceRecognitionService(
        adapter: FakeVoicePlatformAdapter(),
      );
      addTearDown(service.dispose);

      final res = await service.parseDictatedTranscript(
        transcript: 'Блины. Ингредиенты: 200 г муки, пол-литра молока.',
        settings: const AppSettings(
          localeCode: 'ru',
          voiceRecognitionMode: VoiceRecognitionMode.aiPro,
          aiApiKey: '',
          freeAiCreditsRemaining: 0,
        ),
      );

      expect(res.usedFallbackNoKey, isTrue);
      expect(res.effectiveMode, VoiceRecognitionMode.deviceFree);
      expect(res.warning, isNotNull);
      expect(res.recipe, isNotNull);
      expect(res.recipe!.ingredients.length, 2);
    });

    test('AiService.testVoiceProConnection validates missing key, HTTP error, and valid response',
        () async {
      final aiEmpty = AiService();
      final missingRes = await aiEmpty.testVoiceProConnection(
        const AppSettings(
          localeCode: 'ru',
          aiApiKey: '',
          freeAiCreditsRemaining: 0,
        ),
      );
      expect(missingRes.ok, isFalse);

      final ai401 = AiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'message': 'Invalid key', 'status': 'UNAUTHENTICATED'},
            }),
            401,
          ),
        ),
      );
      final errRes = await ai401.testVoiceProConnection(
        const AppSettings(localeCode: 'ru', aiApiKey: 'bad-key'),
      );
      expect(errRes.ok, isFalse);
      expect(errRes.message, contains('401'));

      final aiOk = AiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'title': 'Борщ домашний',
                          'ingredients': [
                            {'name': 'Говядина', 'amount': 200, 'unit': 'г'},
                            {'name': 'Картофель', 'amount': 500, 'unit': 'г'},
                          ],
                          'steps': [
                            {'instruction': 'Варить 30 минут', 'timerSeconds': 1800},
                          ],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final okRes = await aiOk.testVoiceProConnection(
        const AppSettings(localeCode: 'ru', aiApiKey: 'valid-key'),
      );
      expect(okRes.ok, isTrue);
      expect(okRes.sampleRecipe, isNotNull);
      expect(okRes.message, contains('Борщ домашний'));
    });
  });

  group('Voice UI Flows (360x800)', () {
    testWidgets(
        'SettingsScreen defaults voice to Free, switches to AI Pro, saves key and runs Test Pro check',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final mockAi = AiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'title': 'Борщ домашний',
                          'ingredients': [
                            {'name': 'Говядина', 'amount': 200, 'unit': 'г'},
                          ],
                          'steps': [
                            {'instruction': 'Варить 30 минут', 'timerSeconds': 1800},
                          ],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final app = AppProvider(aiService: mockAi);
      await app.initialize(systemLanguageCode: 'ru');
      await app.completeOnboarding();
      addTearDown(app.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to Voice Recognition block in Layer 2
      await tester.scrollUntilVisible(
        find.byKey(const Key('voice_mode_selector')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Free is default
      expect(
        app.settings.voiceRecognitionMode,
        VoiceRecognitionMode.deviceFree,
      );
      expect(find.byKey(const Key('voice_pro_api_key_field')), findsNothing);

      // Switch to AI Pro
      await tester.tap(find.text('AI Pro').first);
      await tester.pumpAndSettle();
      expect(app.settings.voiceRecognitionMode, VoiceRecognitionMode.aiPro);

      // Scroll so inline AI key & Test Pro buttons are comfortably centered
      await tester.scrollUntilVisible(
        find.byKey(const Key('voice_pro_test_btn')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('voice_pro_api_key_field')),
        'test-pro-key-123',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('voice_pro_save_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('voice_pro_save_btn')));
      await tester.pumpAndSettle();
      expect(app.settings.aiApiKey, 'test-pro-key-123');

      await tester.ensureVisible(find.byKey(const Key('voice_pro_test_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('voice_pro_test_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Борщ домашний'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'VoiceDictationSheet records and saves recipe in both Free mode and AI Pro audio mode',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final fakeAdapter = FakeVoicePlatformAdapter();
      final mockAi = AiService(
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text': jsonEncode({
                          'transcript':
                              'Тарт татен. Для карамели 100 г сахара, 50 г масла.',
                          'title': 'Тарт Татен AI',
                          'ingredients': [
                            {
                              'name': 'Сахар',
                              'amount': 100,
                              'unit': 'г',
                              'section': 'Для карамели',
                            },
                            {
                              'name': 'Масло',
                              'amount': 50,
                              'unit': 'г',
                              'section': 'Для карамели',
                            },
                          ],
                          'steps': [
                            {'instruction': 'Карамелизовать сахар 10 минут', 'timerSeconds': 600},
                          ],
                        }),
                      },
                    ],
                  },
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );

      final app = AppProvider(
        aiService: mockAi,
        voiceService: VoiceRecognitionService(
          adapter: fakeAdapter,
          aiService: mockAi,
        ),
      );
      await app.initialize(systemLanguageCode: 'ru');
      await app.completeOnboarding();
      addTearDown(app.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => Center(
                  child: FilledButton(
                    onPressed: () => VoiceDictationSheet.showForRecipe(ctx),
                    child: const Text('Open Voice'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialCount = app.recipes.length;

      // 1. Free mode dictation -> Save
      await tester.tap(find.text('Open Voice'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.mic_rounded));
      await tester.pumpAndSettle();
      expect(fakeAdapter.speechStarted, isTrue);

      fakeAdapter.emitTranscript(
        'Омлет с сыром. Ингредиенты: 3 шт яйца, 50 г сыра. Приготовление: жарить 5 минут.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.stop_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Омлет с сыром'), findsOneWidget);
      expect(find.text('Free'), findsWidgets);

      await tester.tap(find.text('Сохранить рецепт'));
      await tester.pumpAndSettle();
      expect(app.recipes.length, initialCount + 1);

      // 2. AI Pro audio mode -> Gemini multimodal -> Preview
      await app.updateSettings(
        app.settings.copyWith(
          voiceRecognitionMode: VoiceRecognitionMode.aiPro,
          aiApiKey: 'key-for-pro',
        ),
      );

      await tester.tap(find.text('Open Voice'));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.mic_rounded));
      await tester.pumpAndSettle();
      expect(fakeAdapter.audioStarted, isTrue);

      await tester.tap(find.byIcon(Icons.stop_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Тарт Татен AI'), findsOneWidget);
      expect(find.text('Для карамели'), findsOneWidget);
      expect(find.text('Сохранить рецепт'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
