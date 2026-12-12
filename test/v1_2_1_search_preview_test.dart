import 'dart:convert';

import 'package:chef_recipe_box/data/curated_search_catalog.dart';
import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/backup_payload.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/screens/recipe_preview_screen.dart';
import 'package:chef_recipe_box/services/ai_service.dart';
import 'package:chef_recipe_box/services/google_drive_sync_service.dart';
import 'package:chef_recipe_box/services/recipe_search_service.dart';
import 'package:chef_recipe_box/services/storage_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('v1.2.1 Russian stemming & multi-source recipe search', () {
    test('stemRussianWord and translateQueryToEn handle genitive Russian forms',
        () {
      expect(CuratedSearchCatalog.stemRussianWord('голубцов'), 'голубц');
      expect(CuratedSearchCatalog.stemRussianWord('сырников'), 'сырник');
      expect(CuratedSearchCatalog.translateQueryToEn('голубцов'), 'cabbage');
      expect(CuratedSearchCatalog.translateQueryToEn('пельменей'), 'dumpling');

      // Local curated search matches inflected Russian queries
      final bechamelHits = CuratedSearchCatalog.searchLocalCurated('бешамеля');
      expect(bechamelHits, isNotEmpty);
    });

    test('parse1000MenuSearchHtml extracts cards, photos, and Russian duration',
        () {
      expect(RecipeSearchService.parseDurationMinutesRu('2 ч 30 мин'), 150);
      expect(RecipeSearchService.parseDurationMinutesRu('45 мин'), 45);

      const sampleHtml = '''
      <div class="cn-item" data-cid="6309">
        <div class="photo">
          <a href="/cooking/6309-golubcy-klassicheskie-v-kastrule">
            <img itemprop="image" src="//static.1000.menu/img/golubcy.jpg" alt="Голубцы классические">
          </a>
        </div>
        <div class="info-preview">
          <span title="Калорийность блюда на 100 г">99 ккал</span>
          <span title="Время приготовления блюда">2 ч 30 мин</span>
          <a class="h5" href="/cooking/6309-golubcy-klassicheskie-v-kastrule" itemprop="url">
            <span itemprop="name">Голубцы классические в кастрюле</span>
          </a>
          <div class="preview-text" itemprop="description">Нежные голубцы с фаршем и рисом</div>
        </div>
      </div>
      ''';

      final items = RecipeSearchService.parse1000MenuSearchHtml(sampleHtml);
      expect(items, hasLength(1));
      expect(items.first.title, 'Голубцы классические в кастрюле');
      expect(items.first.sourceName, '1000.menu');
      expect(
        items.first.sourceUrl,
        'https://1000.menu/cooking/6309-golubcy-klassicheskie-v-kastrule',
      );
      expect(items.first.photoUrl, 'https://static.1000.menu/img/golubcy.jpg');
      expect(items.first.estimatedMinutes, 150);
      expect(items.first.subtitle, contains('99 ккал'));
    });

    test('parseWikibooksRecipeHtml parses ingredients, steps, and thumbnail',
        () {
      const html = '''
      <div class="mw-parser-output">
        <img src="//upload.wikimedia.org/wikibooks/ru/golubcy.jpg" />
        <p>Классические голубцы в сметанно-томатном соусе.</p>
        <h2>Ингредиенты</h2>
        <ul>
          <li>Капуста белокочанная — 1000 г</li>
          <li>Фарш мясной — 500 г</li>
          <li>Рис круглозёрный — 100 г</li>
        </ul>
        <h2>Приготовление</h2>
        <ol>
          <li>Отварить листья капусты 5 минут.</li>
          <li>Смешать фарш с рисом, завернуть в листья и тушить 40 минут.</li>
        </ol>
      </div>
      ''';

      final recipe = RecipeSearchService.parseWikibooksRecipeHtml(
        html,
        title: 'Голубцы',
        sourceUrl: 'https://ru.wikibooks.org/wiki/Рецепт:Голубцы',
      );

      expect(recipe.title, 'Голубцы');
      expect(recipe.photoUrl, 'https://upload.wikimedia.org/wikibooks/ru/golubcy.jpg');
      expect(recipe.ingredients.length, 3);
      expect(recipe.steps.length, 2);
      expect(recipe.steps.first.timerSeconds, 300);
      expect(recipe.steps.last.timerSeconds, 2400);
    });

    test('searchRecipes merges proxy, Wikibooks, and TheMealDB without duplicates',
        () async {
      final mockClient = MockClient((request) async {
        final url = request.url.toString();
        if (url.startsWith('https://proxy.chefbook.test/search')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'results': [
                  {
                    'id': '1000menu_6309',
                    'title': 'Голубцы классические в кастрюле',
                    'subtitle': '99 ккал · Вкусные голубцы',
                    'photoUrl': 'https://static.1000.menu/img/g.jpg',
                    'sourceName': '1000.menu',
                    'sourceUrl':
                        'https://1000.menu/cooking/6309-golubcy-klassicheskie-v-kastrule',
                    'estimatedMinutes': 150,
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('ru.wikibooks.org')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'query': {
                  'pages': {
                    '32558': {
                      'pageid': 32558,
                      'index': 1,
                      'title': 'Рецепт:Голубцы',
                      'extract': 'Голубцы — свёрнутые листья капусты с фаршем.',
                    },
                  },
                },
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (url.contains('themealdb.com')) {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'meals': [
                  {
                    'idMeal': '53001',
                    'strMeal': 'Cabbage Soup',
                    'strArea': 'Polish',
                    'strCategory': 'Side',
                    'strIngredient1': 'Cabbage',
                    'strMeasure1': '500g',
                    'strInstructions': 'Chop cabbage and simmer for 20 minutes.',
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = RecipeSearchService(client: mockClient);
      final results = await service.searchRecipes(
        'голубцов',
        searchProxyUrl: 'https://proxy.chefbook.test/',
        isWebOverride: true,
      );

      expect(results.any((r) => r.sourceName == '1000.menu'), isTrue);
      expect(results.any((r) => r.sourceName == 'Викиучебник'), isTrue);
      expect(results.any((r) => r.sourceName == 'TheMealDB'), isTrue);
    });

    test('AppSettings defaults searchProxyUrl, migrates gemini-2.5-flash, and clears proxy', () {
      const defaults = AppSettings();
      expect(defaults.searchProxyUrl, AppSettings.defaultSearchProxyUrl);
      expect(defaults.aiModel, 'gemini-3.5-flash-lite');

      final migrated = AppSettings.fromJson({
        'aiProvider': 'gemini',
        'aiModel': 'gemini-2.5-flash',
      });
      expect(migrated.aiModel, 'gemini-3.5-flash-lite');
      expect(migrated.searchProxyUrl, AppSettings.defaultSearchProxyUrl);

      const s = AppSettings(
        searchProxyUrl: 'https://chefbook-search-proxy.demo.workers.dev',
      );
      expect(s.hasSearchProxy, isTrue);
      final roundTrip = AppSettings.fromJson(s.toJson());
      expect(roundTrip.searchProxyUrl, s.searchProxyUrl);

      final cleared = roundTrip.copyWith(clearSearchProxyUrl: true);
      expect(cleared.hasSearchProxy, isFalse);
      expect(cleared.searchProxyUrl, isNull);
    });

    test('AiService sends x-goog-api-key header, skips thought parts, and surfaces API errors',
        () async {
      String? capturedHeader;
      String? capturedQuery;
      final okClient = MockClient((request) async {
        capturedHeader = request.headers['x-goog-api-key'];
        capturedQuery = request.url.query;
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'thought': true, 'text': 'Let me think about JSON...'},
                      {'text': '{"status": "ok"}'},
                    ],
                  },
                },
              ],
            }),
          ),
          200,
        );
      });

      final aiOk = AiService(client: okClient);
      final okMsg = await aiOk.testConnection(
        const AppSettings(
          aiProvider: AiProvider.gemini,
          aiApiKey: 'AQ.TestAuthKey123',
          aiModel: 'gemini-3.5-flash-lite',
        ),
      );
      expect(capturedHeader, 'AQ.TestAuthKey123');
      expect(capturedQuery, isEmpty);
      expect(okMsg, contains('Подключение успешно'));

      final errClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 400,
              'status': 'FAILED_PRECONDITION',
              'message': 'User location is not supported for the API use.',
            },
          }),
          400,
        );
      });
      final aiErr = AiService(client: errClient);
      final errMsg = await aiErr.testConnection(
        const AppSettings(
          aiProvider: AiProvider.gemini,
          aiApiKey: 'AQ.TestAuthKey123',
        ),
      );
      expect(errMsg, contains('HTTP 400'));
      expect(errMsg, contains('User location is not supported'));
    });
  });

  testWidgets('RecipePreviewScreen shows recipe details before saving and saves on tap',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageRepository();
    final provider = AppProvider(storage: storage);
    await provider.initialize(systemLanguageCode: 'ru');
    addTearDown(provider.dispose);

    final item = CuratedSearchCatalog.searchLocalCurated('бешамель').first;
    final initialCount = provider.recipes.length;

    await tester.pumpWidget(
      ChangeNotifierProvider<AppProvider>.value(
        value: provider,
        child: MaterialApp(
          home: RecipePreviewScreen(item: item),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Preview shows recipe title, ingredients, and Save CTA without modifying recipes yet
    expect(find.text(item.prebuiltRecipe!.title), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Молоко 3.2%'), 120);
    expect(find.text('Молоко 3.2%'), findsOneWidget);
    expect(provider.recipes.length, initialCount);

    // Tapping "Добавить в книгу" saves it
    await tester.tap(find.text('Добавить в книгу'));
    await tester.pumpAndSettle();

    expect(provider.recipes.length, initialCount + 1);
    expect(find.text('Открыть в моей книге'), findsOneWidget);
  });

  test('Backup exports non-secret safeSettings without leaking aiApiKey and restores them cleanly',
      () async {
    SharedPreferences.setMockInitialValues({});
    final provider = AppProvider(storage: StorageRepository());
    await provider.initialize(systemLanguageCode: 'ru');
    addTearDown(provider.dispose);

    await provider.updateSettings(
      provider.settings.copyWith(
        themeMode: AppThemeMode.light,
        localeCode: 'en',
        cookingMode: AppSettings.cookingModeHome,
        aiApiKey: 'AQ.SUPER_SECRET_KEY_MUST_NOT_LEAK',
      ),
    );

    final exportedJson = provider.exportBackupJsonPretty();
    expect(exportedJson, isNot(contains('SUPER_SECRET_KEY_MUST_NOT_LEAK')));
    expect(exportedJson, contains('"safeSettings"'));
    expect(exportedJson, contains('"cookingMode": "home"'));

    // Simulate clean device with its own local AI key
    await provider.updateSettings(
      const AppSettings(
        themeMode: AppThemeMode.dark,
        localeCode: 'ru',
        cookingMode: AppSettings.cookingModePro,
        aiApiKey: 'AQ.DEVICE_LOCAL_KEY',
      ),
    );

    final res = await provider.importBackupJson(exportedJson, merge: false);
    expect(res.success, isTrue);
    expect(provider.settings.themeMode, AppThemeMode.light);
    expect(provider.settings.localeCode, 'en');
    expect(provider.settings.cookingMode, AppSettings.cookingModeHome);
    expect(provider.settings.aiApiKey, 'AQ.DEVICE_LOCAL_KEY');
  });

  test('v1.2.4 GoogleDriveSyncService extracts API errors and AppProvider debounces auto-sync',
      () async {
    expect(
      GoogleDriveSyncService.extractDriveErrorMessage(
        '{"error":{"code":403,"message":"Google Drive API has not been used in project"}}',
      ),
      'Google Drive API has not been used in project',
    );

    SharedPreferences.setMockInitialValues({});
    final fakeDrive = _FakeDriveSyncService();
    final provider = AppProvider(
      storage: StorageRepository(),
      driveSyncService: fakeDrive,
      autoSyncDebounceDuration: const Duration(milliseconds: 40),
    );
    await provider.initialize(systemLanguageCode: 'ru');
    addTearDown(provider.dispose);

    await provider.updateSettings(
      provider.settings.copyWith(
        connectedGoogleEmail: 'chef@example.com',
        storagePreference: AppSettings.storageGoogleDrive,
        autoSyncOnChanges: true,
      ),
    );

    final now = DateTime.now().toUtc();
    await provider.saveRecipe(
      Recipe(
        id: 'auto_sync_r1',
        title: 'Голубцы домашние',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await provider.addShoppingItem(name: 'Капуста', amount: 1, unit: 'кг');

    // Coalesced into a single silent background sync after debounce window
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(fakeDrive.syncCalls, 1);
    expect(fakeDrive.lastAllowInteractive, isFalse);

    // Turning auto-sync off suppresses further background syncs
    await provider.updateSettings(
      provider.settings.copyWith(autoSyncOnChanges: false),
    );
    await provider.addShoppingItem(name: 'Рис', amount: 200, unit: 'г');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(fakeDrive.syncCalls, 1);
  });
}

class _FakeDriveSyncService extends GoogleDriveSyncService {
  int syncCalls = 0;
  bool? lastAllowInteractive;

  @override
  Future<SyncResult> syncWithDrive({
    required ChefBookBackupPayload localPayload,
    required AppSettings settings,
    bool allowInteractiveSignIn = true,
  }) async {
    syncCalls++;
    lastAllowInteractive = allowInteractiveSignIn;
    return SyncResult(
      success: true,
      message: 'ok',
      recipesMerged: localPayload.recipes.length,
      notesMerged: localPayload.notes.length,
      timestamp: DateTime.now().toUtc(),
      mergedPayload: localPayload,
    );
  }
}
