import '../models/chef_note.dart';
import '../models/ingredient.dart';
import '../models/meal_plan_entry.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import '../models/shopping_item.dart';

/// English starter dataset for ChefBook (mirrors RU seed IDs 1:1 so switching
/// language during onboarding or on non-RU devices swaps seed data seamlessly).
abstract final class ChefSeedDataEn {
  static List<Recipe> buildSeedRecipes() {
    final now = DateTime.utc(2024, 1, 1);
    return [
      // 0. Signature Dessert: Zucchini Brownies (Gluten-Free) with real photo
      Recipe(
        id: 'recipe_zucchini_brownies',
        title: 'Zucchini Brownies (Gluten-Free)',
        description:
            'Rich, fudgy gluten-free chocolate brownies with grated zucchini — nobody will ever guess the secret ingredient! Serve warm with a scoop of vanilla ice cream and fresh berries.',
        categoryIds: const ['cat_desserts', 'cat_bakery'],
        tagIds: const ['tag_gf', 'tag_pastry', 'tag_chef'],
        photoUrl: 'asset:assets/images/zucchini_brownies.jpg',
        placeholderColorIndex: 3,
        prepTimeMinutes: 10,
        cookTimeMinutes: 30,
        servings: 20,
        isFavorite: true,
        ingredients: const [
          Ingredient(id: 'zb_1', name: 'Granulated sugar', amount: 450, unit: 'g'),
          Ingredient(
            id: 'zb_2',
            name: 'Avocado, canola, or vegetable oil',
            amount: 200,
            unit: 'ml',
          ),
          Ingredient(id: 'zb_3', name: 'Gluten-free flour', amount: 450, unit: 'g'),
          Ingredient(id: 'zb_4', name: 'Unsweetened cocoa powder', amount: 50, unit: 'g'),
          Ingredient(
            id: 'zb_5',
            name: 'Zucchini',
            amount: 600,
            unit: 'g',
            note: 'finely grated, do not squeeze',
          ),
          Ingredient(id: 'zb_6', name: 'Vanilla extract', amount: 20, unit: 'g'),
          Ingredient(id: 'zb_7', name: 'Salt', amount: 5, unit: 'g'),
          Ingredient(id: 'zb_8', name: 'Baking soda', amount: 10, unit: 'g'),
          Ingredient(
            id: 'zb_9',
            name: 'Semi-sweet chocolate chips',
            amount: 200,
            unit: 'g',
            note: 'chopped / divided',
          ),
        ],
        steps: const [
          RecipeStep(
            id: 'zbs_1',
            order: 1,
            instruction:
                'In a stand mixer, mix sugar, oil, and gluten-free flour until it resembles wet sand (it will look dry — that is normal). On low speed, add cocoa powder, grated zucchini, vanilla extract, salt, and baking soda. Mix until smooth and moist, then fold in most of the chocolate chips.',
            timerSeconds: 600,
          ),
          RecipeStep(
            id: 'zbs_2',
            order: 2,
            instruction:
                'Preheat oven to 175°C (350°F). Grease a 26×33 cm (10×13 in) baking pan with cooking spray or line it with parchment paper.',
          ),
          RecipeStep(
            id: 'zbs_3',
            order: 3,
            instruction:
                'Spread the brownie batter evenly in the prepared pan and scatter the remaining chocolate chips on top. Bake for 28–32 minutes until set and a toothpick comes out clean.',
            timerSeconds: 1800,
          ),
          RecipeStep(
            id: 'zbs_4',
            order: 4,
            instruction:
                'Cool completely on a wire rack, then slice into neat squares.',
          ),
          RecipeStep(
            id: 'zbs_5',
            order: 5,
            instruction:
                'Serve with vanilla ice cream, fresh berries, and crushed pistachios.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(hours: 2)),
        viewCount: 15,
      ),

      // 1. PREP: Miso Glaze Sauce
      Recipe(
        id: 'prep_miso_glaze',
        title: 'Miso Glaze Sauce',
        description:
            'Classic Japanese Dengaku glaze made with white shiro miso, mirin, and toasted sesame oil. Keeps refrigerated for up to 14 days in an airtight container.',
        categoryIds: const ['cat_prep', 'cat_sauces'],
        tagIds: const ['tag_asia', 'tag_vegan', 'tag_fast'],
        photoUrl: 'label:bottle:D9542A',
        placeholderColorIndex: 4,
        prepTimeMinutes: 5,
        cookTimeMinutes: 8,
        servings: 6,
        targetYieldGrams: 260,
        isFavorite: true,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'mg_1', name: 'Miso paste', amount: 120, unit: 'g', note: 'white shiro miso'),
          Ingredient(id: 'mg_2', name: 'Mirin', amount: 60, unit: 'ml'),
          Ingredient(id: 'mg_3', name: 'Dry white wine', amount: 40, unit: 'ml', note: 'or sake'),
          Ingredient(id: 'mg_4', name: 'Sugar', amount: 35, unit: 'g', note: 'cane sugar'),
          Ingredient(id: 'mg_5', name: 'Sesame oil', amount: 15, unit: 'ml'),
          Ingredient(id: 'mg_6', name: 'Fresh ginger', amount: 10, unit: 'g', note: 'grated'),
        ],
        steps: const [
          RecipeStep(
            id: 'mgs_1',
            order: 1,
            instruction:
                'Combine mirin and sake (or white wine) in a saucepan, bring to a boil, and cook off the alcohol for 2 minutes.',
            timerSeconds: 120,
          ),
          RecipeStep(
            id: 'mgs_2',
            order: 2,
            instruction:
                'Reduce heat to low and whisk in miso paste, sugar, and grated ginger until glossy. Simmer gently for 5 minutes without boiling hard.',
            timerSeconds: 300,
          ),
          RecipeStep(
            id: 'mgs_3',
            order: 3,
            instruction:
                'Remove from heat, stir in toasted sesame oil, cool, and label with prep date.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 14)),
        updatedAt: now.subtract(const Duration(days: 2)),
        viewCount: 12,
      ),

      // 2. PREP: Cheesecake Sauce
      Recipe(
        id: 'prep_cheesecake_sauce',
        title: 'Cheesecake Sauce',
        description:
            'Silky restaurant dessert cream sauce for chocolate cakes, waffles, and fruit tarts.',
        categoryIds: const ['cat_prep', 'cat_sauces', 'cat_desserts'],
        tagIds: const ['tag_pastry', 'tag_fast'],
        photoUrl: 'label:jar:F59E0B',
        placeholderColorIndex: 3,
        prepTimeMinutes: 10,
        cookTimeMinutes: 0,
        servings: 8,
        targetYieldGrams: 420,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'cs_1', name: 'Cream cheese', amount: 200, unit: 'g', note: 'room temp'),
          Ingredient(id: 'cs_2', name: 'Heavy cream 33%', amount: 150, unit: 'ml'),
          Ingredient(id: 'cs_3', name: 'Condensed milk', amount: 60, unit: 'g'),
          Ingredient(id: 'cs_4', name: 'Vanilla extract', amount: 5, unit: 'g'),
          Ingredient(id: 'cs_5', name: 'Lemon', amount: 15, unit: 'g', note: 'fresh juice & zest'),
        ],
        steps: const [
          RecipeStep(
            id: 'css_1',
            order: 1,
            instruction:
                'Beat softened cream cheese with condensed milk until completely smooth.',
          ),
          RecipeStep(
            id: 'css_2',
            order: 2,
            instruction:
                'Stream in cold heavy cream while whisking to a glossy, ribbon-like emulsion.',
          ),
          RecipeStep(
            id: 'css_3',
            order: 3,
            instruction:
                'Fold in vanilla extract and lemon juice/zest. Transfer to a squeeze bottle and chill.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 12)),
        updatedAt: now.subtract(const Duration(days: 3)),
        viewCount: 7,
      ),

      // 3. PREP: Spicy Crab Sauce
      Recipe(
        id: 'prep_crab_sauce',
        title: 'Spicy Crab Sauce',
        description:
            'Creamy umami-spicy crab topping for baked rolls, crispy rice, and warm seafood appetizers.',
        categoryIds: const ['cat_prep', 'cat_sauces'],
        tagIds: const ['tag_asia', 'tag_spicy', 'tag_chef'],
        photoUrl: 'label:sauce:E11D48',
        placeholderColorIndex: 0,
        prepTimeMinutes: 10,
        cookTimeMinutes: 0,
        servings: 6,
        targetYieldGrams: 340,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'cr_1', name: 'Crab meat', amount: 140, unit: 'g', note: 'shredded'),
          Ingredient(id: 'cr_2', name: 'Mayonnaise', amount: 120, unit: 'g', note: 'Kewpie preferred'),
          Ingredient(id: 'cr_3', name: 'Cream cheese', amount: 45, unit: 'g'),
          Ingredient(id: 'cr_4', name: 'Sriracha sauce', amount: 15, unit: 'g'),
          Ingredient(id: 'cr_5', name: 'Tobiko caviar', amount: 20, unit: 'g', note: 'orange'),
          Ingredient(id: 'cr_6', name: 'Lime', amount: 10, unit: 'g', note: 'juice'),
        ],
        steps: const [
          RecipeStep(
            id: 'crs_1',
            order: 1,
            instruction:
                'Blot shredded crab meat dry on paper towels and check carefully for shells.',
          ),
          RecipeStep(
            id: 'crs_2',
            order: 2,
            instruction:
                'Whisk mayonnaise, cream cheese, Sriracha, and lime juice until smooth.',
          ),
          RecipeStep(
            id: 'crs_3',
            order: 3,
            instruction:
                'Gently fold in crab meat and tobiko. Store chilled at 2–4°C for up to 48 hours.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 11)),
        updatedAt: now.subtract(const Duration(days: 4)),
        viewCount: 5,
      ),

      // 4. MAIN: Caramelized Miso Eggplant (uses nested prep_miso_glaze)
      Recipe(
        id: 'recipe_miso_eggplant',
        title: 'Caramelized Miso Eggplant',
        description:
            'Roasted eggplant halves with a lacquered sweet-savory miso crust, toasted sesame, and scallions. Demonstrates nested PREP scaling and nutrition.',
        categoryIds: const ['cat_mains', 'cat_appetizers'],
        tagIds: const ['tag_asia', 'tag_vegan', 'tag_chef'],
        placeholderColorIndex: 1,
        prepTimeMinutes: 10,
        cookTimeMinutes: 25,
        servings: 2,
        isFavorite: true,
        ingredients: const [
          Ingredient(
            id: 'me_1',
            name: 'Eggplant',
            amount: 460,
            unit: 'g',
            note: '2 medium firm eggplants',
            coldLossPercent: 8,
            hotLossPercent: 20,
          ),
          Ingredient(
            id: 'me_2',
            name: 'Miso Glaze Sauce',
            amount: 90,
            unit: 'g',
            subRecipeId: 'prep_miso_glaze',
          ),
          Ingredient(id: 'me_3', name: 'Sesame oil', amount: 25, unit: 'ml'),
          Ingredient(id: 'me_4', name: 'Sesame seeds', amount: 8, unit: 'g', note: 'white & black'),
          Ingredient(id: 'me_5', name: 'Green onion', amount: 15, unit: 'g', note: 'thinly sliced'),
        ],
        steps: const [
          RecipeStep(
            id: 'mes_1',
            order: 1,
            instruction:
                'Halve eggplants lengthwise and score the flesh in a deep diamond pattern without piercing the skin.',
          ),
          RecipeStep(
            id: 'mes_2',
            order: 2,
            instruction:
                'Brush with sesame oil and roast cut-side up at 200°C (400°F) for 18 minutes until tender.',
            timerSeconds: 1080,
          ),
          RecipeStep(
            id: 'mes_3',
            order: 3,
            instruction:
                'Coat generously with Miso Glaze Sauce and broil for 5–6 minutes until bubbling and caramelized.',
            timerSeconds: 330,
          ),
          RecipeStep(
            id: 'mes_4',
            order: 4,
            instruction:
                'Finish with toasted sesame seeds and sliced green onion. Serve immediately.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 1)),
        viewCount: 18,
      ),

      // 5. DESSERT: Crazy Chocolate Cake (Eggless)
      Recipe(
        id: 'recipe_crazy_cake',
        title: 'Crazy Chocolate Cake (Eggless)',
        description:
            'Moist, tender vegan chocolate sponge made without eggs or butter — pairs wonderfully with warm Cheesecake Sauce.',
        categoryIds: const ['cat_desserts', 'cat_bakery'],
        tagIds: const ['tag_pastry', 'tag_vegan'],
        placeholderColorIndex: 3,
        prepTimeMinutes: 10,
        cookTimeMinutes: 35,
        servings: 8,
        ingredients: const [
          Ingredient(id: 'cc_1', name: 'All-purpose flour', amount: 220, unit: 'g'),
          Ingredient(id: 'cc_2', name: 'Sugar', amount: 180, unit: 'g'),
          Ingredient(id: 'cc_3', name: 'Cocoa powder', amount: 45, unit: 'g'),
          Ingredient(id: 'cc_4', name: 'Baking soda', amount: 6, unit: 'g'),
          Ingredient(id: 'cc_5', name: 'Salt', amount: 3, unit: 'g'),
          Ingredient(id: 'cc_6', name: 'Vegetable oil', amount: 80, unit: 'ml'),
          Ingredient(id: 'cc_7', name: 'Apple cider vinegar', amount: 15, unit: 'ml'),
          Ingredient(id: 'cc_8', name: 'Water', amount: 240, unit: 'ml', note: 'or brewed coffee'),
          Ingredient(
            id: 'cc_9',
            name: 'Cheesecake Sauce',
            amount: 120,
            unit: 'g',
            subRecipeId: 'prep_cheesecake_sauce',
            note: 'for serving',
          ),
        ],
        steps: const [
          RecipeStep(
            id: 'ccs_1',
            order: 1,
            instruction:
                'Sift flour, sugar, cocoa, baking soda, and salt into a mixing bowl.',
          ),
          RecipeStep(
            id: 'ccs_2',
            order: 2,
            instruction:
                'Pour in water (or coffee), oil, and vinegar. Whisk quickly until smooth and lump-free.',
          ),
          RecipeStep(
            id: 'ccs_3',
            order: 3,
            instruction:
                'Bake in a lined 20 cm (8 in) pan at 180°C (355°F) for 35 minutes until a toothpick comes out clean.',
            timerSeconds: 2100,
          ),
          RecipeStep(
            id: 'ccs_4',
            order: 4,
            instruction:
                'Cool, slice, and drizzle generously with Cheesecake Sauce.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 9)),
        updatedAt: now.subtract(const Duration(days: 2)),
        viewCount: 9,
      ),

      // 6. MAIN: Sous-Vide Salmon with Cauliflower Puree
      Recipe(
        id: 'recipe_salmon_sousvide',
        title: 'Sous-Vide Salmon & Cauliflower Puree',
        description:
            'Silky 50°C sous-vide salmon fillet with buttery cauliflower puree and crispy skin.',
        categoryIds: const ['cat_mains'],
        tagIds: const ['tag_sousvide', 'tag_chef', 'tag_gf'],
        placeholderColorIndex: 5,
        prepTimeMinutes: 15,
        cookTimeMinutes: 40,
        servings: 2,
        isFavorite: true,
        ingredients: const [
          Ingredient(
            id: 'ss_1',
            name: 'Salmon fillet',
            amount: 340,
            unit: 'g',
            hotLossPercent: 7,
          ),
          Ingredient(id: 'ss_2', name: 'Cauliflower', amount: 400, unit: 'g', coldLossPercent: 18),
          Ingredient(id: 'ss_3', name: 'Butter', amount: 45, unit: 'g'),
          Ingredient(id: 'ss_4', name: 'Heavy cream 33%', amount: 80, unit: 'ml'),
          Ingredient(id: 'ss_5', name: 'Olive oil', amount: 15, unit: 'ml'),
          Ingredient(id: 'ss_6', name: 'Lemon', amount: 20, unit: 'g', note: 'zest & juice'),
          Ingredient(id: 'ss_7', name: 'Salt', amount: 6, unit: 'g'),
        ],
        steps: const [
          RecipeStep(
            id: 'sss_1',
            order: 1,
            instruction:
                'Season salmon with salt and olive oil, vacuum-seal, and cook sous-vide at 50°C (122°F) for 35 minutes.',
            timerSeconds: 2100,
          ),
          RecipeStep(
            id: 'sss_2',
            order: 2,
            instruction:
                'Simmer cauliflower florets in salted water until very tender (about 12 minutes), then drain thoroughly.',
            timerSeconds: 720,
          ),
          RecipeStep(
            id: 'sss_3',
            order: 3,
            instruction:
                'Blend hot cauliflower with cold butter and warm cream until velvety smooth; adjust seasoning.',
          ),
          RecipeStep(
            id: 'sss_4',
            order: 4,
            instruction:
                'Sear salmon skin-side down for 45 seconds in a hot skillet and plate over warm puree.',
            timerSeconds: 45,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 7)),
        updatedAt: now.subtract(const Duration(days: 2)),
        viewCount: 11,
      ),

      // 7. SOUP: Tom Yum with Tiger Prawns
      Recipe(
        id: 'recipe_tom_yum',
        title: 'Tom Yum with Tiger Prawns',
        description:
            'Aromatic hot-and-sour Thai soup with lemongrass, galangal, coconut milk, shiitake mushrooms, and juicy tiger prawns.',
        categoryIds: const ['cat_soups'],
        tagIds: const ['tag_asia', 'tag_spicy', 'tag_gf'],
        placeholderColorIndex: 0,
        prepTimeMinutes: 15,
        cookTimeMinutes: 20,
        servings: 4,
        isFavorite: true,
        ingredients: const [
          Ingredient(id: 'ty_1', name: 'Tiger prawns', amount: 320, unit: 'g', coldLossPercent: 25),
          Ingredient(id: 'ty_2', name: 'Chicken stock', amount: 900, unit: 'ml'),
          Ingredient(id: 'ty_3', name: 'Coconut milk', amount: 250, unit: 'ml'),
          Ingredient(id: 'ty_4', name: 'Tom Yum paste', amount: 45, unit: 'g'),
          Ingredient(id: 'ty_5', name: 'Shiitake mushrooms', amount: 150, unit: 'g'),
          Ingredient(id: 'ty_6', name: 'Cherry tomatoes', amount: 140, unit: 'g'),
          Ingredient(id: 'ty_7', name: 'Lemongrass', amount: 30, unit: 'g', note: 'bruised stalks'),
          Ingredient(id: 'ty_8', name: 'Fish sauce', amount: 25, unit: 'ml'),
          Ingredient(id: 'ty_9', name: 'Lime', amount: 40, unit: 'g', note: 'fresh juice'),
          Ingredient(id: 'ty_10', name: 'Fresh cilantro', amount: 15, unit: 'g'),
        ],
        steps: const [
          RecipeStep(
            id: 'tys_1',
            order: 1,
            instruction:
                'Simmer chicken stock with bruised lemongrass and Tom Yum paste for 8 minutes to infuse.',
            timerSeconds: 480,
          ),
          RecipeStep(
            id: 'tys_2',
            order: 2,
            instruction:
                'Add sliced mushrooms and halved cherry tomatoes; simmer for 4 minutes.',
            timerSeconds: 240,
          ),
          RecipeStep(
            id: 'tys_3',
            order: 3,
            instruction:
                'Pour in coconut milk and fish sauce, add prawns, and poach gently for 2–3 minutes until just opaque.',
            timerSeconds: 150,
          ),
          RecipeStep(
            id: 'tys_4',
            order: 4,
            instruction:
                'Turn off heat, stir in fresh lime juice, and top with cilantro. Serve with steamed jasmine rice.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 6)),
        updatedAt: now.subtract(const Duration(days: 1)),
        viewCount: 14,
      ),

      // 8. APPETIZER: Beef Tartare with Truffle Aioli
      Recipe(
        id: 'recipe_beef_tartare',
        title: 'Beef Tartare with Truffle Oil',
        description:
            'Hand-cut prime beef tenderloin tartare with shallots, capers, Dijon mustard, truffle oil, and toasted brioche.',
        categoryIds: const ['cat_appetizers'],
        tagIds: const ['tag_chef', 'tag_fast'],
        placeholderColorIndex: 2,
        prepTimeMinutes: 15,
        cookTimeMinutes: 3,
        servings: 2,
        ingredients: const [
          Ingredient(id: 'bt_1', name: 'Beef tenderloin', amount: 220, unit: 'g', note: 'chilled, trimmed'),
          Ingredient(id: 'bt_2', name: 'Shallot', amount: 25, unit: 'g', note: 'brunoise'),
          Ingredient(id: 'bt_3', name: 'Cornichons', amount: 25, unit: 'g', note: 'finely diced'),
          Ingredient(id: 'bt_4', name: 'Capers', amount: 12, unit: 'g'),
          Ingredient(id: 'bt_5', name: 'Egg yolk', amount: 2, unit: 'pcs', note: 'quail or chicken'),
          Ingredient(id: 'bt_6', name: 'Worcestershire sauce', amount: 10, unit: 'ml'),
          Ingredient(id: 'bt_7', name: 'Dijon mustard', amount: 10, unit: 'g'),
          Ingredient(id: 'bt_8', name: 'Truffle oil', amount: 10, unit: 'ml'),
          Ingredient(id: 'bt_9', name: 'Olive oil', amount: 15, unit: 'ml'),
          Ingredient(id: 'bt_10', name: 'Brioche bread', amount: 60, unit: 'g', note: '2 slices for toasting'),
        ],
        steps: const [
          RecipeStep(
            id: 'bts_1',
            order: 1,
            instruction:
                'Chill a mixing bowl over ice. Hand-dice beef tenderloin into neat 4 mm cubes with a sharp knife (never grind!).',
          ),
          RecipeStep(
            id: 'bts_2',
            order: 2,
            instruction:
                'Fold in finely diced shallot, cornichons, capers, Dijon, Worcestershire, olive oil, and truffle oil.',
          ),
          RecipeStep(
            id: 'bts_3',
            order: 3,
            instruction:
                'Toast brioche slices in a dry pan for 1.5 minutes per side until golden.',
            timerSeconds: 180,
          ),
          RecipeStep(
            id: 'bts_4',
            order: 4,
            instruction:
                'Plate using a ring mold on chilled plates, top with egg yolk, and serve with warm brioche.',
            tip: 'Season with salt right before plating to keep the beef ruby red.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now.subtract(const Duration(days: 1)),
        viewCount: 6,
      ),
    ];
  }

  static List<ChefNote> buildSeedNotes() {
    final now = DateTime.utc(2024, 1, 1);
    return [
      ChefNote(
        id: 'note_steaks_temp',
        title: 'Steak Internal Temperatures',
        content:
            '• Blue Rare: 46–48°C / 115–118°F (rest 5 min)\n'
            '• Rare: 50–52°C / 122–126°F\n'
            '• Medium Rare: 54–56°C / 129–133°F (ideal for Ribeye & Tenderloin)\n'
            '• Medium: 58–61°C / 136–142°F\n'
            '• Medium Well: 64–67°C / 147–153°F\n\n'
            'Pull off the grill 2–3°C (5°F) below target — carryover heat finishes it during resting.',
        tag: 'Temperatures',
        isPinned: true,
        colorIndex: 0,
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
      ChefNote(
        id: 'note_shrinkage',
        title: 'Cooking Loss & Yield Ratios (Preps)',
        content:
            '• Beef pan-sear: -28% .. -32%\n'
            '• Chicken breast sous-vide: -10% .. -12%\n'
            '• Salmon sous-vide 50°C: -6% .. -8%\n'
            '• Roasted eggplant: -20%\n'
            '• Jasmine rice yield: +180% (1:1.5 water)\n'
            '• Pasta al dente: +120%',
        tag: 'Ratios',
        isPinned: true,
        colorIndex: 2,
        createdAt: now.subtract(const Duration(days: 8)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
      ChefNote(
        id: 'note_menu_ideas',
        title: 'Seasonal Special Menu Ideas',
        content:
            '1. Beef tartare + crispy sunchoke chips\n'
            '2. Caramelized miso eggplant with whipped yogurt\n'
            '3. Duck breast with parsnip puree & cherry demi-glace\n'
            '4. Gluten-free Zucchini Brownies with vanilla ice cream & pistachios',
        tag: 'Menu Ideas',
        isPinned: false,
        colorIndex: 3,
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  static List<MealPlanEntry> buildSeedMealPlan() {
    final today = DateTime.now();
    final d0 = DateTime(today.year, today.month, today.day);
    final d1 = d0.add(const Duration(days: 1));
    return [
      MealPlanEntry(
        id: 'mp_seed_1',
        date: d0,
        mealType: MealType.lunch,
        recipeId: 'recipe_tom_yum',
        servings: 4,
        note: 'Serve with steamed jasmine rice',
      ),
      MealPlanEntry(
        id: 'mp_seed_2',
        date: d0,
        mealType: MealType.dinner,
        recipeId: 'recipe_miso_eggplant',
        servings: 2,
        note: 'Check Miso Glaze stock',
      ),
      MealPlanEntry(
        id: 'mp_seed_3',
        date: d0,
        mealType: MealType.prep,
        recipeId: 'prep_miso_glaze',
        servings: 6,
        note: 'Batch for 3 shifts',
      ),
      MealPlanEntry(
        id: 'mp_seed_4',
        date: d1,
        mealType: MealType.dinner,
        recipeId: 'recipe_salmon_sousvide',
        servings: 2,
        note: 'Preheat sous-vide bath to 50°C',
      ),
    ];
  }

  static List<ShoppingItem> buildSeedShoppingItems() => const [
        ShoppingItem(
          id: 'shop_seed_1',
          name: 'Eggplant',
          amount: 500,
          unit: 'g',
          category: 'Produce',
          recipeId: 'recipe_miso_eggplant',
          recipeTitle: 'Caramelized Miso Eggplant',
        ),
        ShoppingItem(
          id: 'shop_seed_2',
          name: 'Tiger prawns',
          amount: 320,
          unit: 'g',
          category: 'Meat & Fish',
          recipeId: 'recipe_tom_yum',
          recipeTitle: 'Tom Yum with Tiger Prawns',
        ),
        ShoppingItem(
          id: 'shop_seed_3',
          name: 'Coconut milk',
          amount: 250,
          unit: 'ml',
          category: 'Pantry & Sauces',
          recipeId: 'recipe_tom_yum',
          recipeTitle: 'Tom Yum with Tiger Prawns',
        ),
      ];
}
