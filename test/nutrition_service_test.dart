import 'package:chef_recipe_box/data/nutrition_database.dart';
import 'package:chef_recipe_box/data/seed_data.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/models/nutrition_info.dart';
import 'package:chef_recipe_box/models/recipe.dart';
import 'package:chef_recipe_box/services/nutrition_service.dart';
import 'package:flutter_test/flutter_test.dart';

Recipe _makeRecipe({
  required String id,
  required String title,
  int servings = 2,
  double? targetYieldGrams,
  bool isPrep = false,
  List<Ingredient> ingredients = const [],
  NutritionInfo? manualNutritionOverride,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return Recipe(
    id: id,
    title: title,
    servings: servings,
    targetYieldGrams: targetYieldGrams,
    isPrep: isPrep,
    ingredients: ingredients,
    manualNutritionOverride: manualNutritionOverride,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late NutritionService service;

  setUp(() {
    service = NutritionService();
  });

  group('NutritionService — unit-to-gram conversions', () {
    test('converts standard weight, volume, spoon, piece, and clove units', () {
      expect(service.convertToGrams(250, 'г'), 250);
      expect(service.convertToGrams(1.5, 'кг'), 1500);
      expect(service.convertToGrams(200, 'мл'), 200);
      expect(service.convertToGrams(1.2, 'л'), closeTo(1200, 0.001));
      expect(service.convertToGrams(2, 'ст.л.'), 30);
      expect(service.convertToGrams(3, 'ч.л.'), 15);
      expect(service.convertToGrams(1, 'стакан'), 240);
      expect(service.convertToGrams(2, 'шт'), 160); // default 80g/pc
      expect(service.convertToGrams(3, 'зубчик'), 15); // 5g/clove
      expect(service.convertToGrams(2, 'щепотка'), 2);
      expect(service.convertToGrams(1, 'пучок'), 40);
      expect(service.convertToGrams(1, 'банка'), 400);
      expect(service.convertToGrams(1, 'oz'), closeTo(28.3495, 0.001));
      expect(service.convertToGrams(1, 'lb'), closeTo(453.592, 0.001));
      expect(service.convertToGrams(1, 'по вкусу'), 0);
      expect(service.convertToGrams(0, 'г'), 0);
      expect(service.convertToGrams(-10, 'г'), 0);
    });

    test('uses entry-specific density, spoon weights, and averagePieceGrams', () {
      final oliveOil = service.findEntry('Оливковое масло');
      expect(oliveOil, isNotNull);
      expect(service.convertToGrams(100, 'мл', entry: oliveOil), closeTo(92, 0.01));
      expect(service.convertToGrams(1, 'л', entry: oliveOil), closeTo(920, 0.01));
      expect(service.convertToGrams(2, 'ст.л.', entry: oliveOil), 28);
      expect(service.convertToGrams(2, 'ч.л.', entry: oliveOil), 9);

      final egg = service.findEntry('Яйца');
      expect(egg, isNotNull);
      expect(service.convertToGrams(2, 'шт', entry: egg), 110); // 55g/egg

      final flour = service.findEntry('Мука пшеничная');
      expect(flour, isNotNull);
      expect(service.convertToGrams(1, 'стакан', entry: flour), closeTo(240 * 0.62, 0.01));
      expect(service.convertToGrams(3, 'ст.л.', entry: flour), 36);
      expect(service.convertToGrams(2, 'ч.л.', entry: flour), 8);
    });

    test('uses subRecipeServingGrams when unit is шт/порция', () {
      expect(
        service.convertToGrams(2, 'шт', subRecipeServingGrams: 125),
        250,
      );
      expect(
        service.convertToGrams(1.5, 'порция', subRecipeServingGrams: 200),
        300,
      );
    });
  });

  group('NutritionService — 160+ database matching & normalization', () {
    test('built-in database contains at least 160 products', () {
      expect(NutritionDatabase.entries.length, greaterThanOrEqualTo(160));
    });

    test('matches Russian & English ingredients with normalization', () {
      expect(service.findEntry('Куриное филе (охлаждённое)')?.canonicalName, 'Куриная грудка');
      expect(service.findEntry('chicken breast')?.canonicalName, 'Куриная грудка');
      expect(service.findEntry('Свежий тёртый имбирь'), isNotNull);
      expect(service.findEntry('extra virgin olive oil')?.canonicalName, 'Оливковое масло');
      expect(service.findEntry('Сёмга филе')?.canonicalName, 'Лосось (сёмга)');
      expect(service.findEntry('all-purpose flour')?.canonicalName, 'Мука пшеничная');
      expect(service.findEntry('яйцо')?.canonicalName, 'Яйцо куриное');
    });

    test('normalizeName strips parentheses, noise words, and normalizes ё -> е', () {
      expect(
        NutritionService.normalizeName('Свежий тёртый имбирь (очищенный)'),
        'имбирь',
      );
      expect(
        NutritionService.normalizeName('Fresh chopped organic Garlic'),
        'garlic',
      );
    });

    test('tracks unmatched ingredients and supports custom per-100g entries', () {
      final recipe = _makeRecipe(
        id: 'r_unknown',
        title: 'Тест неизвестных',
        servings: 2,
        ingredients: const [
          Ingredient(id: 'i1', name: 'Куриная грудка', amount: 200, unit: 'г'),
          Ingredient(id: 'i2', name: 'Экзотический экстракт альфа', amount: 100, unit: 'г'),
        ],
      );

      final res1 = service.calculateRecipeNutrition(recipe, {recipe.id: recipe});
      expect(res1.matchedIngredientsCount, 1);
      expect(res1.unmatchedIngredientsCount, 1);
      expect(res1.unmatchedNames, ['Экзотический экстракт альфа']);
      expect(res1.totalRawWeightGrams, 300);

      // Add custom nutrition entry and re-calculate
      service.setCustomEntry(
        'Экзотический экстракт альфа',
        const NutritionInfo(calories: 100, protein: 5, fat: 2, carbs: 15),
      );
      final res2 = service.calculateRecipeNutrition(recipe, {recipe.id: recipe});
      expect(res2.matchedIngredientsCount, 2);
      expect(res2.unmatchedIngredientsCount, 0);
      expect(res2.unmatchedNames, isEmpty);
      expect(res2.total.calories, closeTo(226 + 100, 0.5));
    });
  });

  group('NutritionService — per-100g, per-serving, yield, and overrides', () {
    test('calculates total, per-100g, and per-serving accurately', () {
      // Chicken breast: 113 kcal, 23.6 P, 1.9 F, 0.4 C per 100g
      // Olive oil: 884 kcal, 0 P, 100 F, 0 C per 100g (1 tbsp = 14g)
      final recipe = _makeRecipe(
        id: 'r_math',
        title: 'Курица на масле',
        servings: 2,
        ingredients: const [
          Ingredient(id: 'i1', name: 'Куриная грудка', amount: 200, unit: 'г'),
          Ingredient(id: 'i2', name: 'Оливковое масло', amount: 1, unit: 'ст.л.'),
        ],
      );

      final res = service.calculateRecipeNutrition(recipe, {recipe.id: recipe});
      const expectedTotalKcal = 113 * 2.0 + 884 * 0.14; // 226 + 123.76 = 349.76
      const expectedTotalProt = 23.6 * 2.0; // 47.2
      const expectedTotalFat = 1.9 * 2.0 + 100 * 0.14; // 17.8
      const expectedTotalCarbs = 0.4 * 2.0; // 0.8

      expect(res.totalRawWeightGrams, closeTo(214, 0.01));
      expect(res.effectiveYieldGrams, closeTo(214, 0.01));
      expect(res.total.calories, closeTo(expectedTotalKcal, 0.05));
      expect(res.total.protein, closeTo(expectedTotalProt, 0.05));
      expect(res.total.fat, closeTo(expectedTotalFat, 0.05));
      expect(res.total.carbs, closeTo(expectedTotalCarbs, 0.05));

      expect(res.perServing.calories, closeTo(expectedTotalKcal / 2, 0.05));
      expect(res.per100g.calories, closeTo(expectedTotalKcal * 100 / 214, 0.05));
    });

    test('applies targetYieldGrams (evaporation/shrinkage) to per-100g while preserving total', () {
      final recipe = _makeRecipe(
        id: 'r_yield',
        title: 'Уварка',
        servings: 2,
        targetYieldGrams: 150, // reduced from 200g raw to 150g cooked
        ingredients: const [
          Ingredient(id: 'i1', name: 'Куриная грудка', amount: 200, unit: 'г'),
        ],
      );

      final res = service.calculateRecipeNutrition(recipe, {recipe.id: recipe});
      expect(res.totalRawWeightGrams, 200);
      expect(res.effectiveYieldGrams, 150);
      expect(res.total.calories, closeTo(226, 0.05));
      // Concentrated into 150g -> per100g = 226 / 1.5 = 150.67
      expect(res.per100g.calories, closeTo(226 * 100 / 150, 0.05));
      expect(res.perServing.calories, closeTo(113, 0.05));
    });

    test('respects ingredient-level nutritionPer100gOverride and recipe manualNutritionOverride', () {
      final withIngOverride = _makeRecipe(
        id: 'r_ing_ov',
        title: 'Свои данные продукта',
        servings: 1,
        ingredients: const [
          Ingredient(
            id: 'i1',
            name: 'Авторский крем',
            amount: 200,
            unit: 'г',
            nutritionPer100gOverride:
                NutritionInfo(calories: 250, protein: 4, fat: 15, carbs: 25),
          ),
        ],
      );
      final resIng = service.calculateRecipeNutrition(
        withIngOverride,
        {withIngOverride.id: withIngOverride},
      );
      expect(resIng.matchedIngredientsCount, 1);
      expect(resIng.total.calories, closeTo(500, 0.01));
      expect(resIng.per100g.calories, closeTo(250, 0.01));

      final withManualOverride = _makeRecipe(
        id: 'r_man_ov',
        title: 'Ручной БЖУ',
        servings: 4,
        targetYieldGrams: 400,
        ingredients: const [
          Ingredient(id: 'i1', name: 'Куриная грудка', amount: 500, unit: 'г'),
        ],
        manualNutritionOverride:
            const NutritionInfo(calories: 300, protein: 20, fat: 10, carbs: 30),
      );
      final resMan = service.calculateRecipeNutrition(
        withManualOverride,
        {withManualOverride.id: withManualOverride},
      );
      expect(resMan.isManualOverride, isTrue);
      expect(resMan.per100g.calories, 300);
      expect(resMan.total.calories, closeTo(1200, 0.01)); // 300 * 400 / 100
      expect(resMan.perServing.calories, closeTo(300, 0.01)); // 1200 / 4
    });
  });

  group('NutritionService — recursive sub-recipes (ЗАГОТОВКИ) & cycle protection', () {
    test('recursively computes Баклажан мисо using Соус Мисо-глазурь from seed data', () {
      final seeded = ChefSeedData.buildSeedRecipes();
      final byId = {for (final r in seeded) r.id: r};

      final misoGlaze = byId['prep_miso_glaze']!;
      final eggplant = byId['recipe_miso_eggplant']!;

      final glazeNut = service.calculateRecipeNutrition(misoGlaze, byId);
      expect(glazeNut.hasCircularSubRecipe, isFalse);
      expect(glazeNut.unmatchedIngredientsCount, 0);
      expect(glazeNut.effectiveYieldGrams, 260);
      expect(glazeNut.per100g.calories, greaterThan(100));

      final eggplantNut = service.calculateRecipeNutrition(eggplant, byId);
      expect(eggplantNut.hasCircularSubRecipe, isFalse);
      expect(eggplantNut.unmatchedIngredientsCount, 0);
      expect(eggplantNut.matchedIngredientsCount, eggplant.ingredients.length);
      expect(eggplantNut.effectiveYieldGrams, 540);

      // Verify the 110g of Соус Мисо-глазурь contributed glazeNut.per100g * 1.1
      final eggplantWithoutGlaze = eggplant.copyWith(
        ingredients: eggplant.ingredients
            .where((i) => i.subRecipeId != 'prep_miso_glaze')
            .toList(),
      );
      final withoutGlazeNut = service.calculateRecipeNutrition(eggplantWithoutGlaze, byId);
      final glazeContribution = glazeNut.per100g.scale(110 / 100.0);

      expect(
        eggplantNut.total.calories,
        closeTo(withoutGlazeNut.total.calories + glazeContribution.calories, 0.1),
      );
      expect(
        eggplantNut.total.protein,
        closeTo(withoutGlazeNut.total.protein + glazeContribution.protein, 0.1),
      );
    });

    test('protects against circular sub-recipe references A -> B -> A without stack overflow', () {
      final recipeA = _makeRecipe(
        id: 'prep_a',
        title: 'Заготовка A',
        servings: 2,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'a1', name: 'Сахар', amount: 100, unit: 'г'),
          Ingredient(
            id: 'a2',
            name: 'Заготовка B',
            amount: 50,
            unit: 'г',
            subRecipeId: 'prep_b',
          ),
        ],
      );
      final recipeB = _makeRecipe(
        id: 'prep_b',
        title: 'Заготовка B',
        servings: 2,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'b1', name: 'Мука пшеничная', amount: 100, unit: 'г'),
          Ingredient(
            id: 'b2',
            name: 'Заготовка A',
            amount: 50,
            unit: 'г',
            subRecipeId: 'prep_a',
          ),
        ],
      );

      final byId = {'prep_a': recipeA, 'prep_b': recipeB};
      final result = service.calculateRecipeNutrition(recipeA, byId);

      expect(result.hasCircularSubRecipe, isTrue);
      // Sugar (100g) + 50g of B (whose effective yield without cyclic A is 100g flour -> 364 kcal/100g -> 182 kcal)
      expect(result.total.calories, greaterThan(300));
      expect(result.per100g.calories.isFinite, isTrue);
    });

    test('protects against direct self-referencing sub-recipe A -> A', () {
      final selfRef = _makeRecipe(
        id: 'prep_self',
        title: 'Самоссылка',
        servings: 1,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 's1', name: 'Сахар', amount: 100, unit: 'г'),
          Ingredient(
            id: 's2',
            name: 'Самоссылка',
            amount: 50,
            unit: 'г',
            subRecipeId: 'prep_self',
          ),
        ],
      );

      final result = service.calculateRecipeNutrition(selfRef, {'prep_self': selfRef});
      expect(result.hasCircularSubRecipe, isTrue);
      expect(result.totalRawWeightGrams, 100);
      expect(result.total.calories, greaterThan(350));
    });
  });
}
