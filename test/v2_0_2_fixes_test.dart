import 'dart:convert';
import 'dart:typed_data';

import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/screens/hands_free_cook_screen.dart';
import 'package:chef_recipe_box/services/ai_service.dart';
import 'package:chef_recipe_box/services/hands_free_cook_service.dart';
import 'package:chef_recipe_box/utils/studio_food_filter_engine.dart';
import 'package:chef_recipe_box/widgets/food_photo_studio_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'v1_4_2_voice_test.dart' show FakeVoicePlatformAdapter;

// Minimal valid 1x1 transparent PNG
final Uint8List _samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class _TrackingVoiceAdapter extends FakeVoicePlatformAdapter {
  int cancelSpeechCount = 0;
  int stopSpeechCount = 0;
  int stopSpeakingCount = 0;

  @override
  Future<void> cancelSpeech() async {
    cancelSpeechCount++;
    await super.cancelSpeech();
  }

  @override
  Future<void> stopSpeech() async {
    stopSpeechCount++;
    await super.stopSpeech();
  }

  @override
  Future<void> stopSpeaking() async {
    stopSpeakingCount++;
    await super.stopSpeaking();
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  group('v2.0.2 AI Photo Studio (FLUX.2 Klein 4B proxy & UI)', () {
    test('enhanceDishPhotoStudio posts style & aspectRatio to /ai/photo-studio with client headers', () async {
      http.Request? captured;
      final outB64 = base64Encode(_samplePng);
      final mockClient = MockClient((req) async {
        captured = req;
        return http.Response(
          jsonEncode({
            'imageBase64': outB64,
            'mimeType': 'image/jpeg',
            'model': 'flux-2-klein-4b',
            'style': 'white_ttk',
            'aspectRatio': '1:1',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = AiService(client: mockClient);
      const settings = AppSettings(
        localeCode: 'ru',
        searchProxyUrl: 'https://chefbook-search-proxy.ozzi181.workers.dev',
      );

      final res = await service.enhanceDishPhotoStudio(
        base64Image: base64Encode(_samplePng),
        mimeType: 'image/png',
        settings: settings,
        style: StudioPhotoStyle.whiteTtk,
        aspectRatio: StudioAspectRatio.square1x1,
      );

      expect(captured, isNotNull);
      expect(captured!.method, 'POST');
      expect(
        captured!.url.toString(),
        'https://chefbook-search-proxy.ozzi181.workers.dev/ai/photo-studio',
      );
      expect(captured!.headers['X-ChefBook-Client'], AppSettings.builtInAiClientTag);
      expect(captured!.headers['X-ChefBook-App-Version'], '2.0.2');

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['style'], 'white_ttk');
      expect(body['aspectRatio'], '1:1');
      expect(body['imageBase64'], isNotEmpty);

      expect(res.generatedImageBytes, isNotNull);
      expect(res.suggestedGrade, isNull);
      expect(res.error, isNull);
      expect(res.studioNote, contains('flux-2-klein-4b'));
    });

    test('enhanceDishPhotoStudio returns honest error (no fake grade) on 503 PHOTO_STUDIO_UNCONFIGURED', () async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'error': 'Add Workers AI binding',
            'code': 'PHOTO_STUDIO_UNCONFIGURED',
          }),
          503,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = AiService(client: mockClient);
      const settings = AppSettings(
        localeCode: 'ru',
        searchProxyUrl: 'https://chefbook-search-proxy.ozzi181.workers.dev',
      );

      final res = await service.enhanceDishPhotoStudio(
        base64Image: base64Encode(_samplePng),
        mimeType: 'image/png',
        settings: settings,
      );

      expect(res.generatedImageBytes, isNull);
      expect(res.suggestedGrade, isNull);
      expect(res.error, contains('Workers AI'));
    });

    testWidgets('FoodPhotoStudioSheet has zero overflow on 360x800, auto-picks 1:1 for TTK, and sends selected style/ratio', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Map<String, dynamic>? sentBody;
      final mockClient = MockClient((req) async {
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'imageBase64': base64Encode(_samplePng),
            'mimeType': 'image/jpeg',
            'model': 'flux-2-klein-4b',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider(aiService: AiService(client: mockClient));
      await app.initialize(systemLanguageCode: 'ru');
      addTearDown(app.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: MaterialApp(
            home: Scaffold(
              body: FoodPhotoStudioSheet(
                initialBytes: _samplePng,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // All 3 style chips and 4 ratio chips exist
      expect(find.byKey(const Key('studio_style_restaurant')), findsOneWidget);
      expect(find.byKey(const Key('studio_style_white_ttk')), findsOneWidget);
      expect(find.byKey(const Key('studio_style_dark_instagram')), findsOneWidget);
      expect(find.byKey(const Key('studio_ratio_1x1')), findsOneWidget);
      expect(find.byKey(const Key('studio_ratio_4x5')), findsOneWidget);
      expect(find.byKey(const Key('studio_ratio_9x16')), findsOneWidget);
      expect(find.byKey(const Key('studio_ratio_16x9')), findsOneWidget);

      // Selecting white TTK auto-switches ratio to 1:1
      await tester.ensureVisible(find.byKey(const Key('studio_style_white_ttk')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('studio_style_white_ttk')));
      await tester.pumpAndSettle();
      final ratio1x1Chip = tester.widget<ChoiceChip>(
        find.byKey(const Key('studio_ratio_1x1')),
      );
      expect(ratio1x1Chip.selected, isTrue);

      // User overrides format to 9:16
      await tester.ensureVisible(find.byKey(const Key('studio_ratio_9x16')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('studio_ratio_9x16')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(find.byKey(const Key('studio_ratio_9x16'))).selected,
        isTrue,
      );

      // Trigger studio generation (uses ui.instantiateImageCodec inside resizeForReferenceImage)
      await tester.ensureVisible(find.byKey(const Key('ai_enhance_photo_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ai_enhance_photo_btn')));
      await tester.pump();
      await tester.runAsync(() async {
        for (var i = 0; i < 30 && sentBody == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pump(const Duration(milliseconds: 100));

      expect(sentBody, isNotNull);
      expect(sentBody!['style'], 'white_ttk');
      expect(sentBody!['aspectRatio'], '9:16');
      expect(tester.takeException(), isNull);
    });
  });

  group('v2.0.2 Hands-Free echo guard, barge-in & AI error visibility', () {
    testWidgets('HandsFreeCookScreen calls cancelSpeech, drops echo transcripts while speaking, and interrupts on tap', (tester) async {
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

      final adapter = _TrackingVoiceAdapter();
      final now = DateTime.utc(2026, 1, 1);
      final recipe = Recipe(
        id: 'hf_echo_test',
        title: 'Суп',
        ingredients: const [
          Ingredient(id: 'i1', name: 'Вода', amount: 1, unit: 'л'),
        ],
        steps: const [
          RecipeStep(id: 's1', order: 1, instruction: 'Довести воду до кипения.'),
          RecipeStep(id: 's2', order: 2, instruction: 'Добавить овощи.'),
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
              voiceAdapter: adapter,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Turn mic ON
      await tester.tap(find.byKey(const Key('hands_free_mic_toggle')));
      await tester.pump();
      expect(adapter.startSpeechCount, 1);

      // Read step -> must use cancelSpeech() (not stopSpeech()) and enter speaking pause
      await tester.tap(find.byKey(const Key('cook_repeat_step_btn')));
      await tester.pump();
      expect(adapter.cancelSpeechCount, greaterThanOrEqualTo(1));
      expect(adapter.stopSpeechCount, 0);
      expect(find.byKey(const Key('hands_free_interrupt_btn')), findsOneWidget);

      // Speaker echo saying "Дальше" while TTS is speaking MUST be ignored
      adapter.emitTranscript('Дальше');
      await tester.pump();
      expect(find.text('ШАГ 1 ИЗ 2'), findsOneWidget);

      // Tap barge-in button -> must stop speaking and immediately restart listening
      final beforeStartCount = adapter.startSpeechCount;
      await tester.tap(find.byKey(const Key('hands_free_interrupt_btn')));
      await tester.pump();
      expect(adapter.stopSpeakingCount, greaterThanOrEqualTo(1));
      expect(adapter.startSpeechCount, beforeStartCount + 1);
      expect(find.byKey(const Key('hands_free_interrupt_btn')), findsNothing);
    });

    test('HandsFreeCookService surfaces concise AI error detail on failure', () async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': {'message': 'Upstream overloaded'}}),
          503,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = HandsFreeCookService(
        aiService: AiService(client: mockClient),
      );
      final now = DateTime.utc(2026, 1, 1);
      final recipe = Recipe(
        id: 'r_err',
        title: 'Борщ',
        ingredients: const [],
        steps: const [
          RecipeStep(id: 's1', order: 1, instruction: 'Нарезать свеклу.'),
        ],
        createdAt: now,
        updatedAt: now,
      );
      const settings = AppSettings(
        localeCode: 'ru',
        searchProxyUrl: 'https://chefbook-search-proxy.ozzi181.workers.dev',
      );

      final res = await service.answerChefQuestion(
        recipe: recipe,
        currentStepIndex: 0,
        scaleFactor: 1.0,
        question: 'Чем заменить уксус?',
        settings: settings,
      );

      expect(res.usedAi, isFalse);
      expect(res.answer, contains('503'));
    });
  });
}
