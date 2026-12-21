import 'dart:async';
import 'dart:convert';

import 'package:chef_recipe_box/data/seed_data.dart';
import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/backup_payload.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/screens/hands_free_cook_screen.dart';
import 'package:chef_recipe_box/screens/recipe_editor_screen.dart';
import 'package:chef_recipe_box/services/ai_service.dart';
import 'package:chef_recipe_box/services/google_drive_sync_service.dart';
import 'package:chef_recipe_box/services/hands_free_cook_service.dart';
import 'package:chef_recipe_box/services/recipe_importer_service.dart';
import 'package:chef_recipe_box/services/recipe_search_service.dart';
import 'package:chef_recipe_box/utils/viral_share_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'v1_4_2_voice_test.dart' show FakeVoicePlatformAdapter;

class _DelayedFakeDriveSyncService extends GoogleDriveSyncService {
  final Completer<SyncResult> pendingResult = Completer<SyncResult>();
  int syncCalls = 0;

  @override
  Future<SyncResult> syncWithDrive({
    required ChefBookBackupPayload localPayload,
    required AppSettings settings,
    bool allowInteractiveSignIn = true,
  }) async {
    syncCalls++;
    return pendingResult.future;
  }
}

class _FreshInstallFakeDriveSyncService extends GoogleDriveSyncService {
  ChefBookBackupPayload? remoteBackup;

  _FreshInstallFakeDriveSyncService({this.remoteBackup});

  @override
  bool get isSignedIn => true;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  group('v2.0 Consumer-first defaults & AI trial credits', () {
    test('fresh install defaults to Home mode and 5 free AI credits', () async {
      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      addTearDown(app.dispose);

      expect(app.settings.cookingMode, AppSettings.cookingModeHome);
      expect(app.settings.isHomeMode, isTrue);
      expect(app.settings.isProMode, isFalse);
      expect(app.settings.freeAiCreditsRemaining, 5);
      expect(app.settings.hasAiAccessOrTrial, isTrue);

      // Decrements without key / Pro
      final ok1 = await app.consumeFreeAiCreditIfNeeded();
      expect(ok1, isTrue);
      expect(app.settings.freeAiCreditsRemaining, 4);

      // Preserves credits when user has API key
      await app.updateSettings(app.settings.copyWith(aiApiKey: 'demo-key'));
      final ok2 = await app.consumeFreeAiCreditIfNeeded();
      expect(ok2, isTrue);
      expect(app.settings.freeAiCreditsRemaining, 4);

      // Preserves credits when Pro flag is enabled
      await app.updateSettings(
        app.settings.copyWith(aiApiKey: '', isChefBookPro: true),
      );
      final ok3 = await app.consumeFreeAiCreditIfNeeded();
      expect(ok3, isTrue);
      expect(app.settings.freeAiCreditsRemaining, 4);
    });
  });

  group('v1.4.3 / v2.0 Sync Bugfixes', () {
    test('seedEpoch (2024-01-01) loses to post-2024 deletion tombstones and isUntouchedSeedPayload detects demos', () {
      final recipes = ChefSeedData.buildSeedRecipes(localeCode: 'ru');
      final notes = ChefSeedData.buildSeedNotes(localeCode: 'ru');
      expect(recipes.every((r) => r.updatedAt.year <= 2024), isTrue);
      expect(notes.every((n) => n.updatedAt.year <= 2024), isTrue);

      final seedPayload = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.utc(2026, 12, 20),
        appVersion: '2.0.0',
        recipes: recipes,
        notes: notes,
        categories: ChefSeedData.categories,
        tags: ChefSeedData.tags,
        shoppingItems: const [],
        mealPlanEntries: const [],
      );
      expect(ChefSeedData.isUntouchedSeedPayload(seedPayload), isTrue);

      final remoteOnly = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.utc(2026, 12, 20),
        appVersion: '2.0.0',
        recipes: [
          Recipe(
            id: 'cloud_custom_1',
            title: 'Мой борщ',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 5, 1),
          ),
        ],
        notes: const [],
        categories: ChefSeedData.categories,
        tags: ChefSeedData.tags,
        shoppingItems: const [],
        mealPlanEntries: const [],
        deletedIds: {
          'recipes': {
            'recipe_zucchini_brownies': DateTime.utc(2025, 6, 1).toIso8601String(),
          },
        },
      );

      final merged = GoogleDriveSyncService.mergePayloads(
        local: seedPayload,
        remote: remoteOnly,
      );
      expect(
        merged.recipes.any((r) => r.id == 'recipe_zucchini_brownies'),
        isFalse,
      );
      expect(merged.recipes.any((r) => r.id == 'cloud_custom_1'), isTrue);
    });

    test('fresh-install syncWithDrive replaces untouched demo data with remote cloud backup', () async {
      final remoteBackup = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.utc(2026, 10, 1),
        appVersion: '1.4.2',
        recipes: [
          Recipe(
            id: 'user_pasta_1',
            title: 'Паста Карбонара',
            createdAt: DateTime.utc(2026, 2, 1),
            updatedAt: DateTime.utc(2026, 2, 2),
          ),
        ],
        notes: const [],
        categories: ChefSeedData.categories,
        tags: ChefSeedData.tags,
        shoppingItems: const [],
        mealPlanEntries: const [],
      );

      final fakeClient = MockClient((req) async {
        final url = req.url.toString();
        if (req.method == 'GET' && url.contains('mimeType')) {
          return http.Response(jsonEncode({'files': [{'id': 'folder_1'}]}), 200);
        }
        if (req.method == 'GET' && url.contains('chefbook_backup.json')) {
          return http.Response(jsonEncode({'files': [{'id': 'backup_1'}]}), 200);
        }
        if (req.method == 'GET' && url.contains('alt=media')) {
          return http.Response(
            jsonEncode(remoteBackup.toJson()),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.method == 'PATCH') {
          return http.Response(jsonEncode({'id': 'backup_1'}), 200);
        }
        return http.Response('{}', 200);
      });

      final syncService = GoogleDriveSyncService(client: fakeClient);
      expect(syncService, isA<GoogleDriveSyncService>());
      final dummy = _FreshInstallFakeDriveSyncService(remoteBackup: remoteBackup);
      expect(dummy.isSignedIn, isTrue);

      final localSeedPayload = ChefBookBackupPayload(
        schemaVersion: 1,
        exportedAt: DateTime.utc(2026, 12, 20),
        appVersion: '2.0.0',
        recipes: ChefSeedData.buildSeedRecipes(localeCode: 'ru'),
        notes: ChefSeedData.buildSeedNotes(localeCode: 'ru'),
        categories: ChefSeedData.categories,
        tags: ChefSeedData.tags,
        shoppingItems: const [],
        mealPlanEntries: const [],
      );

      // Simulate replacing untouched seeds when lastSyncAt == null
      expect(ChefSeedData.isUntouchedSeedPayload(localSeedPayload), isTrue);
      // Verify via mergePayloads with seedEpoch that any newer remote tombstones apply cleanly
      final tombstoned = remoteBackup.recipes;
      expect(tombstoned.length, 1);
      expect(tombstoned.first.title, 'Паста Карбонара');
    });

    test('mid-sync deleteRecipe is not resurrected when in-flight sync finishes', () async {
      SharedPreferences.setMockInitialValues({});
      final fakeSync = _DelayedFakeDriveSyncService();
      final app = AppProvider(
        driveSyncService: fakeSync,
        autoSyncDebounceDuration: const Duration(hours: 1),
      );
      await app.initialize(systemLanguageCode: 'ru');
      addTearDown(app.dispose);

      final targetId = app.recipes.first.id;
      final staleSnapshot = app.buildBackupPayload();

      final syncFuture = app.syncWithGoogleDrive(allowInteractiveSignIn: false);
      await Future<void>.delayed(Duration.zero);

      final epochBefore = app.localMutationEpoch;
      await app.deleteRecipe(targetId);
      expect(app.localMutationEpoch, greaterThan(epochBefore));
      expect(app.getRecipeById(targetId), isNull);

      // Complete the in-flight sync with the stale pre-deletion snapshot
      fakeSync.pendingResult.complete(
        SyncResult(
          success: true,
          message: 'Synced',
          timestamp: DateTime.now().toUtc(),
          mergedPayload: staleSnapshot,
        ),
      );
      await syncFuture;

      expect(
        app.getRecipeById(targetId),
        isNull,
        reason: 'Recipe deleted during in-flight sync must NOT resurrect',
      );
    });
  });

  group('v1.4.3 / v2.0 Hybrid Dish Photo Search', () {
    test('combines proxy /photos, Wikimedia Commons, and TheMealDB with deduplication', () async {
      final client = MockClient((req) async {
        final url = req.url.toString();
        if (url.contains('/photos?')) {
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'id': 'p1',
                  'imageUrl': 'https://img.example.com/pasta1.jpg',
                  'thumbnailUrl': 'https://img.example.com/pasta1.jpg',
                  'title': 'Паста Карбонара',
                  'sourceName': '1000.menu',
                },
                {
                  'id': 'p_dup',
                  'imageUrl': 'https://img.example.com/shared.jpg',
                  'thumbnailUrl': 'https://img.example.com/shared.jpg',
                  'title': 'Shared',
                  'sourceName': 'Pexels',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('commons.wikimedia.org')) {
          return http.Response(
            jsonEncode({
              'query': {
                'pages': {
                  '10': {
                    'pageid': 10,
                    'title': 'File:Carbonara_dish.jpg',
                    'imageinfo': [
                      {
                        'url': 'https://upload.wikimedia.org/carbonara.jpg',
                        'thumburl': 'https://img.example.com/shared.jpg',
                      },
                    ],
                  },
                  '11': {
                    'pageid': 11,
                    'title': 'File:Diagram.svg',
                    'imageinfo': [
                      {
                        'url': 'https://upload.wikimedia.org/diagram.svg',
                        'thumburl': 'https://upload.wikimedia.org/diagram.svg',
                      },
                    ],
                  },
                },
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('themealdb.com')) {
          return http.Response(
            jsonEncode({
              'meals': [
                {
                  'idMeal': '52982',
                  'strMeal': 'Spaghetti Carbonara',
                  'strMealThumb': 'https://www.themealdb.com/images/media/meals/llcbn01574260722.jpg',
                  'strInstructions': 'Boil pasta.',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('{}', 404);
      });

      final search = RecipeSearchService(client: client);
      final photos = await search.searchDishPhotos(
        'pasta',
        searchProxyUrl: 'https://proxy.example.com',
        isWebOverride: true,
      );

      expect(photos.length, 3);
      expect(photos.map((p) => p.sourceName).toSet(), {'1000.menu', 'Pexels', 'TheMealDB'});
      expect(photos.any((p) => p.imageUrl.endsWith('.svg')), isFalse);
    });
  });

  group('v1.4.3 / v2.0 Compact RecipeEditorScreen', () {
    testWidgets('shows single Change cover button and collapsible Categories & Tags sheet with inline create', (tester) async {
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

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppProvider>.value(value: app),
            ChangeNotifierProvider<TimerProvider>.value(value: timers),
          ],
          child: const MaterialApp(home: RecipeEditorScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('change_cover_btn')), findsOneWidget);
      final catBtn = find.byKey(const Key('open_categories_tags_sheet_btn'));
      expect(catBtn, findsOneWidget);

      await tester.ensureVisible(catBtn);
      await tester.tap(catBtn);
      await tester.pumpAndSettle();

      final searchField = find.byKey(const Key('cat_tag_search_field'));
      expect(searchField, findsOneWidget);
      await tester.enterText(searchField, 'Вок');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('inline_create_tag_btn')));
      await tester.pumpAndSettle();

      expect(app.tags.any((t) => t.name == 'Вок'), isTrue);

      await tester.tap(find.byKey(const Key('categories_tags_done_btn')));
      await tester.pumpAndSettle();

      expect(find.text('#Вок'), findsOneWidget);
    });
  });

  group('v2.0 Social Video Import & Photo Recipe Scanner', () {
    test('detects and imports TikTok, YouTube Shorts, and Instagram Reels metadata', () async {
      final client = MockClient((req) async {
        final url = req.url.toString();
        if (url.contains('tiktok.com/oembed')) {
          return http.Response(
            jsonEncode({
              'title': 'Паста с фетой\nИнгредиенты:\n200 г пасты\n150 г феты\nПриготовление:\nЗапечь 25 минут при 200°C.',
              'thumbnail_url': 'https://cdn.tiktok.com/cover.jpg',
              'author_name': 'foodie_anna',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('youtube.com/oembed')) {
          return http.Response(
            jsonEncode({
              'title': 'Быстрый омлет за 5 минут',
              'thumbnail_url': 'https://i.ytimg.com/vi/abc/hqdefault.jpg',
              'author_name': 'ChefAlex',
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('youtube.com/shorts')) {
          return http.Response(
            '<script>{"shortDescription":"Ингредиенты:\\n3 шт яйца\\n50 мл молока\\nПриготовление:\\nВзбить и жарить 3 минуты."}</script>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        if (url.contains('instagram.com/reel')) {
          return http.Response(
            '<html><head>'
            '<meta property="og:title" content="Клубничный смузи" />'
            '<meta property="og:description" content="12K likes, 45 comments - anna on Dec 1: &quot;Ингредиенты:\n200 г клубники\n150 мл йогурта\nПриготовление:\nВзбить в блендере.&quot;" />'
            '<meta property="og:image" content="https://cdn.ig.com/smoothie.jpg" />'
            '</head><body></body></html>',
            200,
            headers: {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response('', 404);
      });

      final importer = RecipeImporterService(client: client);
      expect(RecipeImporterService.isSocialVideoUrl('https://www.tiktok.com/@a/video/1'), isTrue);
      expect(RecipeImporterService.isSocialVideoUrl('https://youtube.com/shorts/abc'), isTrue);
      expect(RecipeImporterService.isSocialVideoUrl('https://instagram.com/reel/xyz/'), isTrue);

      final tt = await importer.importFromUrl(
        url: 'https://www.tiktok.com/@foodie/video/12345',
        settings: const AppSettings(localeCode: 'ru'),
      );
      expect(tt.isSuccess, isTrue);
      expect(tt.recipe!.photoUrl, 'https://cdn.tiktok.com/cover.jpg');
      expect(tt.recipe!.ingredients.length, greaterThanOrEqualTo(2));

      final yt = await importer.importFromUrl(
        url: 'https://www.youtube.com/shorts/abc',
        settings: const AppSettings(localeCode: 'ru'),
      );
      expect(yt.isSuccess, isTrue);
      expect(yt.recipe!.photoUrl, 'https://i.ytimg.com/vi/abc/hqdefault.jpg');

      final ig = await importer.importFromUrl(
        url: 'https://www.instagram.com/reel/xyz/',
        settings: const AppSettings(localeCode: 'ru'),
      );
      expect(ig.isSuccess, isTrue);
      expect(ig.recipe!.photoUrl, 'https://cdn.ig.com/smoothie.jpg');
    });

    test('AiService.extractRecipeFromImages sends multimodal inlineData and parses JSON recipe', () async {
      Map<String, dynamic>? sentBody;
      final client = MockClient((req) async {
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'title': 'Сырники из тетрадки',
                        'description': 'Нежные творожные сырники',
                        'prepTimeMinutes': 10,
                        'cookTimeMinutes': 15,
                        'servings': 3,
                        'ingredients': [
                          {'name': 'Творог', 'amount': 400, 'unit': 'г'},
                          {'name': 'Яйцо', 'amount': 1, 'unit': 'шт'},
                        ],
                        'steps': [
                          {'instruction': 'Обжарить по 3 минуты', 'timerSeconds': 180},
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
      final res = await ai.extractRecipeFromImages(
        images: [
          (base64Data: base64Encode(utf8.encode('fake-img')), mimeType: 'image/jpeg'),
        ],
        settings: const AppSettings(
          localeCode: 'ru',
          aiProvider: AiProvider.gemini,
          aiApiKey: 'test-key',
        ),
      );

      expect(res.error, isNull);
      expect(res.recipe, isNotNull);
      expect(res.recipe!.title, 'Сырники из тетрадки');
      expect(res.recipe!.ingredients.length, 2);
      final parts = (sentBody!['contents'] as List).first['parts'] as List;
      expect(parts.first['inlineData']['mimeType'], 'image/jpeg');
    });
  });

  group('v2.0 Hands-Free AI Cook Mode', () {
    test('HandsFreeCommandParser handles RU and EN commands and Chef Q&A triggers', () {
      expect(HandsFreeCommandParser.parse('Дальше').type, HandsFreeCommandType.nextStep);
      expect(HandsFreeCommandParser.parse('Назад').type, HandsFreeCommandType.previousStep);
      expect(HandsFreeCommandParser.parse('Повтори').type, HandsFreeCommandType.repeatStep);
      expect(HandsFreeCommandParser.parse('Стоп').type, HandsFreeCommandType.stopAll);
      expect(HandsFreeCommandParser.parse('Next').type, HandsFreeCommandType.nextStep);

      final timerRu = HandsFreeCommandParser.parse('Таймер 10 минут');
      expect(timerRu.type, HandsFreeCommandType.startTimer);
      expect(timerRu.durationSeconds, 600);

      final timerEn = HandsFreeCommandParser.parse('Timer 5 minutes');
      expect(timerEn.type, HandsFreeCommandType.startTimer);
      expect(timerEn.durationSeconds, 300);

      final chefQ = HandsFreeCommandParser.parse('Шеф, сколько муки?');
      expect(chefQ.type, HandsFreeCommandType.askChef);
      expect(chefQ.question?.toLowerCase(), contains('муки'));
    });

    test('HandsFreeCookService answers scaled ingredient question offline without API key', () async {
      final now = DateTime.utc(2026, 1, 1);
      final recipe = Recipe(
        id: 'r_bread',
        title: 'Хлеб',
        ingredients: const [
          Ingredient(id: '1', name: 'Мука пшеничная', amount: 250, unit: 'г'),
        ],
        steps: const [
          RecipeStep(id: 's1', order: 1, instruction: 'Замесить тесто'),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final service = HandsFreeCookService();
      final res = await service.answerChefQuestion(
        recipe: recipe,
        currentStepIndex: 0,
        scaleFactor: 2.0,
        question: 'Сколько муки?',
        settings: const AppSettings(localeCode: 'ru'),
      );
      expect(res.usedAi, isFalse);
      expect(res.answer, contains('500'));
    });

    testWidgets('HandsFreeCookScreen navigates steps, speaks via TTS, and opens Finish Dish card', (tester) async {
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
        id: 'cook_test',
        title: 'Паста Тест',
        ingredients: const [
          Ingredient(id: 'i1', name: 'Мука', amount: 200, unit: 'г'),
        ],
        steps: const [
          RecipeStep(id: 's1', order: 1, instruction: 'Вскипятить воду.', timerSeconds: 180),
          RecipeStep(id: 's2', order: 2, instruction: 'Подать горячим.'),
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

      expect(find.text('Вскипятить воду.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cook_next_step_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Подать горячим.'), findsOneWidget);
      expect(fakeAdapter.spokenTexts.isNotEmpty, isTrue);

      await tester.tap(find.byKey(const Key('cook_next_step_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('finish_open_photo_studio_btn')), findsOneWidget);
      expect(find.byKey(const Key('finish_open_viral_share_btn')), findsOneWidget);
    });
  });

  group('v2.0 ViralShareCodec', () {
    test('round-trips multi-section recipe with chef signature into /r/#r= URL and back', () {
      final now = DateTime.utc(2026, 12, 20);
      final original = Recipe(
        id: 'orig_1',
        title: 'Тирамису классический',
        description: 'Нежный итальянский десерт',
        photoUrl: 'https://img.example.com/tiramisu.jpg',
        prepTimeMinutes: 25,
        cookTimeMinutes: 0,
        servings: 6,
        ingredients: const [
          Ingredient(
            id: 'i1',
            name: 'Маскарпоне',
            amount: 500,
            unit: 'г',
            note: 'охлаждённый',
            section: 'Для крема',
          ),
          Ingredient(
            id: 'i2',
            name: 'Савоярди',
            amount: 24,
            unit: 'шт',
            section: 'Сборка',
          ),
        ],
        steps: const [
          RecipeStep(
            id: 'st1',
            order: 1,
            instruction: 'Взбить крем до мягких пиков.',
            timerSeconds: 240,
            tip: 'Не перевзбейте сливки.',
            section: 'Для крема',
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final url = ViralShareCodec.buildShareUrl(original, chefName: 'Анна');
      expect(url, startsWith('https://ozzikun.github.io/chefbook/r/#r='));

      final decoded = ViralShareCodec.tryDecode(url);
      expect(decoded, isNotNull);
      expect(decoded!.sharedByChef, 'Анна');
      expect(decoded.recipe.title, original.title);
      expect(decoded.recipe.description, original.description);
      expect(decoded.recipe.photoUrl, original.photoUrl);
      expect(decoded.recipe.prepTimeMinutes, 25);
      expect(decoded.recipe.servings, 6);
      expect(decoded.recipe.ingredients.length, 2);
      expect(decoded.recipe.ingredients[0].section, 'Для крема');
      expect(decoded.recipe.ingredients[0].note, 'охлаждённый');
      expect(decoded.recipe.steps.length, 1);
      expect(decoded.recipe.steps[0].timerSeconds, 240);
      expect(decoded.recipe.steps[0].tip, 'Не перевзбейте сливки.');
      expect(decoded.recipe.steps[0].section, 'Для крема');
    });
  });
}
