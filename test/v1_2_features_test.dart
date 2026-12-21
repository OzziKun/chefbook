import 'dart:typed_data';

import 'package:chef_recipe_box/data/curated_search_catalog.dart';
import 'package:chef_recipe_box/l10n/app_strings.dart';
import 'package:chef_recipe_box/main.dart';
import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/screens/discover_screen.dart';
import 'package:chef_recipe_box/screens/home_shell.dart';
import 'package:chef_recipe_box/screens/onboarding_screen.dart';
import 'package:chef_recipe_box/screens/recipe_detail_screen.dart';
import 'package:chef_recipe_box/screens/settings_screen.dart';
import 'package:chef_recipe_box/screens/shopping_list_screen.dart';
import 'package:chef_recipe_box/services/google_drive_sync_service.dart';
import 'package:chef_recipe_box/services/nutrition_service.dart';
import 'package:chef_recipe_box/services/recipe_importer_service.dart';
import 'package:chef_recipe_box/services/share_intent_service.dart';
import 'package:chef_recipe_box/services/update_service.dart';
import 'package:chef_recipe_box/utils/cp1251_decoder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  group('v1.2.0 Version, Settings & Locale Auto-Detection', () {
    test('version constants match 2.0.1 (build 13)', () {
      expect(UpdateService.currentVersion, '2.0.1');
      expect(UpdateService.currentBuildNumber, 13);
    });

    test('detectLocaleForLanguageCode maps RU/UK/BE/KK -> ru and others -> en', () {
      expect(AppSettings.detectLocaleForLanguageCode('ru'), 'ru');
      expect(AppSettings.detectLocaleForLanguageCode('uk'), 'ru');
      expect(AppSettings.detectLocaleForLanguageCode('be'), 'ru');
      expect(AppSettings.detectLocaleForLanguageCode('kk'), 'ru');
      expect(AppSettings.detectLocaleForLanguageCode(''), 'en');
      expect(AppSettings.detectLocaleForLanguageCode(null), 'en');
      expect(AppSettings.detectLocaleForLanguageCode('en'), 'en');
      expect(AppSettings.detectLocaleForLanguageCode('fr'), 'en');
      expect(AppSettings.detectLocaleForLanguageCode('de'), 'en');
    });

    test('fresh install auto-detects EN locale and requires onboarding, while v1.1.0 upgrade skips onboarding', () async {
      // Fresh install on EN device
      SharedPreferences.setMockInitialValues({});
      final freshApp = AppProvider();
      await freshApp.initialize(systemLanguageCode: 'en');
      expect(freshApp.settings.localeCode, 'en');
      expect(freshApp.settings.hasCompletedOnboarding, isFalse);
      freshApp.dispose();

      // Upgrade from v1.1.0 (already initialized, no hasCompletedOnboarding flag)
      SharedPreferences.setMockInitialValues({
        'chefbook_initialized_v1': true,
      });
      final upgradedApp = AppProvider();
      await upgradedApp.initialize(systemLanguageCode: 'en');
      expect(upgradedApp.settings.hasCompletedOnboarding, isTrue);
      upgradedApp.dispose();
    });

    test('AppSettings JSON round-trip preserves v1.2.0 fields', () {
      const settings = AppSettings(
        localeCode: 'en',
        hasCompletedOnboarding: true,
        cookingMode: AppSettings.cookingModeHome,
        storagePreference: AppSettings.storageGoogleDrive,
        developerModeEnabled: true,
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.hasCompletedOnboarding, isTrue);
      expect(restored.cookingMode, AppSettings.cookingModeHome);
      expect(restored.isHomeMode, isTrue);
      expect(restored.isProMode, isFalse);
      expect(restored.storagePreference, AppSettings.storageGoogleDrive);
      expect(restored.developerModeEnabled, isTrue);
    });
  });

  group('v1.2.0 Chef OS Pro Math: Brutto/Netto, Cooking Loss % & Share Formatting', () {
    test('NutritionService calculates coldLossPercent (Brutto->Netto) and hotLossPercent (shrinkage & grain hydration)', () {
      final service = NutritionService();
      final now = DateTime.now().toUtc();

      // 500g potato brutto with 20% peel loss -> 400g netto; 0% hot loss -> 400g yield
      final vegRecipe = Recipe(
        id: 'loss_veg',
        title: 'Картофель очищенный',
        servings: 2,
        ingredients: const [
          Ingredient(
            id: 'i1',
            name: 'Картофель',
            amount: 500,
            unit: 'г',
            coldLossPercent: 20,
            hotLossPercent: 0,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final vegRes = service.calculateRecipeNutrition(vegRecipe, {'loss_veg': vegRecipe});
      expect(vegRes.totalRawWeightGrams, closeTo(500, 0.1));
      expect(vegRes.totalNettoWeightGrams, closeTo(400, 0.1));
      expect(vegRes.effectiveYieldGrams, closeTo(400, 0.1));

      // 100g dry pasta with -150% hotLossPercent (water absorption) -> 250g cooked yield!
      final pastaRecipe = Recipe(
        id: 'loss_pasta',
        title: 'Отварная паста',
        servings: 1,
        ingredients: const [
          Ingredient(
            id: 'i2',
            name: 'Паста / Макароны (сухие)',
            amount: 100,
            unit: 'г',
            coldLossPercent: 0,
            hotLossPercent: -150,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final pastaRes = service.calculateRecipeNutrition(pastaRecipe, {'loss_pasta': pastaRecipe});
      expect(pastaRes.totalRawWeightGrams, closeTo(100, 0.1));
      expect(pastaRes.totalNettoWeightGrams, closeTo(100, 0.1));
      expect(pastaRes.totalCookedWeightGrams, closeTo(250, 0.1));
      expect(pastaRes.effectiveYieldGrams, closeTo(250, 0.1));
      // Calories stay equal to 100g dry pasta, while per100g reflects hydrated 250g yield
      expect(pastaRes.per100g.calories, closeTo(pastaRes.total.calories * 100.0 / 250.0, 0.1));
      expect(pastaRes.per100g.calories, lessThan(pastaRes.total.calories));

      // 500g beef with 10% coldLoss (trim -> 450g netto) + 28% hotLoss (shrinkage -> 324g cooked yield)
      final meatRecipe = Recipe(
        id: 'loss_meat',
        title: 'Стейк обжаренный',
        servings: 2,
        ingredients: const [
          Ingredient(
            id: 'i3',
            name: 'Говядина вырезка',
            amount: 500,
            unit: 'г',
            coldLossPercent: 10,
            hotLossPercent: 28,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );
      final rawBeefEntry = service.findEntry('Говядина вырезка')!;
      final meatRes = service.calculateRecipeNutrition(meatRecipe, {'loss_meat': meatRecipe});
      expect(meatRes.totalRawWeightGrams, closeTo(500, 0.1));
      expect(meatRes.totalNettoWeightGrams, closeTo(450, 0.1));
      expect(meatRes.totalCookedWeightGrams, closeTo(324, 0.1)); // 450 * (1 - 0.28)
      expect(meatRes.effectiveYieldGrams, closeTo(324, 0.1));
      // Total macros come from Netto (450g), while per100g is concentrated into 324g cooked yield
      expect(meatRes.total.calories, closeTo(rawBeefEntry.per100g.calories * 4.5, 0.2));
      expect(meatRes.per100g.calories, closeTo(meatRes.total.calories * 100.0 / 324.0, 0.2));
      expect(meatRes.per100g.calories, greaterThan(rawBeefEntry.per100g.calories));

      // Ingredient JSON backward compatibility
      final restoredIng = Ingredient.fromJson(vegRecipe.ingredients.first.toJson());
      expect(restoredIng.coldLossPercent, 20);
      expect(restoredIng.hotLossPercent, 0);
      expect(restoredIng.hasLosses, isTrue);

      final legacyIng = Ingredient.fromJson(const {
        'id': 'old',
        'name': 'Соль',
        'amount': 5,
        'unit': 'г',
      });
      expect(legacyIng.coldLossPercent, 0);
      expect(legacyIng.hotLossPercent, 0);
      expect(legacyIng.hasLosses, isFalse);
    });

    test('Recipe.isImported serializes cleanly and share text includes structured sections & ChefBook footer', () {
      final now = DateTime.now().toUtc();
      final recipe = Recipe(
        id: 'share_1',
        title: 'Стейк Рибай',
        prepTimeMinutes: 5,
        cookTimeMinutes: 13,
        servings: 2,
        isImported: true,
        ingredients: const [
          Ingredient(id: '1', name: 'Говядина вырезка', amount: 400, unit: 'г'),
        ],
        steps: const [
          RecipeStep(id: 's1', order: 1, instruction: 'Обжарить по 2.5 мин с каждой стороны.'),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final restored = Recipe.fromJson(recipe.toJson());
      expect(restored.isImported, isTrue);

      final nutrition = NutritionService().calculateRecipeNutrition(recipe, {'share_1': recipe});
      final shareRu = RecipeDetailScreen.formatRecipeShareText(recipe, nutrition, AppStrings.ru);
      expect(shareRu, contains('Стейк Рибай'));
      expect(shareRu, contains('Говядина вырезка'));
      expect(shareRu, contains('1. Обжарить'));
      expect(shareRu, endsWith('— ChefBook'));
    });
  });

  group('v1.2.0 Free Web Importer: CP1251 Decoder, Targeted Site Selectors & Share Intent', () {
    test('Cp1251Decoder decodes real Windows-1251 bytes via header, meta charset, and fallback heuristic', () {
      // "Борщ" in CP1251: Б=0xC1, о=0xEE, р=0xF0, щ=0xF9
      final borschtBytes = Uint8List.fromList([0xC1, 0xEE, 0xF0, 0xF9]);
      expect(Cp1251Decoder.decode(borschtBytes), 'Борщ');

      // Special CP1251 symbols: Ё (0xA8), ё (0xB8), № (0xB9), « (0xAB), » (0xBB)
      final specialBytes = Uint8List.fromList([0xA8, 0xB8, 0x20, 0xB9, 0x31, 0x20, 0xAB, 0xC1, 0xBB]);
      expect(Cp1251Decoder.decode(specialBytes), 'Ёё №1 «Б»');

      // Full HTML snippet in CP1251 with <meta charset="windows-1251">
      final prefix = '<meta charset="windows-1251"><h1>'.codeUnits;
      final suffix = '</h1>'.codeUnits;
      final htmlBytes = Uint8List.fromList([...prefix, ...borschtBytes, ...suffix]);
      final decoded = Cp1251Decoder.decodeHtmlBytes(htmlBytes);
      expect(decoded, contains('<h1>Борщ</h1>'));

      // Content-Type header detection without meta tag
      final headerBytes = Uint8List.fromList([...'<h1>'.codeUnits, ...borschtBytes, ...'</h1>'.codeUnits]);
      expect(
        Cp1251Decoder.decodeHtmlBytes(
          headerBytes,
          contentTypeHeader: 'text/html; charset=windows-1251',
        ),
        '<h1>Борщ</h1>',
      );

      // Heuristic fallback without header or meta when >= 8 CP1251 Cyrillic bytes exist
      // "Говядина борщ" in CP1251
      final longCp1251 = Uint8List.fromList([
        0xC3, 0xEE, 0xE2, 0xFF, 0xE4, 0xE8, 0xED, 0xE0, 0x20, 0xE1, 0xEE, 0xF0, 0xF9,
      ]);
      expect(Cp1251Decoder.decodeHtmlBytes(longCp1251), 'Говядина борщ');
    });

    test('RecipeImporterService.importFromUrl decodes CP1251 RussianFood HTTP response end-to-end with isImported == true', () async {
      // Encode RussianFood HTML as real Windows-1251 bytes
      List<int> toCp1251(String s) {
        const special = {
          'Ё': 0xA8, 'ё': 0xB8, '№': 0xB9, '«': 0xAB, '»': 0xBB, '—': 0x97, '–': 0x96,
        };
        final out = <int>[];
        for (final unit in s.codeUnits) {
          final ch = String.fromCharCode(unit);
          if (unit < 0x80) {
            out.add(unit);
          } else if (unit >= 0x0410 && unit <= 0x042F) {
            out.add(0xC0 + (unit - 0x0410));
          } else if (unit >= 0x0430 && unit <= 0x044F) {
            out.add(0xE0 + (unit - 0x0430));
          } else if (special.containsKey(ch)) {
            out.add(special[ch]!);
          } else {
            out.add(0x20);
          }
        }
        return out;
      }

      const rawHtml = '''
      <html><head><meta http-equiv="Content-Type" content="text/html; charset=windows-1251"></head>
      <body>
        <h1 class="title">Борщ украинский классический</h1>
        <table class="ingr">
          <tr><td>Продукты</td></tr>
          <tr><td>Свекла - 300 г</td></tr>
          <tr><td>Говядина - 500 г</td></tr>
        </table>
        <div class="step_n"><p>Варить говядину на слабом огне 50 минут.</p></div>
        <div class="step_n"><p>Добавить свеклу и тушить 15 минут.</p></div>
      </body></html>
      ''';

      final mockClient = MockClient(
        (_) async => http.Response.bytes(
          toCp1251(rawHtml),
          200,
          headers: {'content-type': 'text/html; charset=windows-1251'},
        ),
      );
      final importer = RecipeImporterService(client: mockClient);
      final result = await importer.importFromUrl(
        url: 'https://www.russianfood.com/recipes/recipe.php?rid=777',
        settings: const AppSettings(),
      );

      expect(result.isSuccess, isTrue);
      expect(result.recipe, isNotNull);
      expect(result.recipe!.isImported, isTrue);
      expect(result.recipe!.title, 'Борщ украинский классический');
      expect(result.recipe!.ingredients.length, 2);
      expect(result.recipe!.ingredients.first.name, contains('Свекла'));
      expect(result.recipe!.steps.length, 2);
      expect(result.recipe!.steps.first.timerSeconds, 50 * 60);
    });

    test('RecipeImporterService parses RussianFood, Allrecipes, Eda.ru, Gastronom.ru & BBC Good Food HTML with isImported: true', () {
      final importer = RecipeImporterService();

      const russianFoodHtml = '''
      <html><body>
        <h1 class="title">Солянка сборная мясная</h1>
        <table class="ingr">
          <tr><td>Продукты</td></tr>
          <tr><td>Говядина - 400 г</td></tr>
          <tr><td>Огурцы соленые - 150 г</td></tr>
        </table>
        <div class="step_n"><p>Сварить наваристый бульон 40 минут.</p></div>
        <div class="step_n"><p>Добавить нарезанные огурцы и довести до кипения.</p></div>
      </body></html>
      ''';

      final rfRes = importer.parseHtmlToRecipe(
        russianFoodHtml,
        sourceUrl: 'https://www.russianfood.com/recipes/recipe.php?rid=123',
      );
      expect(rfRes.recipe, isNotNull);
      expect(rfRes.method, 'RussianFood.com');
      expect(rfRes.recipe!.title, 'Солянка сборная мясная');
      expect(rfRes.recipe!.isImported, isTrue);
      expect(rfRes.recipe!.ingredients.length, 2);
      expect(rfRes.recipe!.steps.length, 2);

      const allrecipesHtml = '''
      <html><body>
        <h1 class="article-heading">Garlic Butter Salmon</h1>
        <ul>
          <li class="mntl-structured-ingredients__list-item">500 g salmon fillet</li>
          <li class="mntl-structured-ingredients__list-item">40 g butter</li>
        </ul>
        <ol>
          <li class="mntl-sc-block-group--LI"><p>Sear salmon skin-side down for 4 minutes.</p></li>
          <li class="mntl-sc-block-group--LI"><p>Baste with garlic butter for 2 minutes.</p></li>
        </ol>
      </body></html>
      ''';

      final arRes = importer.parseHtmlToRecipe(
        allrecipesHtml,
        sourceUrl: 'https://www.allrecipes.com/recipe/999/garlic-butter-salmon/',
      );
      expect(arRes.recipe, isNotNull);
      expect(arRes.method, 'Allrecipes.com');
      expect(arRes.recipe!.isImported, isTrue);
      expect(arRes.recipe!.ingredients.length, 2);
      expect(arRes.recipe!.steps.length, 2);

      const edaRuHtml = '''
      <html><body>
        <h1>Сырники из творога</h1>
        <div data-testid="ingredient-item">Творог 9% - 400 г</div>
        <div data-testid="ingredient-item">Мука пшеничная - 60 г</div>
        <div data-testid="instruction-step">Смешать творог с мукой и сформировать шайбы.</div>
        <div data-testid="instruction-step">Жарить по 3 минуты с каждой стороны.</div>
      </body></html>
      ''';
      final edaRes = importer.parseHtmlToRecipe(
        edaRuHtml,
        sourceUrl: 'https://eda.ru/recepty/zavtraki/syrniki-123',
      );
      expect(edaRes.recipe, isNotNull);
      expect(edaRes.method, 'Eda.ru');
      expect(edaRes.recipe!.isImported, isTrue);
      expect(edaRes.recipe!.ingredients.length, 2);
      expect(edaRes.recipe!.steps.length, 2);

      const bbcHtml = '''
      <html><body>
        <h1 class="heading-1">Classic Tomato Risotto</h1>
        <ul class="recipe__ingredients">
          <li>300 g arborio rice</li>
          <li>800 ml vegetable stock</li>
        </ul>
        <ol class="recipe__method-steps">
          <li><p>Toast rice gently for 2 minutes.</p></li>
          <li><p>Add warm stock ladle by ladle for 18 minutes.</p></li>
        </ol>
      </body></html>
      ''';
      final bbcRes = importer.parseHtmlToRecipe(
        bbcHtml,
        sourceUrl: 'https://www.bbcgoodfood.com/recipes/classic-tomato-risotto',
      );
      expect(bbcRes.recipe, isNotNull);
      expect(bbcRes.method, 'BBC Good Food');
      expect(bbcRes.recipe!.isImported, isTrue);
      expect(bbcRes.recipe!.ingredients.length, 2);
      expect(bbcRes.recipe!.steps.length, 2);
    });

    test('ShareIntentService.extractFirstUrl extracts recipe URL from shared Chrome/Telegram text', () {
      expect(
        ShareIntentService.extractFirstUrl(
          'Классный рецепт пасты: https://eda.ru/recepty/pasta-karbonara-12345 попробуй!',
        ),
        'https://eda.ru/recepty/pasta-karbonara-12345',
      );
      expect(
        ShareIntentService.extractFirstUrl('Просто текст рецепта: 200 г муки, 2 яйца'),
        isNull,
      );
    });
  });

  group('v1.2.0 Widget Flows: Onboarding, Discover, Developer Mode & Shopping Undo', () {
    testWidgets('fresh install launches OnboardingScreen, walks 3 steps, and lands on HomeShell', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final mockClient = MockClient(
        (_) async => http.Response('{"version":"1.2.0","buildNumber":3}', 200),
      );
      final app = AppProvider(updateService: UpdateService(client: mockClient));
      final timers = TimerProvider(timerService: app.timerService, storage: app.storage);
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
          child: const ChefBookApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Welcome — toggle language & theme cleanly with zero overflow
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Добро пожаловать в ChefBook'), findsOneWidget);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(app.settings.localeCode, 'en');
      expect(find.text('Welcome to ChefBook'), findsOneWidget);
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(app.settings.themeMode, AppThemeMode.light);
      // Switch back to RU + Dark
      await tester.tap(find.text('Русский'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Тёмная'));
      await tester.pumpAndSettle();
      expect(app.settings.localeCode, 'ru');
      expect(app.settings.themeMode, AppThemeMode.dark);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Далее'));
      await tester.pumpAndSettle();

      // Step 2: Storage — select Google Drive option
      expect(find.text('Где хранить ваши рецепты?'), findsOneWidget);
      await tester.tap(find.text('Google Диск'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Далее'));
      await tester.pumpAndSettle();

      // Step 3: Cooking style -> select Home Kitchen and Get Started
      expect(find.text('Ваш стиль готовки'), findsOneWidget);
      await tester.tap(find.text('Домашняя кухня'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Начать'));
      await tester.pumpAndSettle();

      expect(app.settings.hasCompletedOnboarding, isTrue);
      expect(app.settings.storagePreference, AppSettings.storageGoogleDrive);
      expect(app.settings.cookingMode, AppSettings.cookingModeHome);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('OnboardingScreen Skip button finishes onboarding immediately with zero overflow on 390x844', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final mockClient = MockClient(
        (_) async => http.Response('{"version":"1.2.0","buildNumber":3}', 200),
      );
      final app = AppProvider(updateService: UpdateService(client: mockClient));
      final timers = TimerProvider(timerService: app.timerService, storage: app.storage);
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
          child: const ChefBookApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('Пропустить'), findsOneWidget);
      await tester.tap(find.text('Пропустить'));
      await tester.pumpAndSettle();

      expect(app.settings.hasCompletedOnboarding, isTrue);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('DiscoverScreen has 18+ curated recipes, filters collections, and saves in 1 tap', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      expect(CuratedSearchCatalog.searchLocalCurated('').length, greaterThanOrEqualTo(18));

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      await app.completeOnboarding();
      addTearDown(app.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: const MaterialApp(home: DiscoverScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Обзор'), findsOneWidget);
      expect(find.text('Соус Бешамель (базовая заготовка)'), findsOneWidget);

      // Filter by Desserts collection
      await tester.tap(find.widgetWithText(ChoiceChip, 'Десерты'));
      await tester.pumpAndSettle();
      expect(find.text('Баскский чизкейк «Сан-Себастьян»'), findsOneWidget);

      // Save in 1 tap -> switches to green Saved badge
      final beforeCount = app.recipes.length;
      await tester.tap(find.text('В мою книгу').first);
      await tester.pumpAndSettle();
      expect(app.recipes.length, beforeCount + 1);
      expect(find.text('В вашей книге'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to EN locale and verify EN collections + 1-tap "Save to My Recipes" -> "Saved" badge
      await app.setLocaleCode('en');
      await tester.pumpAndSettle();
      expect(find.text('Discover'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sauces & Preps'));
      await tester.pumpAndSettle();
      final countBeforeEn = app.recipes.length;
      await tester.tap(find.text('Save to My Recipes').first);
      await tester.pumpAndSettle();
      expect(app.recipes.length, countBeforeEn + 1);
      expect(find.text('Saved'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen renders 3-layer layout and unlocks hidden Developer Tools (Package ID & SHA-1) after 7 taps', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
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

      // Layer 1 header visible initially
      expect(find.text('ОСНОВНЫЕ'), findsOneWidget);
      // Developer section, Package ID & SHA-1 hidden initially
      expect(find.text('ДЛЯ РАЗРАБОТЧИКОВ'), findsNothing);
      expect(find.text('Android Package ID'), findsNothing);
      expect(find.text(GoogleDriveSyncService.androidReleaseSha1), findsNothing);

      // Layer 2 header visible on scroll
      await tester.scrollUntilVisible(
        find.text('РАСШИРЕННЫЕ'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('РАСШИРЕННЫЕ'), findsOneWidget);

      // Layer 3 header & App Version visible on scroll
      final versionTile = find.text('Версия приложения');
      await tester.scrollUntilVisible(
        versionTile,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('О ПРИЛОЖЕНИИ'), findsOneWidget);

      // Tap version 7 times
      for (var i = 0; i < 7; i++) {
        await tester.tap(versionTile);
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      expect(app.settings.developerModeEnabled, isTrue);
      await tester.scrollUntilVisible(
        find.text('ДЛЯ РАЗРАБОТЧИКОВ'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('ДЛЯ РАЗРАБОТЧИКОВ'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Release Keystore SHA-1'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Android Package ID'), findsOneWidget);
      expect(find.text('com.chefbook.chef_recipe_box'), findsOneWidget);
      expect(find.text('Release Keystore SHA-1'), findsOneWidget);
      expect(
        find.text('BC:A3:6A:C1:6D:99:B8:4E:08:7A:FD:3E:20:EE:0A:A1:97:F5:76:D8'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('ShoppingListScreen supports Dismissible swipe-to-delete and Undo restores item cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      await app.completeOnboarding();
      addTearDown(app.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: const MaterialApp(home: ShoppingListScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final initialCount = app.shoppingItems.length;
      expect(initialCount, greaterThan(0));
      final targetItem = app.shoppingItems.first;
      expect(find.text(targetItem.name), findsOneWidget);

      // Swipe Dismissible endToStart to delete
      final dismissibleFinder = find.byKey(ValueKey(targetItem.id));
      expect(dismissibleFinder, findsOneWidget);
      await tester.drag(dismissibleFinder, const Offset(-450, 0));
      await tester.pumpAndSettle();

      expect(app.shoppingItems.length, initialCount - 1);
      expect(app.shoppingItems.any((e) => e.id == targetItem.id), isFalse);
      expect(find.text('Отменить'), findsOneWidget);

      // Tap Undo -> item restored cleanly
      await tester.tap(find.text('Отменить'));
      await tester.pumpAndSettle();

      expect(app.shoppingItems.length, initialCount);
      expect(app.shoppingItems.any((e) => e.id == targetItem.id), isTrue);
      expect(find.text(targetItem.name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RecipeDetailScreen toggles Cook Mode with Screen Awake pill cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      final timers = TimerProvider(timerService: app.timerService, storage: app.storage);
      await app.initialize(systemLanguageCode: 'ru');
      await app.completeOnboarding();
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
          child: const MaterialApp(
            home: RecipeDetailScreen(recipeId: 'recipe_miso_eggplant'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Экран не гаснет'), findsNothing);
      await tester.tap(find.byTooltip('Режим готовки'));
      await tester.pumpAndSettle();
      expect(find.text('Экран не гаснет'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
