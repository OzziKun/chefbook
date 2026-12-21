import 'dart:convert';
import 'dart:isolate';

import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/models/recipe_step.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/screens/import_search_screen.dart';
import 'package:chef_recipe_box/screens/recipe_detail_screen.dart';
import 'package:chef_recipe_box/services/recipe_importer_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('v1.4.2 Isolate Regression & Auto-Translate Defaults', () {
    test('Isolate.run in importFromUrl never fails when non-sendable object is captured in onProgress',
        () async {
      const sampleHtml = '''
<!DOCTYPE html>
<html lang="ru">
<head>
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@type": "Recipe",
    "name": "Омлет шефа",
    "recipeIngredient": ["3 шт яйца", "50 мл молока"],
    "recipeInstructions": ["Взбить яйца с молоком и жарить 3 минуты."]
  }
  </script>
</head>
<body><h1>Омлет шефа</h1></body>
</html>
''';
      final receivePort = ReceivePort();
      addTearDown(receivePort.close);

      final progressEvents = <String>[];
      final client = MockClient((_) async {
        return http.Response.bytes(utf8.encode(sampleHtml), 200);
      });

      final importer = RecipeImporterService(client: client);
      final result = await importer.importFromUrl(
        url: 'https://example.com/omelet',
        settings: const AppSettings(),
        onProgress: (step) {
          // Intentionally capture a non-sendable ReceivePort in callback closure.
          progressEvents.add('${receivePort.hashCode}:$step');
        },
      );

      expect(result.isSuccess, isTrue);
      expect(result.recipe!.title, 'Омлет шефа');
      expect(progressEvents.length, greaterThanOrEqualTo(3));
    });

    test('AppSettings.autoTranslateImports defaults to false and honors bilingual targetLocale',
        () async {
      const defaults = AppSettings();
      expect(defaults.autoTranslateImports, isFalse);

      final fromEmptyJson = AppSettings.fromJson(const {});
      expect(fromEmptyJson.autoTranslateImports, isFalse);

      const enHtml = '''
<!DOCTYPE html>
<html lang="en">
<head>
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@type": "Recipe",
    "name": "Garlic Butter Steak",
    "recipeIngredient": ["400 g beef tenderloin", "2 tbsp butter"],
    "recipeInstructions": ["Sear steak for 4 minutes per side."]
  }
  </script>
</head>
<body></body>
</html>
''';

      const ruHtml = '''
<!DOCTYPE html>
<html lang="ru">
<head>
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@type": "Recipe",
    "name": "Сырники домашние",
    "recipeIngredient": ["400 г творога", "2 шт яйца"],
    "recipeInstructions": ["Смешать ингредиенты и жарить 5 минут."]
  }
  </script>
</head>
<body></body>
</html>
''';

      int aiCalls = 0;
      String? lastAiPrompt;
      final client = MockClient((request) async {
        if (request.url.host == 'generativelanguage.googleapis.com') {
          aiCalls++;
          lastAiPrompt = request.body;
          final translatedJson = jsonEncode({
            'title': 'Homemade Cottage Cheese Pancakes',
            'description': 'Classic breakfast pancakes',
            'prepTimeMinutes': 10,
            'cookTimeMinutes': 10,
            'servings': 4,
            'ingredients': [
              {'name': 'Cottage cheese', 'amount': 400, 'unit': 'g'},
              {'name': 'Eggs', 'amount': 2, 'unit': 'pcs'},
            ],
            'steps': [
              {'instruction': 'Mix ingredients and pan-fry for 5 minutes.', 'timerSeconds': 300},
            ],
          });
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': translatedJson},
                      ],
                    },
                  },
                ],
              }),
            ),
            200,
          );
        }
        if (request.url.path.contains('ru')) {
          return http.Response.bytes(utf8.encode(ruHtml), 200);
        }
        return http.Response.bytes(utf8.encode(enHtml), 200);
      });

      final importer = RecipeImporterService(client: client);

      // 1) EN app importing EN recipe with translation switch ON -> NO AI call & NO warning
      final enOnEn = await importer.importFromUrl(
        url: 'https://example.com/en-steak',
        settings: const AppSettings(
          localeCode: 'en',
          aiProvider: AiProvider.gemini,
          aiApiKey: 'test-key',
        ),
        translateToTargetLanguage: true,
        targetLocale: 'en',
      );
      expect(enOnEn.isSuccess, isTrue);
      expect(enOnEn.needsAiKeyForTranslation, isFalse);
      expect(enOnEn.isTranslated, isFalse);
      expect(aiCalls, 0);

      // 2) EN app importing RU recipe with translation OFF -> NO AI call & NO warning
      final ruOff = await importer.importFromUrl(
        url: 'https://example.com/ru-syrniki',
        settings: const AppSettings(localeCode: 'en'),
        translateToTargetLanguage: false,
        targetLocale: 'en',
      );
      expect(ruOff.isSuccess, isTrue);
      expect(ruOff.needsAiKeyForTranslation, isFalse);
      expect(ruOff.isTranslated, isFalse);
      expect(aiCalls, 0);

      // 3) EN app importing RU recipe with translation ON -> translates to English via AI
      final ruToEn = await importer.importFromUrl(
        url: 'https://example.com/ru-syrniki',
        settings: const AppSettings(
          localeCode: 'en',
          aiProvider: AiProvider.gemini,
          aiApiKey: 'test-key',
        ),
        translateToTargetLanguage: true,
        targetLocale: 'en',
      );
      expect(aiCalls, 1);
      expect(lastAiPrompt, contains('culinary English'));
      expect(ruToEn.isSuccess, isTrue);
      expect(ruToEn.isTranslated, isTrue);
      expect(ruToEn.translatedToLocale, 'en');
      expect(ruToEn.translatedToRussian, isFalse);
      expect(ruToEn.recipe!.title, 'Homemade Cottage Cheese Pancakes');
    });
  });

  group('v1.4.2 Multi-Section Recipes & Article HTML Parsing', () {
    test('Parses ysia.ru-style article HTML with 3 inline sections, 13 ingredients, 7 steps, and zero footer noise',
        () async {
      const ysiaHtml = '''
<!DOCTYPE html>
<html lang="ru">
<head>
  <meta property="og:title" content="Торт «Птичье молоко» по ГОСТу — ЯСИА" />
  <meta property="og:description" content="Тонкий бисквит, нежное суфле и шоколадная глазурь." />
  <meta property="og:image" content="https://ysia.ru/bird.jpg" />
</head>
<body>
  <nav><span itemprop="name">ЯСИА Новости</span></nav>
  <article>
    <h1>Торт «Птичье молоко» по ГОСТу: тот самый десерт из детства</h1>
    <p>Этот десерт многие помнят с детства: тонкий бисквит, нежное суфле и хрустящая шоколадная глазурь.</p>
    <p><strong>Ингредиенты</strong></p>
    <p>Для бисквита: 70 г пшеничной муки, 50 г сливочного масла, 50 г сахара, 1 куриное яйцо.</p>
    <p>Для суфле: 30 г белка, 100 г сливочного масла, 2 г агар-агара, 230 г сахара, 1/4 ч. л. лимонной кислоты, 50 г сгущенного молока, 1 г ванилина.</p>
    <p>Для шоколадной глазури: 40 г горького шоколада, 25 г сливочного масла.</p>
    <p><strong>Приготовление</strong></p>
    <p>Сначала подготовьте все ингредиенты по списку. Сливочное масло комнатной температуры взбейте с сахаром до побеления, введите яйцо и тщательно взбейте.</p>
    <p>На пергаменте нарисуйте два круга диаметром 16 см, переверните на обратную сторону и равномерно распределите тесто. Выпекайте в разогретой до 220 градусов духовке 10 минут.</p>
    <p>Для суфле агар-агар положите в сотейник, залейте 75 г воды и оставьте на 2 часа. Сливочное масло соедините со сгущенным молоком и ванилином и взбейте до побеления.</p>
    <p>Сотейник с агаром поставьте на огонь и доведите до кипения. Всыпьте сахар, перемешайте и доведите сироп до 110 градусов.</p>
    <p>Тем временем взбейте белок до плотной белой пены, добавьте лимонную кислоту и взбивайте до устойчивых пиков. Влейте сироп и соедините с масляной смесью.</p>
    <p>В разъемную форму положите корж, выложите суфле, накройте вторым коржом и поставьте в холодильник на 3–4 часа.</p>
    <p>Для глазури растопите шоколад и сливочное масло на водяной бане и вылейте на торт. Поставьте в холодильник на 1 час.</p>
    <div>Добавить в источники</div>
    <ul class="tags"><li>ГОСТрецепты</li></ul>
    <div>Поделиться:</div>
    <h2>Все новости</h2>
    <p>В Якутии подвели итоги года.</p>
  </article>
</body>
</html>
''';
      final client = MockClient((_) async {
        return http.Response.bytes(utf8.encode(ysiaHtml), 200);
      });
      final importer = RecipeImporterService(client: client);
      final res = await importer.importFromUrl(
        url: 'https://ysia.ru/tort-ptiche-moloko-po-gostu-tot-samyj-desert-iz-detstva/',
        settings: const AppSettings(),
      );

      expect(res.isSuccess, isTrue);
      final recipe = res.recipe!;
      expect(
        recipe.title,
        'Торт «Птичье молоко» по ГОСТу: тот самый десерт из детства',
      );
      expect(recipe.ingredients.length, 13);

      final biscuitIngs = recipe.ingredients
          .where((i) => i.section == 'Для бисквита')
          .toList();
      final souffleIngs = recipe.ingredients
          .where((i) => i.section == 'Для суфле')
          .toList();
      final glazeIngs = recipe.ingredients
          .where((i) => i.section == 'Для шоколадной глазури')
          .toList();

      expect(biscuitIngs.length, 4);
      expect(souffleIngs.length, 7);
      expect(glazeIngs.length, 2);

      // Trailing period stripped and fraction + spaced unit parsed cleanly
      expect(biscuitIngs.last.name, 'Куриное яйцо');
      expect(biscuitIngs.last.amount, 1);

      final citricAcid = souffleIngs[4];
      expect(citricAcid.amount, 0.25);
      expect(citricAcid.unit, 'ч.л.');
      expect(citricAcid.name, 'Лимонной кислоты');

      // 7 steps extracted without footer/news noise and with timers
      expect(recipe.steps.length, 7);
      expect(
        recipe.steps.any((s) => s.instruction.contains('Все новости') || s.instruction.contains('Якутии')),
        isFalse,
      );
      expect(recipe.steps[1].timerSeconds, 600);
      expect(recipe.steps[2].timerSeconds, 7200);
      expect(recipe.steps[5].timerSeconds, 12600);
      expect(recipe.steps[6].timerSeconds, 3600);
    });

    test('Plain-text multi-section parsing & JSON-LD HowToSection preserve sections',
        () {
      const plainText = '''
Медовик классический
Ингредиенты:
Тесто:
300 г муки
100 г мёда
Крем:
500 г сметаны 25%
120 г сахарной пудры

Приготовление:
Тесто:
1. Замесить тесто и выпекать коржи 10 минут.
Крем:
2. Взбить сметану с сахарной пудрой.
''';
      final importer = RecipeImporterService();
      final plain = importer.parsePlainTextToRecipe(plainText);
      expect(plain.ingredients.length, 4);
      expect(plain.ingredients[0].section, 'Тесто');
      expect(plain.ingredients[1].section, 'Тесто');
      expect(plain.ingredients[2].section, 'Крем');
      expect(plain.ingredients[3].section, 'Крем');
      expect(plain.steps.length, 2);
      expect(plain.steps[0].section, 'Тесто');
      expect(plain.steps[1].section, 'Крем');

      const jsonLdHtml = '''
<!DOCTYPE html>
<html><head><script type="application/ld+json">
{
  "@context": "https://schema.org",
  "@type": "Recipe",
  "name": "Секционный тарт",
  "recipeIngredient": ["Для основы:", "200 г муки", "Для начинки:", "300 г яблок"],
  "recipeInstructions": [
    {
      "@type": "HowToSection",
      "name": "Основа",
      "itemListElement": [{"@type": "HowToStep", "text": "Выпечь основу 15 минут."}]
    },
    {
      "@type": "HowToSection",
      "name": "Начинка",
      "itemListElement": [{"@type": "HowToStep", "text": "Карамелизировать яблоки 10 минут."}]
    }
  ]
}
</script></head><body></body></html>
''';
      final parsed = importer.parseHtmlToRecipe(jsonLdHtml);
      expect(parsed.recipe, isNotNull);
      expect(parsed.recipe!.ingredients[0].section, 'Для основы');
      expect(parsed.recipe!.ingredients[1].section, 'Для начинки');
      expect(parsed.recipe!.steps[0].section, 'Основа');
      expect(parsed.recipe!.steps[1].section, 'Начинка');
    });

    test('Ingredient & RecipeStep JSON round-trip with and without section', () {
      const ingWithSec = Ingredient(
        id: 'i1',
        name: 'Мука',
        amount: 200,
        unit: 'г',
        section: 'Бисквит',
      );
      const ingNoSec = Ingredient(
        id: 'i2',
        name: 'Сахар',
        amount: 100,
        unit: 'г',
      );
      final ingWithJson = ingWithSec.toJson();
      final ingNoJson = ingNoSec.toJson();
      expect(ingWithJson['section'], 'Бисквит');
      expect(ingNoJson.containsKey('section'), isFalse);
      expect(Ingredient.fromJson(ingWithJson).section, 'Бисквит');
      expect(Ingredient.fromJson(ingNoJson).section, isNull);
      expect(ingWithSec.copyWith(clearSection: true).section, isNull);

      const stepWithSec = RecipeStep(
        id: 's1',
        order: 1,
        instruction: 'Смешать всё.',
        section: 'Бисквит',
      );
      const stepNoSec = RecipeStep(
        id: 's2',
        order: 2,
        instruction: 'Подать.',
      );
      final stepWithJson = stepWithSec.toJson();
      final stepNoJson = stepNoSec.toJson();
      expect(stepWithJson['section'], 'Бисквит');
      expect(stepNoJson.containsKey('section'), isFalse);
      expect(RecipeStep.fromJson(stepWithJson).section, 'Бисквит');
      expect(RecipeStep.fromJson(stepNoJson).section, isNull);
      expect(stepWithSec.copyWith(clearSection: true).section, isNull);
    });
  });

  group('v1.4.2 Widget Flows — Multi-Section Detail & Import Switch', () {
    testWidgets('RecipeDetailScreen renders 3 sections and extracts section into linked Prep on 360x800',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final provider = AppProvider();
      final timerProvider = TimerProvider(
        timerService: provider.timerService,
        storage: provider.storage,
      );
      await provider.initialize(systemLanguageCode: 'ru');
      await provider.setCookingMode(AppSettings.cookingModePro);
      await timerProvider.initialize();
      addTearDown(() {
        timerProvider.dispose();
        provider.dispose();
      });

      final now = DateTime.now().toUtc();
      const recipeId = 'bird_milk_test';
      await provider.saveRecipe(
        Recipe(
          id: recipeId,
          title: 'Птичье молоко',
          servings: 6,
          ingredients: const [
            Ingredient(
              id: 'b1',
              name: 'Мука пшеничная',
              amount: 70,
              unit: 'г',
              section: 'Для бисквита',
            ),
            Ingredient(
              id: 'b2',
              name: 'Сахар',
              amount: 50,
              unit: 'г',
              section: 'Для бисквита',
            ),
            Ingredient(
              id: 's1',
              name: 'Сливочное масло',
              amount: 100,
              unit: 'г',
              section: 'Для суфле',
            ),
            Ingredient(
              id: 'g1',
              name: 'Горький шоколад',
              amount: 40,
              unit: 'г',
              section: 'Для глазури',
            ),
          ],
          steps: const [
            RecipeStep(id: 'st1', order: 1, instruction: 'Испечь бисквит.'),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AppProvider>.value(value: provider),
            ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
          ],
          child: const MaterialApp(
            home: RecipeDetailScreen(recipeId: recipeId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mainScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Для бисквита'),
        200,
        scrollable: mainScrollable,
      );
      expect(find.text('Для бисквита'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Для суфле'),
        200,
        scrollable: mainScrollable,
      );
      expect(find.text('Для суфле'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Для глазури'),
        200,
        scrollable: mainScrollable,
      );
      expect(find.text('Для глазури'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Extract "Для бисквита" to a Prep
      await tester.scrollUntilVisible(
        find.text('Для бисквита'),
        -200,
        scrollable: mainScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('В заготовку (П/Ф)').first);
      await tester.pumpAndSettle();

      expect(find.text('Вынести раздел в заготовку'), findsOneWidget);
      await tester.tap(find.text('Создать'));
      await tester.pumpAndSettle();

      final preps = provider.recipes.where((r) => r.isPrep && r.title.contains('Бисквит')).toList();
      expect(preps.length, 1);
      final createdPrep = preps.first;
      expect(createdPrep.ingredients.length, 2);
      expect(createdPrep.ingredients.every((i) => i.section == null), isTrue);

      final updatedParent = provider.getRecipeById(recipeId)!;
      expect(updatedParent.ingredients.any((i) => i.subRecipeId == createdPrep.id), isTrue);
      expect(updatedParent.ingredients.any((i) => i.section == 'Для бисквита'), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ImportSearchScreen translation switch defaults OFF on EN locale',
        (tester) async {
      final provider = AppProvider();
      await provider.initialize(systemLanguageCode: 'en');
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: ImportSearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Translate to English (AI)'), findsOneWidget);
      final enSwitch =
          tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(enSwitch.value, isFalse);
    });

    testWidgets('ImportSearchScreen translation switch defaults OFF on RU locale',
        (tester) async {
      final provider = AppProvider();
      await provider.initialize(systemLanguageCode: 'ru');
      addTearDown(provider.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: ImportSearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Перевести на русский (AI)'), findsOneWidget);
      final ruSwitch =
          tester.widget<SwitchListTile>(find.byType(SwitchListTile));
      expect(ruSwitch.value, isFalse);
    });
  });
}
