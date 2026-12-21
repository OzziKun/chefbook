import 'dart:convert';

import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/screens/hands_free_cook_screen.dart';
import 'package:chef_recipe_box/screens/settings_screen.dart';
import 'package:chef_recipe_box/services/ai_service.dart';
import 'package:chef_recipe_box/services/hands_free_cook_service.dart';
import 'package:chef_recipe_box/services/ingredient_parser.dart';
import 'package:chef_recipe_box/services/recipe_importer_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'v1_4_2_voice_test.dart' show FakeVoicePlatformAdapter;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  group('v2.0.1 TikTok, Shorts, Reels & IngredientParser fixes', () {
    test('IngredientParser handles leading dash without space and чл/стл units', () {
      final ing1 = IngredientParser.parseLine('-300 мл кефира');
      expect(ing1.amount, 300);
      expect(ing1.unit, 'мл');
      expect(ing1.name.toLowerCase(), contains('кефир'));

      final ing2 = IngredientParser.parseLine('- 1 чл соли');
      expect(ing2.amount, 1);
      expect(ing2.unit, 'ч.л.');
      expect(ing2.name.toLowerCase(), contains('сол'));

      final ing3 = IngredientParser.parseLine('- 3 стл раст масла');
      expect(ing3.amount, 3);
      expect(ing3.unit, 'ст.л.');
      expect(ing3.name.toLowerCase(), contains('масл'));
    });

    test('imports TikTok __UNIVERSAL_DATA_FOR_REHYDRATION__ with sections, units, no hashtags, and share text URL', () async {
      final rehydration = {
        '__DEFAULT_SCOPE__': {
          'webapp.video-detail': {
            'shareMeta': {
              'title': 'Вкусно и Просто в TikTok',
              'desc': 'Fallback desc',
            },
            'itemInfo': {
              'itemStruct': {
                'desc': 'Хачапури на завтрак за 15 минут',
                'author': {'nickname': 'Вкусно и Просто', 'uniqueId': 'vkysnue_receptu'},
                'video': {'cover': 'https://cdn.tiktok.com/khachapuri.jpg'},
                'contents': [
                  {'desc': 'Хачапури на завтрак за 15 минут'},
                  {'desc': ''},
                  {'desc': 'Ингредиенты:'},
                  {'desc': '-300 мл кефира'},
                  {'desc': '- 1 яйцо'},
                  {'desc': '- 1 чл соли'},
                  {'desc': '- 1 чл сахара'},
                  {'desc': '- 3 ст.л раст масла'},
                  {'desc': '- 450 гр муки'},
                  {'desc': ''},
                  {'desc': 'Для начинки:'},
                  {'desc': '- 350 гр сыра (сулугуни)'},
                  {'desc': '- 1 яйцо'},
                  {'desc': ''},
                  {'desc': 'Приготовление:'},
                  {'desc': 'Смешать венчиком все ингредиенты, обжарить 5 минут.'},
                  {'desc': ''},
                  {'desc': '#хачапури #завтрак #рецепт'},
                ],
              },
            },
          },
        },
      };

      final tiktokHtml =
          '<html><body><script id="__UNIVERSAL_DATA_FOR_REHYDRATION__" type="application/json">${jsonEncode(rehydration)}</script></body></html>';

      Uri? requestedUri;
      final client = MockClient((req) async {
        requestedUri = req.url;
        if (req.url.toString().contains('vt.tiktok.com/ZSGtYhubo')) {
          return http.Response.bytes(
            utf8.encode(tiktokHtml),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response('', 404);
      });

      final importer = RecipeImporterService(client: client);
      final res = await importer.importFromUrl(
        url: 'Смотри рецепт https://vt.tiktok.com/ZSGtYhubo/',
        settings: const AppSettings(localeCode: 'ru', freeAiCreditsRemaining: 0),
      );

      expect(requestedUri?.host, 'vt.tiktok.com');
      expect(res.isSuccess, isTrue);
      expect(res.recipe!.title, 'Хачапури на завтрак за 15 минут');
      expect(res.recipe!.photoUrl, 'https://cdn.tiktok.com/khachapuri.jpg');
      expect(res.recipe!.ingredients.any((i) => i.name.toLowerCase().contains('кефир') && i.amount == 300), isTrue);
      expect(res.recipe!.ingredients.any((i) => i.unit == 'ч.л.' && i.name.toLowerCase().contains('сол')), isTrue);
      expect(res.recipe!.ingredients.any((i) => i.section == 'Для начинки'), isTrue);
      expect(res.recipe!.steps.length, 1);
      expect(res.recipe!.steps.any((s) => s.instruction.contains('#хачапури')), isFalse);
    });

    test('rejects YouTube Shorts when shortDescription is empty and meta description is YouTube slogan', () async {
      final client = MockClient((req) async {
        final url = req.url.toString();
        if (url.contains('youtube.com/oembed')) {
          return http.Response(
            jsonEncode({
              'title': 'Этому рецепту хачапури более 40 лет',
              'thumbnail_url': 'https://i.ytimg.com/vi/c3kh632-hWI/hqdefault.jpg',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('youtube.com/shorts')) {
          return http.Response.bytes(
            utf8.encode(
              '<html><head>'
              '<meta name="description" content="Смотрите любимые видео, слушайте любимые песни, загружайте собственные ролики и делитесь ими с друзьями, близкими и целым миром." />'
              '</head><body><script>{"shortDescription":""}</script></body></html>',
            ),
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response('', 404);
      });

      final importer = RecipeImporterService(client: client);
      final res = await importer.importFromUrl(
        url: 'https://www.youtube.com/shorts/c3kh632-hWI',
        settings: const AppSettings(localeCode: 'ru', freeAiCreditsRemaining: 0),
      );

      expect(res.isSuccess, isFalse);
      expect(res.error, isNotNull);
    });

    test('recognizes instagram.com/share/ URLs and filters platform placeholders', () {
      expect(
        RecipeImporterService.isSocialVideoUrl('https://www.instagram.com/share/BAabcdef/'),
        isTrue,
      );
      expect(
        RecipeImporterService.isSocialVideoUrl('https://instagr.am/p/ABC123/'),
        isTrue,
      );
      expect(
        RecipeImporterService.isSocialPlaceholderText('Enjoy the videos and music you love'),
        isTrue,
      );
      expect(
        RecipeImporterService.isSocialPlaceholderText('Login • Instagram'),
        isTrue,
      );
      expect(
        RecipeImporterService.isSocialPlaceholderText('TikTok - Make Your Day'),
        isTrue,
      );
      expect(
        RecipeImporterService.isSocialPlaceholderText('Ингредиенты: 200 г муки'),
        isFalse,
      );
    });
  });

  group('v2.0.1 Built-in AI proxy & trial credits', () {
    test('routes Gemini requests via Worker /ai/gemini with X-ChefBook-Client when no personal key is set', () async {
      http.Request? captured;
      final client = MockClient((req) async {
        captured = req;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"status": "ok"}'},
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
      final msg = await ai.testConnection(
        const AppSettings(
          localeCode: 'ru',
          aiApiKey: '',
          freeAiCreditsRemaining: 5,
          searchProxyUrl: 'https://proxy.example.com/',
        ),
      );

      expect(msg, contains('ChefBook AI'));
      expect(captured, isNotNull);
      expect(captured!.url.toString(), 'https://proxy.example.com/ai/gemini');
      expect(captured!.headers['X-ChefBook-Client'], AppSettings.builtInAiClientTag);
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['model'], AiProvider.gemini.defaultModel);
      expect(body['payload']['contents'], isA<List>());
    });

    test('refuses AI call with 0-credits message when no key and credits == 0', () async {
      var called = false;
      final client = MockClient((req) async {
        called = true;
        return http.Response('{}', 200);
      });

      final ai = AiService(client: client);
      final msg = await ai.testConnection(
        const AppSettings(
          localeCode: 'ru',
          aiApiKey: '',
          freeAiCreditsRemaining: 0,
        ),
      );

      expect(called, isFalse);
      expect(msg, contains('0/5'));
    });

    test('AppProvider.resetFreeAiCredits restores counter back to 5', () async {
      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      addTearDown(app.dispose);

      await app.updateSettings(app.settings.copyWith(freeAiCreditsRemaining: 0));
      expect(app.settings.freeAiCreditsRemaining, 0);

      await app.resetFreeAiCredits();
      expect(app.settings.freeAiCreditsRemaining, AppSettings.defaultFreeAiCredits);
    });
  });

  group('v2.0.1 Hands-Free voice loop & wake word fixes', () {
    test('HandsFreeCommandParser handles bare wake word and wake-prefixed local commands', () {
      expect(HandsFreeCommandParser.parse('Шеф').type, HandsFreeCommandType.wakeAck);
      expect(HandsFreeCommandParser.parse('Эй, шеф!').type, HandsFreeCommandType.wakeAck);
      expect(HandsFreeCommandParser.parse('Chef').type, HandsFreeCommandType.wakeAck);

      expect(HandsFreeCommandParser.parse('Шеф, дальше').type, HandsFreeCommandType.nextStep);
      final timer = HandsFreeCommandParser.parse('Шеф, таймер 5 минут');
      expect(timer.type, HandsFreeCommandType.startTimer);
      expect(timer.durationSeconds, 300);

      final ask = HandsFreeCommandParser.parse('Шеф, чем заменить сливки?');
      expect(ask.type, HandsFreeCommandType.askChef);
    });

    testWidgets('HandsFreeCookScreen cancels restart timer when listening becomes true', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      final timers = TimerProvider(
        timerService: app.timerService,
        storage: app.storage,
      );
      await app.initialize(systemLanguageCode: 'ru');
      await timers.initialize();
      addTearDown(() {
        timers.dispose();
        app.dispose();
      });

      final fakeAdapter = FakeVoicePlatformAdapter();
      final now = DateTime.utc(2026, 1, 1);
      final recipe = Recipe(
        id: 'hf_loop_test',
        title: 'Омлет',
        ingredients: const [
          Ingredient(id: 'i1', name: 'Яйца', amount: 3, unit: 'шт'),
        ],
        steps: const [
          RecipeStep(id: 's1', order: 1, instruction: 'Взбить яйца.'),
        ],
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppProvider>.value(value: app),
            ChangeNotifierProvider<TimerProvider>.value(value: timers),
          ],
          child: MaterialApp(
            home: HandsFreeCookScreen(
              recipe: recipe,
              voiceAdapter: fakeAdapter,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('hands_free_mic_toggle')));
      await tester.pump();
      expect(fakeAdapter.startSpeechCount, 1);

      // Simulate spurious false -> true right after start
      fakeAdapter.emitListening(false);
      await tester.pump();
      fakeAdapter.emitListening(true);
      await tester.pump();

      // Advance well past 600ms restart timer; must NOT restart speech recognizer
      await tester.pump(const Duration(milliseconds: 1200));
      expect(fakeAdapter.startSpeechCount, 1);

      // Verify bare "Шеф" triggers wakeAck feedback
      fakeAdapter.emitTranscript('Шеф');
      await tester.pump();
      expect(fakeAdapter.spokenTexts, contains('Слушаю'));
    });

    testWidgets('SettingsScreen reset_ai_credits_btn resets counter from 0 to 5', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      final timers = TimerProvider(
        timerService: app.timerService,
        storage: app.storage,
      );
      await app.initialize(systemLanguageCode: 'ru');
      await timers.initialize();
      await app.updateSettings(app.settings.copyWith(freeAiCreditsRemaining: 0));
      addTearDown(() {
        timers.dispose();
        app.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppProvider>.value(value: app),
            ChangeNotifierProvider<TimerProvider>.value(value: timers),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final btn = find.byKey(const Key('reset_ai_credits_btn'));
      await tester.scrollUntilVisible(
        btn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(app.settings.freeAiCreditsRemaining, AppSettings.defaultFreeAiCredits);
    });
  });
}
