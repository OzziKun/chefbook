import 'dart:convert';

import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/services/ingredient_parser.dart';
import 'package:chef_recipe_box/services/recipe_importer_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('IngredientParser — ISO-8601 duration parsing', () {
    test('parses PT15M, PT1H30M, PT45S, days, and fallback strings', () {
      expect(IngredientParser.parseIsoDurationMinutes('PT15M'), 15);
      expect(IngredientParser.parseIsoDurationMinutes('PT1H30M'), 90);
      expect(IngredientParser.parseIsoDurationMinutes('PT45S'), 1);
      expect(IngredientParser.parseIsoDurationMinutes('PT20S'), 0);
      expect(IngredientParser.parseIsoDurationMinutes('P0DT0H15M'), 15);
      expect(IngredientParser.parseIsoDurationMinutes('P1DT2H10M'), 1570);
      expect(IngredientParser.parseIsoDurationMinutes('pt2h'), 120);
      expect(IngredientParser.parseIsoDurationMinutes('45 мин'), 45);
      expect(IngredientParser.parseIsoDurationMinutes(null), 0);
      expect(IngredientParser.parseIsoDurationMinutes(''), 0);
    });
  });

  group('IngredientParser — RU/EN ingredient line parsing', () {
    test('parses standard Russian ingredient formats', () {
      final chicken = IngredientParser.parseLine('250 г куриного филе');
      expect(chicken.amount, 250);
      expect(chicken.unit, 'г');
      expect(chicken.name, 'Куриного филе');

      final soy = IngredientParser.parseLine('1.5 ст.л. соевого соуса');
      expect(soy.amount, 1.5);
      expect(soy.unit, 'ст.л.');
      expect(soy.name, 'Соевого соуса');

      final salt = IngredientParser.parseLine('1/2 ч.л. соли');
      expect(salt.amount, 0.5);
      expect(salt.unit, 'ч.л.');
      expect(salt.name, 'Соли');

      final eggs = IngredientParser.parseLine('2 шт яйца');
      expect(eggs.amount, 2);
      expect(eggs.unit, 'шт');
      expect(eggs.name, 'Яйца');
    });

    test('parses dash-separated, bulleted, numbered, fractions, notes, and EN lines', () {
      final dash = IngredientParser.parseLine('Мука пшеничная — 200 г (просеянная)');
      expect(dash.name, 'Мука пшеничная');
      expect(dash.amount, 200);
      expect(dash.unit, 'г');
      expect(dash.note, 'просеянная');

      final bullet = IngredientParser.parseLine('• 3 зубчика чеснока');
      expect(bullet.amount, 3);
      expect(bullet.unit, 'зубчик');
      expect(bullet.name, 'Чеснока');

      final numbered = IngredientParser.parseLine('1. 2 шт яйца');
      expect(numbered.amount, 2);
      expect(numbered.unit, 'шт');
      expect(numbered.name, 'Яйца');

      final mixedEn = IngredientParser.parseLine('1 1/2 tbsp olive oil (extra virgin)');
      expect(mixedEn.amount, 1.5);
      expect(mixedEn.unit, 'ст.л.');
      expect(mixedEn.name, 'Olive oil');
      expect(mixedEn.note, 'extra virgin');

      final unicodeFrac = IngredientParser.parseLine('½ tsp black pepper');
      expect(unicodeFrac.amount, 0.5);
      expect(unicodeFrac.unit, 'ч.л.');
      expect(unicodeFrac.name, 'Black pepper');

      final range = IngredientParser.parseLine('2-3 шт томатов');
      expect(range.amount, 2.5);
      expect(range.unit, 'шт');
      expect(range.name, 'Томатов');

      final toTaste = IngredientParser.parseLine('Соль по вкусу');
      expect(toTaste.amount, 0);
      expect(toTaste.unit, 'по вкусу');
      expect(toTaste.name, 'Соль');
    });
  });

  group('IngredientParser — step timer extraction', () {
    test('extracts RU and EN timer seconds from cooking instructions', () {
      expect(IngredientParser.extractTimerSeconds('Запекать 25 минут при 200°C'), 1500);
      expect(IngredientParser.extractTimerSeconds('Варить 1 час 10 мин на малом огне'), 4200);
      expect(IngredientParser.extractTimerSeconds('Обжарить 45 сек до аромата'), 45);
      expect(IngredientParser.extractTimerSeconds('Выпекать 18-20 минут'), 1140);
      expect(IngredientParser.extractTimerSeconds('Томить 1.5 часа'), 5400);
      expect(IngredientParser.extractTimerSeconds('Simmer for 1 hour 30 mins'), 5400);
      expect(IngredientParser.extractTimerSeconds('Bake for 15 minutes until golden'), 900);
      expect(IngredientParser.extractTimerSeconds('Sear 45 seconds per side'), 45);
      expect(IngredientParser.extractTimerSeconds('Нарезать зелень и подать к столу'), isNull);
    });
  });

  group('RecipeImporterService — Tier 1 JSON-LD, Microdata/HTML, and Tier 2 AI fallback', () {
    test('Tier 1: extracts Schema.org JSON-LD with @graph and HowToSection via MockClient', () async {
      const jsonLdHtml = '''
<!DOCTYPE html>
<html lang="ru">
<head>
  <meta property="og:image" content="https://example.com/fallback.jpg" />
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebPage",
        "name": "Кулинарный блог"
      },
      {
        "@type": ["Recipe"],
        "name": "Паста с креветками и чесноком",
        "description": "Быстрая ресторанная паста в чесночном масле",
        "image": {"@type": "ImageObject", "url": "https://example.com/pasta.jpg"},
        "prepTime": "PT15M",
        "cookTime": "PT1H30M",
        "recipeYield": "4 порции",
        "recipeIngredient": [
          "250 г куриного филе",
          "1.5 ст.л. соевого соуса",
          "1/2 ч.л. соли",
          "2 шт яйца"
        ],
        "recipeInstructions": [
          {
            "@type": "HowToSection",
            "name": "Подготовка",
            "itemListElement": [
              {"@type": "HowToStep", "text": "Отварить пасту 10 минут до аль денте."},
              {"@type": "HowToStep", "text": "Обжарить чеснок 45 сек на оливковом масле."}
            ]
          },
          {
            "@type": "HowToStep",
            "text": "Соединить всё и подавать горячим."
          }
        ]
      }
    ]
  }
  </script>
</head>
<body><h1>Паста</h1></body>
</html>
''';

      final mockClient = MockClient((request) async {
        expect(request.url.toString(), 'https://chef.example.com/pasta');
        return http.Response.bytes(utf8.encode(jsonLdHtml), 200);
      });

      final importer = RecipeImporterService(client: mockClient);
      final result = await importer.importFromUrl(
        url: 'https://chef.example.com/pasta',
        settings: const AppSettings(),
        translateToRussian: true,
      );

      expect(result.isSuccess, isTrue);
      expect(result.usedAiFallback, isFalse);
      expect(result.needsAiKeyForTranslation, isFalse);
      final recipe = result.recipe!;
      expect(recipe.title, 'Паста с креветками и чесноком');
      expect(recipe.photoUrl, 'https://example.com/pasta.jpg');
      expect(recipe.prepTimeMinutes, 15);
      expect(recipe.cookTimeMinutes, 90);
      expect(recipe.servings, 4);
      expect(recipe.ingredients.length, 4);
      expect(recipe.ingredients[0].amount, 250);
      expect(recipe.ingredients[3].amount, 2);
      expect(recipe.ingredients[3].unit, 'шт');
      expect(recipe.steps.length, 3);
      expect(recipe.steps[0].timerSeconds, 600);
      expect(recipe.steps[1].timerSeconds, 45);
      expect(recipe.steps[2].timerSeconds, isNull);
    });

    test('Tier 1: falls back to HTML/OpenGraph heuristic when JSON-LD is absent', () async {
      const heuristicHtml = '''
<!DOCTYPE html>
<html lang="ru">
<head>
  <meta property="og:title" content="Крем-суп из тыквы" />
  <meta property="og:description" content="Нежный осенний суп-пюре" />
  <meta property="og:image" content="https://example.com/pumpkin.jpg" />
</head>
<body>
  <h1>Крем-суп из тыквы</h1>
  <h2>Ингредиенты</h2>
  <ul>
    <li>500 г тыквы</li>
    <li>200 мл сливок</li>
    <li>1 ч.л. соли</li>
  </ul>
  <h2>Способ приготовления</h2>
  <ol>
    <li>Запекать тыкву 25 минут при 190°C.</li>
    <li>Пробить блендером со сливками и прогреть 5 минут.</li>
  </ol>
</body>
</html>
''';

      final mockClient = MockClient((request) async {
        return http.Response.bytes(utf8.encode(heuristicHtml), 200);
      });

      final importer = RecipeImporterService(client: mockClient);
      final result = await importer.importFromUrl(
        url: 'https://blog.example.com/pumpkin',
        settings: const AppSettings(),
      );

      expect(result.isSuccess, isTrue);
      expect(result.usedAiFallback, isFalse);
      expect(
        result.progressSteps.any((s) => s.contains('Microdata / HTML эвристика')),
        isTrue,
      );
      final recipe = result.recipe!;
      expect(recipe.title, 'Крем-суп из тыквы');
      expect(recipe.description, 'Нежный осенний суп-пюре');
      expect(recipe.photoUrl, 'https://example.com/pumpkin.jpg');
      expect(recipe.ingredients.length, 3);
      expect(recipe.ingredients[0].amount, 500);
      expect(recipe.steps.length, 2);
      expect(recipe.steps[0].timerSeconds, 1500);
      expect(recipe.steps[1].timerSeconds, 300);
    });

    test('Tier 2: triggers Gemini AI fallback when Tier 1 fails on unstructured HTML', () async {
      const unstructuredHtml = '''
<!DOCTYPE html>
<html>
<body>
  <article>
    <p>My grandma makes an amazing lemon tart with 200g butter, 3 eggs, and fresh lemon juice. Bake for 25 minutes.</p>
  </article>
</body>
</html>
''';

      final aiRecipeJson = jsonEncode({
        'title': 'Лимонный тарт',
        'description': 'Нежный десерт с яркой кислинкой лимона',
        'prepTimeMinutes': 15,
        'cookTimeMinutes': 25,
        'servings': 6,
        'isPrep': false,
        'ingredients': [
          {'name': 'Сливочное масло', 'amount': 200, 'unit': 'г'},
          {'name': 'Яйцо куриное', 'amount': 3, 'unit': 'шт'},
        ],
        'steps': [
          {'instruction': 'Выпекать основу 25 минут при 180°C', 'timerSeconds': 1500},
        ],
      });

      bool geminiCalled = false;
      final mockClient = MockClient((request) async {
        if (request.url.host == 'generativelanguage.googleapis.com') {
          geminiCalled = true;
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': aiRecipeJson},
                      ],
                    },
                  },
                ],
              }),
            ),
            200,
          );
        }
        return http.Response.bytes(utf8.encode(unstructuredHtml), 200);
      });

      final importer = RecipeImporterService(client: mockClient);
      final result = await importer.importFromUrl(
        url: 'https://unstructured.example.com/tart',
        settings: const AppSettings(
          aiProvider: AiProvider.gemini,
          aiApiKey: 'test-gemini-key',
          aiModel: 'gemini-2.5-flash',
        ),
        translateToRussian: true,
      );

      expect(geminiCalled, isTrue);
      expect(result.isSuccess, isTrue);
      expect(result.usedAiFallback, isTrue);
      expect(result.translatedToRussian, isTrue);
      expect(result.recipe!.title, 'Лимонный тарт');
      expect(result.recipe!.ingredients.length, 2);
      expect(result.recipe!.steps.first.timerSeconds, 1500);
    });

    test('Tier 2: triggers OpenAI translation when English JSON-LD is imported with translateToRussian=true', () async {
      const englishJsonLdHtml = '''
<!DOCTYPE html>
<html lang="en">
<head>
  <script type="application/ld+json">
  {
    "@context": "https://schema.org",
    "@type": "Recipe",
    "name": "Classic Garlic Butter Steak",
    "description": "Juicy pan-seared ribeye",
    "prepTime": "PT10M",
    "cookTime": "PT15M",
    "recipeYield": 2,
    "recipeIngredient": ["400 g beef tenderloin", "2 tbsp butter"],
    "recipeInstructions": ["Sear steak for 4 minutes per side."]
  }
  </script>
</head>
<body></body>
</html>
''';

      final translatedJson = jsonEncode({
        'title': 'Классический стейк в чесночном масле',
        'description': 'Сочный стейк на сковороде',
        'prepTimeMinutes': 10,
        'cookTimeMinutes': 15,
        'servings': 2,
        'ingredients': [
          {'name': 'Говядина вырезка', 'amount': 400, 'unit': 'г'},
          {'name': 'Сливочное масло', 'amount': 2, 'unit': 'ст.л.'},
        ],
        'steps': [
          {'instruction': 'Обжарить стейк по 4 минуты с каждой стороны.', 'timerSeconds': 240},
        ],
      });

      bool openAiCalled = false;
      final mockClient = MockClient((request) async {
        if (request.url.host == 'api.openai.com') {
          openAiCalled = true;
          expect(request.headers['Authorization'], 'Bearer sk-test-key');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {'content': translatedJson},
                  },
                ],
              }),
            ),
            200,
          );
        }
        return http.Response.bytes(utf8.encode(englishJsonLdHtml), 200);
      });

      final importer = RecipeImporterService(client: mockClient);

      // 1) Without AI key or trial credits -> succeeds with English recipe and flags needsAiKeyForTranslation
      final noKeyResult = await importer.importFromUrl(
        url: 'https://en.example.com/steak',
        settings: const AppSettings(freeAiCreditsRemaining: 0),
        translateToRussian: true,
      );
      expect(noKeyResult.isSuccess, isTrue);
      expect(noKeyResult.needsAiKeyForTranslation, isTrue);
      expect(noKeyResult.translatedToRussian, isFalse);
      expect(openAiCalled, isFalse);

      // 2) With OpenAI key -> translates to Russian
      final aiResult = await importer.importFromUrl(
        url: 'https://en.example.com/steak',
        settings: const AppSettings(
          aiProvider: AiProvider.openai,
          aiApiKey: 'sk-test-key',
          aiModel: 'gpt-4o-mini',
        ),
        translateToRussian: true,
      );
      expect(openAiCalled, isTrue);
      expect(aiResult.isSuccess, isTrue);
      expect(aiResult.usedAiFallback, isTrue);
      expect(aiResult.translatedToRussian, isTrue);
      expect(aiResult.recipe!.title, 'Классический стейк в чесночном масле');
      expect(aiResult.recipe!.steps.first.timerSeconds, 240);
    });

    test('importFromRawText parses plain Russian recipe locally without AI key', () async {
      const rawText = '''
Сырники творожные
Ингредиенты:
400 г творога
2 шт яйца
3 ст.л. муки
Приготовление:
1. Смешать творог с яйцами и мукой.
2. Жарить на сковороде 8 минут до золотистой корочки.
''';
      final importer = RecipeImporterService();
      final res = await importer.importFromRawText(
        rawText: rawText,
        settings: const AppSettings(),
      );

      expect(res.isSuccess, isTrue);
      expect(res.usedAiFallback, isFalse);
      expect(res.recipe!.title, 'Сырники творожные');
      expect(res.recipe!.ingredients.length, 3);
      expect(res.recipe!.ingredients[1].amount, 2);
      expect(res.recipe!.ingredients[1].unit, 'шт');
      expect(res.recipe!.steps.length, 2);
      expect(res.recipe!.steps[1].timerSeconds, 480);
    });
  });
}
