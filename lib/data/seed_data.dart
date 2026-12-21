import '../models/backup_payload.dart';
import '../models/category.dart';
import '../models/chef_note.dart';
import '../models/ingredient.dart';
import '../models/meal_plan_entry.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';
import '../models/recipe_tag.dart';
import '../models/shopping_item.dart';
import 'seed_data_en.dart';

/// Стартовые данные ChefBook (категории, теги, 9 техкарт включая фирменный Zucchini Brownies и 3 ЗАГОТОВКИ, заметки и календарь)
abstract final class ChefSeedData {
  /// Фиксированная дата для стартовых демо-данных, чтобы более новые удаления (tombstones)
  /// из облачного бэкапа гарантированно побеждали при первой синхронизации.
  static final DateTime seedEpoch = DateTime.utc(2024, 1, 1);

  static const Set<String> seedRecipeIds = {
    'recipe_zucchini_brownies',
    'prep_miso_glaze',
    'prep_cheesecake_sauce',
    'prep_crab_sauce',
    'recipe_miso_eggplant',
    'recipe_crazy_cake',
    'recipe_salmon_sousvide',
    'recipe_tom_yum',
    'recipe_beef_tartare',
  };

  static const Set<String> seedNoteIds = {
    'note_steaks_temp',
    'note_shrinkage',
    'note_menu_ideas',
  };

  static bool isUntouchedSeedPayload(ChefBookBackupPayload payload) {
    final hasDeletions = payload.deletedIds.values.any((m) => m.isNotEmpty);
    if (hasDeletions || payload.recipes.isEmpty) return false;
    final allRecipesAreUntouchedSeeds = payload.recipes.every(
      (r) => seedRecipeIds.contains(r.id) && r.updatedAt.year <= 2024,
    );
    final allNotesAreUntouchedSeeds = payload.notes.every(
      (n) => seedNoteIds.contains(n.id) && n.updatedAt.year <= 2024,
    );
    return allRecipesAreUntouchedSeeds && allNotesAreUntouchedSeeds;
  }

  static const List<Category> categories = [
    Category(
      id: 'cat_prep',
      name: 'ЗАГОТОВКИ',
      iconName: 'layers',
      colorValue: 0xFF2DD4BF,
      isSystem: true,
    ),
    Category(
      id: 'cat_mains',
      name: 'Горячее',
      iconName: 'dinner_dining',
      colorValue: 0xFFF06A3E,
      isSystem: true,
    ),
    Category(
      id: 'cat_appetizers',
      name: 'Закуски',
      iconName: 'tapas',
      colorValue: 0xFF34D399,
      isSystem: true,
    ),
    Category(
      id: 'cat_soups',
      name: 'Супы',
      iconName: 'soup_kitchen',
      colorValue: 0xFFFBBF24,
      isSystem: true,
    ),
    Category(
      id: 'cat_sauces',
      name: 'Соусы',
      iconName: 'blender',
      colorValue: 0xFF38BDF8,
      isSystem: true,
    ),
    Category(
      id: 'cat_desserts',
      name: 'Десерты',
      iconName: 'cake',
      colorValue: 0xFFFB7185,
      isSystem: true,
    ),
    Category(
      id: 'cat_bakery',
      name: 'Выпечка',
      iconName: 'bakery_dining',
      colorValue: 0xFFB06AB3,
      isSystem: true,
    ),
    Category(
      id: 'cat_breakfast',
      name: 'Завтраки',
      iconName: 'free_breakfast',
      colorValue: 0xFF6E85B7,
      isSystem: true,
    ),
  ];

  static const List<RecipeTag> tags = [
    RecipeTag(id: 'tag_asia', name: 'Азия', colorValue: 0xFFF06A3E),
    RecipeTag(id: 'tag_fast', name: 'Быстро', colorValue: 0xFF34D399),
    RecipeTag(id: 'tag_chef', name: 'Шеф-меню', colorValue: 0xFFFBBF24),
    RecipeTag(id: 'tag_vegan', name: 'Веган', colorValue: 0xFF2DD4BF),
    RecipeTag(id: 'tag_spicy', name: 'Острое', colorValue: 0xFFFB7185),
    RecipeTag(id: 'tag_sousvide', name: 'Су-вид', colorValue: 0xFF38BDF8),
    RecipeTag(id: 'tag_pastry', name: 'Кондитерка', colorValue: 0xFFB06AB3),
    RecipeTag(id: 'tag_gf', name: 'Без глютена', colorValue: 0xFF818CF8),
  ];

  static List<Recipe> buildSeedRecipes({String localeCode = 'ru'}) {
    if (localeCode.toLowerCase() == 'en') {
      return ChefSeedDataEn.buildSeedRecipes();
    }
    final now = seedEpoch;
    return [
      // 0. Фирменный десерт: Zucchini Brownies (без глютена) с реальным фото автора
      Recipe(
        id: 'recipe_zucchini_brownies',
        title: 'Zucchini Brownies (без глютена)',
        description:
            'Насыщенные, влажные шоколадные брауни с тёртым цуккини на безглютеновой муке — никто и не догадается о секретном ингредиенте! Подавать с шариком сливочного мороженого, свежими ягодами и фисташками.',
        categoryIds: const ['cat_desserts', 'cat_bakery'],
        tagIds: const ['tag_gf', 'tag_pastry', 'tag_chef'],
        photoUrl: 'asset:assets/images/zucchini_brownies.jpg',
        placeholderColorIndex: 3,
        prepTimeMinutes: 10,
        cookTimeMinutes: 30,
        servings: 20,
        isFavorite: true,
        ingredients: const [
          Ingredient(id: 'zb_1', name: 'Сахарный песок', amount: 450, unit: 'г'),
          Ingredient(
            id: 'zb_2',
            name: 'Масло авокадо, рапсовое или растительное',
            amount: 200,
            unit: 'мл',
          ),
          Ingredient(id: 'zb_3', name: 'Безглютеновая мука', amount: 450, unit: 'г'),
          Ingredient(id: 'zb_4', name: 'Несладкое какао', amount: 50, unit: 'г'),
          Ingredient(
            id: 'zb_5',
            name: 'Цуккини',
            amount: 600,
            unit: 'г',
            note: 'на тёрке, не отжимать',
          ),
          Ingredient(id: 'zb_6', name: 'Ванильный экстракт', amount: 20, unit: 'г'),
          Ingredient(id: 'zb_7', name: 'Соль', amount: 5, unit: 'г'),
          Ingredient(id: 'zb_8', name: 'Сода пищевая', amount: 10, unit: 'г'),
          Ingredient(
            id: 'zb_9',
            name: 'Полусладкая шоколадная крошка',
            amount: 200,
            unit: 'г',
            note: 'измельчить, часть оставить на посыпку',
          ),
        ],
        steps: const [
          RecipeStep(
            id: 'zbs_1',
            order: 1,
            instruction:
                'В стационарном миксере смешайте сахар, масло и безглютеновую муку, пока смесь не станет похожа на мокрый песок. На вид она будет сухой, и это нормально. Продолжая взбивать на низкой скорости, добавьте какао, тёртый цуккини, ванильный экстракт, соль и пищевую соду. Перемешайте до однородной влажной массы и вмешайте большую часть шоколадной крошки.',
            timerSeconds: 600,
          ),
          RecipeStep(
            id: 'zbs_2',
            order: 2,
            instruction:
                'Разогрейте духовку до 175°C. Смажьте форму для выпечки размером 26×33 см кулинарным спреем или выстелите кулинарной бумагой и отставьте в сторону.',
          ),
          RecipeStep(
            id: 'zbs_3',
            order: 3,
            instruction:
                'Вылейте тесто для брауни в подготовленную форму и посыпьте оставшейся шоколадной крошкой. Выпекайте 28–32 минуты, пока зубочистка не будет выходить чистой, а брауни не застынут.',
            timerSeconds: 1800,
          ),
          RecipeStep(
            id: 'zbs_4',
            order: 4,
            instruction:
                'Полностью остудите на решётке. Нарежьте брауни на аккуратные квадратики.',
          ),
          RecipeStep(
            id: 'zbs_5',
            order: 5,
            instruction:
                'Сервируйте с шариком мороженого, свежими ягодами и дроблёными фисташками.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(hours: 2)),
        viewCount: 15,
      ),

      // 1. ЗАГОТОВКА: Соус Мисо-глазурь (используется внутри «Баклажан мисо»)
      Recipe(
        id: 'prep_miso_glaze',
        title: 'Соус Мисо-глазурь',
        description:
            'Базовая японская глазурь Дэнгаку на основе светлой пасты мисо, мирина и кунжутного масла. Хранится в холодильнике до 14 дней в герметичной гастроёмкости.',
        categoryIds: const ['cat_prep', 'cat_sauces'],
        tagIds: const ['tag_asia', 'tag_vegan', 'tag_fast'],
        photoUrl: 'label:bottle:D9542A',
        placeholderColorIndex: 4, // Saffron Amber
        prepTimeMinutes: 5,
        cookTimeMinutes: 8,
        servings: 6,
        targetYieldGrams: 260,
        isFavorite: true,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'mg_1', name: 'Паста мисо', amount: 120, unit: 'г', note: 'светлая широ-мисо'),
          Ingredient(id: 'mg_2', name: 'Мирин', amount: 60, unit: 'мл'),
          Ingredient(id: 'mg_3', name: 'Вино белое сухое', amount: 40, unit: 'мл', note: 'или саке'),
          Ingredient(id: 'mg_4', name: 'Сахар', amount: 35, unit: 'г', note: 'тростниковый'),
          Ingredient(id: 'mg_5', name: 'Кунжутное масло', amount: 15, unit: 'мл'),
          Ingredient(id: 'mg_6', name: 'Имбирь свежий', amount: 10, unit: 'г', note: 'тёртый'),
        ],
        steps: const [
          RecipeStep(
            id: 'mgs_1',
            order: 1,
            instruction:
                'В сотейнике соединить мирин и саке (белое вино), довести до кипения и выпарить алкоголь в течение 2 минут.',
            timerSeconds: 120,
          ),
          RecipeStep(
            id: 'mgs_2',
            order: 2,
            instruction:
                'Уменьшить огонь до минимума, венчиком вмешать пасту мисо, сахар и тёртый имбирь до глянцевой эмульсии. Уваривать 5 минут, не допуская бурного кипения.',
            timerSeconds: 300,
            tip: 'Мисо при сильном кипении теряет тонкий аромат умами — держите температуру ~85°C.',
          ),
          RecipeStep(
            id: 'mgs_3',
            order: 3,
            instruction:
                'Снять с огня, вмешать ароматное кунжутное масло, охладить и промаркировать гастроёмкость.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 12)),
        updatedAt: now.subtract(const Duration(days: 2)),
        lastViewedAt: now.subtract(const Duration(hours: 6)),
        viewCount: 14,
      ),

      // 2. ЗАГОТОВКА: Соус Чизкейк (вдохновлён скриншотом Cheesecake Sauce)
      Recipe(
        id: 'prep_cheesecake_sauce',
        title: 'Соус Чизкейк',
        description:
            'Шелковистый сливочно-сырный соус для подачи с тёплыми десертами, ягодами, блинчиками и брауни. Ровная текстура без крупинок.',
        categoryIds: const ['cat_prep', 'cat_desserts', 'cat_sauces'],
        tagIds: const ['tag_pastry', 'tag_fast'],
        placeholderColorIndex: 0, // Rose Terracotta
        prepTimeMinutes: 5,
        cookTimeMinutes: 10,
        servings: 8,
        targetYieldGrams: 420,
        isFavorite: false,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'cs_1', name: 'Сливочный сыр (крем-чиз)', amount: 200, unit: 'г', note: 'комнатной t°'),
          Ingredient(id: 'cs_2', name: 'Сливки 33%', amount: 150, unit: 'мл'),
          Ingredient(id: 'cs_3', name: 'Сгущённое молоко', amount: 60, unit: 'г'),
          Ingredient(id: 'cs_4', name: 'Ванильный экстракт', amount: 5, unit: 'г'),
          Ingredient(id: 'cs_5', name: 'Лимон', amount: 15, unit: 'г', note: 'свежий сок и щепотка цедры'),
        ],
        steps: const [
          RecipeStep(
            id: 'css_1',
            order: 1,
            instruction:
                'Сливки прогреть в сотейнике до 65°C, снять с огня и влить сгущённое молоко.',
            timerSeconds: 180,
          ),
          RecipeStep(
            id: 'css_2',
            order: 2,
            instruction:
                'Добавить мягкий сливочный сыр и пробить погружным блендером 2 минуты до идеально гладкого глянца.',
            timerSeconds: 120,
          ),
          RecipeStep(
            id: 'css_3',
            order: 3,
            instruction:
                'Ввести ванильный экстракт и лимонный сок, процедить через мелкое сито и охладить.',
            tip: 'Для подачи в сифоне процеживание через сито 0.5 мм обязательно.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 3)),
        viewCount: 7,
      ),

      // 3. ЗАГОТОВКА: Крабовый соус (вдохновлён скриншотом Crab sauce)
      Recipe(
        id: 'prep_crab_sauce',
        title: 'Крабовый соус',
        description:
            'Насыщенный сливочно-пикантный соус с волокнами камчатского краба, икрой тобико и лаймом для роллов, горячих закусок и запечённых гребешков.',
        categoryIds: const ['cat_prep', 'cat_sauces'],
        tagIds: const ['tag_asia', 'tag_chef'],
        placeholderColorIndex: 1, // Teal Emerald
        prepTimeMinutes: 10,
        cookTimeMinutes: 5,
        servings: 6,
        targetYieldGrams: 340,
        isFavorite: false,
        isPrep: true,
        ingredients: const [
          Ingredient(id: 'cr_1', name: 'Мясо краба', amount: 140, unit: 'г', note: 'разобрать на волокна'),
          Ingredient(id: 'cr_2', name: 'Майонез', amount: 120, unit: 'г', note: 'японский Kewpie'),
          Ingredient(id: 'cr_3', name: 'Сливочный сыр (крем-чиз)', amount: 45, unit: 'г'),
          Ingredient(id: 'cr_4', name: 'Соус Шрирача', amount: 15, unit: 'г'),
          Ingredient(id: 'cr_5', name: 'Икра красная', amount: 20, unit: 'г', note: 'тобико оранжевая'),
          Ingredient(id: 'cr_6', name: 'Лайм', amount: 10, unit: 'г', note: 'сок'),
        ],
        steps: const [
          RecipeStep(
            id: 'crs_1',
            order: 1,
            instruction:
                'Тщательно отжать крабовое мясо от лишней влаги и разобрать руками на тонкие волокна.',
          ),
          RecipeStep(
            id: 'crs_2',
            order: 2,
            instruction:
                'Соединить японский майонез, мягкий сливочный сыр, соус шрирача и сок лайма. Перемешать лопаткой до однородности.',
          ),
          RecipeStep(
            id: 'crs_3',
            order: 3,
            instruction:
                'Аккуратно вмешать волокна краба и икру тобико, убрать в кондитерский мешок и охладить 15 минут перед отпуском.',
            timerSeconds: 900,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 9)),
        updatedAt: now.subtract(const Duration(days: 4)),
        viewCount: 9,
      ),

      // 4. ГОРЯЧЕЕ: Баклажан мисо (использует вложенную ЗАГОТОВКУ «Соус Мисо-глазурь»!)
      Recipe(
        id: 'recipe_miso_eggplant',
        title: 'Баклажан мисо — карамелизированный',
        description:
            'Классический Насу Дэнгаку: нежная кремовая мякоть запечённого баклажана под карамельной шапкой из мисо-глазури с жареным кунжутом и кинзой.',
        categoryIds: const ['cat_mains', 'cat_appetizers'],
        tagIds: const ['tag_asia', 'tag_vegan', 'tag_chef'],
        photoUrl:
            'https://images.unsplash.com/photo-1518779578993-ec3579fee39f?auto=format&fit=crop&w=900&q=80',
        placeholderColorIndex: 3,
        prepTimeMinutes: 10,
        cookTimeMinutes: 25,
        servings: 2,
        targetYieldGrams: 540,
        isFavorite: true,
        isPrep: false,
        ingredients: const [
          Ingredient(id: 'me_1', name: 'Баклажан', amount: 460, unit: 'г', note: '2 средних плотных плода'),
          Ingredient(
            id: 'me_2',
            name: 'Соус Мисо-глазурь',
            amount: 110,
            unit: 'г',
            subRecipeId: 'prep_miso_glaze',
            note: 'заготовка шефа',
          ),
          Ingredient(id: 'me_3', name: 'Кунжутное масло', amount: 25, unit: 'мл'),
          Ingredient(id: 'me_4', name: 'Кунжут', amount: 10, unit: 'г', note: 'обжаренный белый и чёрный'),
          Ingredient(id: 'me_5', name: 'Лук зелёный', amount: 15, unit: 'г', note: 'тонкие кольца'),
          Ingredient(id: 'me_6', name: 'Кинза', amount: 10, unit: 'г', note: 'свежие листья'),
        ],
        steps: const [
          RecipeStep(
            id: 'mes_1',
            order: 1,
            instruction:
                'Разрезать баклажаны вдоль пополам, сделать глубокую диагональную насечку ромбами, не прорезая кожицу. Смазать кунжутным маслом.',
          ),
          RecipeStep(
            id: 'mes_2',
            order: 2,
            instruction:
                'Выложить срезом вниз на противень и запекать при 200°C в режиме конвекции 18 минут до полной мягкости мякоти.',
            timerSeconds: 1080,
            tip: 'Проверка готовности: нож должен входить в центр без малейшего сопротивления.',
          ),
          RecipeStep(
            id: 'mes_3',
            order: 3,
            instruction:
                'Перевернуть половинки срезом вверх, щедро нанести «Соус Мисо-глазурь» и карамелизировать под грилем при 220°C 5 минут до пузырьков и лёгкого подпала.',
            timerSeconds: 300,
          ),
          RecipeStep(
            id: 'mes_4',
            order: 4,
            instruction:
                'Подавать немедленно, посыпав обжаренным кунжутом, кольцами зелёного лука и листьями свежей кинзы.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 8)),
        updatedAt: now.subtract(const Duration(days: 1)),
        lastViewedAt: now.subtract(const Duration(hours: 2)),
        viewCount: 23,
      ),

      // 5. ДЕСЕРТ: Шоколадный пирог «Сумасшедший» (вдохновлён скриншотом!)
      Recipe(
        id: 'recipe_crazy_cake',
        title: 'Шоколадный пирог «Сумасшедший»',
        description:
            'Влажный насыщенный бисквит на тёмном какао и эспрессо без яиц и молока (Wacky Cake). Идеально сочетается с тёплой подачей и «Соусом Чизкейк».',
        categoryIds: const ['cat_desserts', 'cat_bakery'],
        tagIds: const ['tag_pastry', 'tag_vegan'],
        photoUrl:
            'https://images.unsplash.com/photo-1578985545062-69928b1d9587?auto=format&fit=crop&w=900&q=80',
        placeholderColorIndex: 3,
        prepTimeMinutes: 10,
        cookTimeMinutes: 35,
        servings: 8,
        targetYieldGrams: 780,
        isFavorite: true,
        isPrep: false,
        ingredients: const [
          Ingredient(id: 'cc_1', name: 'Мука пшеничная', amount: 210, unit: 'г'),
          Ingredient(id: 'cc_2', name: 'Сахар', amount: 180, unit: 'г'),
          Ingredient(id: 'cc_3', name: 'Какао-порошок', amount: 45, unit: 'г', note: 'алкализованное'),
          Ingredient(id: 'cc_4', name: 'Кофе молотый / эспрессо', amount: 240, unit: 'мл', note: 'тёплый свежесваренный'),
          Ingredient(id: 'cc_5', name: 'Подсолнечное / Растительное масло', amount: 80, unit: 'мл'),
          Ingredient(id: 'cc_6', name: 'Уксус яблочный', amount: 15, unit: 'мл'),
          Ingredient(id: 'cc_7', name: 'Сода пищевая', amount: 6, unit: 'г'),
          Ingredient(id: 'cc_8', name: 'Соль', amount: 3, unit: 'г'),
          Ingredient(id: 'cc_9', name: 'Тёмный шоколад 70%', amount: 70, unit: 'г', note: 'крупная рубка'),
        ],
        steps: const [
          RecipeStep(
            id: 'ccs_1',
            order: 1,
            instruction:
                'Просеять в дежу муку, какао, соду и соль, перемешать с сахаром.',
          ),
          RecipeStep(
            id: 'ccs_2',
            order: 2,
            instruction:
                'Влить тёплый кофе, растительное масло и яблочный уксус. Быстро перемешать венчиком до гладкого текучего теста, добавить рубленный шоколад.',
          ),
          RecipeStep(
            id: 'ccs_3',
            order: 3,
            instruction:
                'Вылить в форму 20 см с пергаментом и выпекать при 175°C 35 минут до сухой шпажки.',
            timerSeconds: 2100,
            tip: 'Не пересушивайте бисквит: на шпажке допустимы 1–2 влажные крошки.',
          ),
          RecipeStep(
            id: 'ccs_4',
            order: 4,
            instruction:
                'Остудить 15 минут на решётке. При подаче можно дополнить порцией «Соуса Чизкейк».',
            timerSeconds: 900,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 7)),
        updatedAt: now.subtract(const Duration(days: 1)),
        lastViewedAt: now.subtract(const Duration(hours: 4)),
        viewCount: 18,
      ),

      // 6. ГОРЯЧЕЕ: Лосось су-вид с пюре из цветной капусты
      Recipe(
        id: 'recipe_salmon_sousvide',
        title: 'Лосось су-вид с пюре из цветной капусты',
        description:
            'Филе сёмги, приготовленное в термостате при 50°C с тимьяном и сливочным маслом, на нежном сливочно-ореховом пюре из цветной капусты.',
        categoryIds: const ['cat_mains'],
        tagIds: const ['tag_chef', 'tag_sousvide', 'tag_gf'],
        photoUrl:
            'https://images.unsplash.com/photo-1467003909585-2f8a72700288?auto=format&fit=crop&w=900&q=80',
        placeholderColorIndex: 1,
        prepTimeMinutes: 15,
        cookTimeMinutes: 35,
        servings: 2,
        targetYieldGrams: 720,
        isFavorite: false,
        isPrep: false,
        ingredients: const [
          Ingredient(id: 'sv_1', name: 'Лосось (сёмга)', amount: 360, unit: 'г', note: '2 стейка филе без костей'),
          Ingredient(id: 'sv_2', name: 'Цветная капуста', amount: 350, unit: 'г', note: 'соцветия'),
          Ingredient(id: 'sv_3', name: 'Сливки 33%', amount: 90, unit: 'мл'),
          Ingredient(id: 'sv_4', name: 'Сливочное масло', amount: 45, unit: 'г'),
          Ingredient(id: 'sv_5', name: 'Розмарин / Тимьян', amount: 6, unit: 'г', note: '2 веточки свежего тимьяна'),
          Ingredient(id: 'sv_6', name: 'Лимон', amount: 25, unit: 'г', note: 'цедра и долька'),
          Ingredient(id: 'sv_7', name: 'Соль', amount: 6, unit: 'г'),
        ],
        steps: const [
          RecipeStep(
            id: 'svs_1',
            order: 1,
            instruction:
                'Филе лосося подсолить, упаковать в вакуумный пакет с веточкой тимьяна, цедрой лимона и 15 г сливочного масла. Готовить в су-вид при 50°C ровно 28 минут.',
            timerSeconds: 1680,
            tip: '50°C даёт идеальную шелковистую текстуру medium-rare без выделения белого альбумина.',
          ),
          RecipeStep(
            id: 'svs_2',
            order: 2,
            instruction:
                'Цветную капусту отварить в подсоленной воде со сливками 15 минут до полной мягкости.',
            timerSeconds: 900,
          ),
          RecipeStep(
            id: 'svs_3',
            order: 3,
            instruction:
                'Слить лишнюю жидкость, пробить капусту с оставшимся холодным сливочным маслом (30 г) до шёлкового пюре и довести солью.',
          ),
          RecipeStep(
            id: 'svs_4',
            order: 4,
            instruction:
                'Достать лосось, промокнуть салфеткой и быстро прижечь кожицу на раскалённой сковороде 45 секунд до хруста. Выложить на пюре.',
            timerSeconds: 45,
          ),
        ],
        createdAt: now.subtract(const Duration(days: 6)),
        updatedAt: now.subtract(const Duration(days: 2)),
        lastViewedAt: now.subtract(const Duration(hours: 12)),
        viewCount: 11,
      ),

      // 7. СУПЫ: Том Ям с креветками
      Recipe(
        id: 'recipe_tom_yum',
        title: 'Том Ям с тигровыми креветками',
        description:
            'Ароматный тайский кисло-острый суп на курином бульоне и кокосовом молоке с лемонграссом, вешенками, томатами черри и тигровыми креветками.',
        categoryIds: const ['cat_soups'],
        tagIds: const ['tag_asia', 'tag_spicy', 'tag_gf'],
        photoUrl:
            'https://images.unsplash.com/photo-1548943487-a2e4e43b4853?auto=format&fit=crop&w=900&q=80',
        placeholderColorIndex: 4,
        prepTimeMinutes: 15,
        cookTimeMinutes: 20,
        servings: 4,
        targetYieldGrams: 1450,
        isFavorite: true,
        isPrep: false,
        ingredients: const [
          Ingredient(id: 'ty_1', name: 'Креветки', amount: 320, unit: 'г', note: 'тигровые, очищенные'),
          Ingredient(id: 'ty_2', name: 'Бульон куриный', amount: 800, unit: 'мл'),
          Ingredient(id: 'ty_3', name: 'Кокосовое молоко', amount: 250, unit: 'мл'),
          Ingredient(id: 'ty_4', name: 'Паста Том Ям', amount: 60, unit: 'г'),
          Ingredient(id: 'ty_5', name: 'Вешенки', amount: 160, unit: 'г', note: 'или шампиньоны'),
          Ingredient(id: 'ty_6', name: 'Томаты черри', amount: 120, unit: 'г', note: 'половинками'),
          Ingredient(id: 'ty_7', name: 'Лемонграсс', amount: 40, unit: 'г', note: 'отбитые стебли'),
          Ingredient(id: 'ty_8', name: 'Имбирь свежий', amount: 25, unit: 'г', note: 'слайсы галангала/имбиря'),
          Ingredient(id: 'ty_9', name: 'Рыбный соус', amount: 25, unit: 'мл'),
          Ingredient(id: 'ty_10', name: 'Лайм', amount: 45, unit: 'г', note: 'свежевыжатый сок'),
          Ingredient(id: 'ty_11', name: 'Кинза', amount: 20, unit: 'г'),
        ],
        steps: const [
          RecipeStep(
            id: 'tys_1',
            order: 1,
            instruction:
                'В кипящий куриный бульон заложить отбитый лемонграсс и слайсы имбиря (галангала). Проварить на среднем огне 8 минут для ароматизации.',
            timerSeconds: 480,
          ),
          RecipeStep(
            id: 'tys_2',
            order: 2,
            instruction:
                'Развести в бульоне пасту Том Ям, добавить грибы и варить 5 минут.',
            timerSeconds: 300,
          ),
          RecipeStep(
            id: 'tys_3',
            order: 3,
            instruction:
                'Влить кокосовое молоко, довести почти до кипения, заложить креветки и половинки черри. Варить ровно 3 минуты до розового цвета креветок.',
            timerSeconds: 180,
            tip: 'Не кипятите суп после добавления кокосового молока и сока лайма, чтобы молоко не расслоилось.',
          ),
          RecipeStep(
            id: 'tys_4',
            order: 4,
            instruction:
                'Снять с плиты, выправить баланс вкуса рыбным соусом и соком лайма. Подавать со свежей кинзой и паровым рисом жасмин.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 5)),
        updatedAt: now.subtract(const Duration(days: 1)),
        viewCount: 16,
      ),

      // 8. ЗАКУСКИ: Тартар из говядины с трюфельным айоли
      Recipe(
        id: 'recipe_beef_tartare',
        title: 'Тартар из говядины с трюфельным айоли',
        description:
            'Рубленая вырезка категории Prime с шалотом, каперсами, корнишонами, вустерширским соусом и эмульсией трюфельного айоли. Подаётся с хрустящим бриошем.',
        categoryIds: const ['cat_appetizers'],
        tagIds: const ['tag_chef', 'tag_fast'],
        photoUrl:
            'https://images.unsplash.com/photo-1544025162-d76694265947?auto=format&fit=crop&w=900&q=80',
        placeholderColorIndex: 5,
        prepTimeMinutes: 15,
        cookTimeMinutes: 3,
        servings: 2,
        targetYieldGrams: 360,
        isFavorite: false,
        isPrep: false,
        ingredients: const [
          Ingredient(id: 'bt_1', name: 'Говядина вырезка', amount: 220, unit: 'г', note: 'охлаждённая, мелкий кубик 4 мм'),
          Ingredient(id: 'bt_2', name: 'Лук-шалот', amount: 20, unit: 'г', note: 'брюнуаз'),
          Ingredient(id: 'bt_3', name: 'Огурцы маринованные', amount: 25, unit: 'г', note: 'корнишоны'),
          Ingredient(id: 'bt_4', name: 'Каперсы', amount: 12, unit: 'г'),
          Ingredient(id: 'bt_5', name: 'Яичный желток', amount: 1, unit: 'шт', note: 'свежий фермерский'),
          Ingredient(id: 'bt_6', name: 'Вустерширский соус', amount: 10, unit: 'мл'),
          Ingredient(id: 'bt_7', name: 'Горчица дижонская', amount: 10, unit: 'г'),
          Ingredient(id: 'bt_8', name: 'Трюфельное масло', amount: 10, unit: 'мл'),
          Ingredient(id: 'bt_9', name: 'Оливковое масло', amount: 15, unit: 'мл'),
          Ingredient(id: 'bt_10', name: 'Хлеб / Бриошь', amount: 60, unit: 'г', note: '2 ломтика для тоста'),
        ],
        steps: const [
          RecipeStep(
            id: 'bts_1',
            order: 1,
            instruction:
                'Охладить миску на льду. Острым шеф-ножом нарубить говяжью вырезку ровным кубиком 4×4 мм (не пропускать через мясорубку!).',
          ),
          RecipeStep(
            id: 'bts_2',
            order: 2,
            instruction:
                'Мелко нарубить шалот, корнишоны и каперсы. Соединить с мясом, добавить дижонскую горчицу, вустерширский соус, оливковое и трюфельное масло.',
          ),
          RecipeStep(
            id: 'bts_3',
            order: 3,
            instruction:
                'Обжарить бриошь на сухой сковороде по 1.5 минуты с каждой стороны до золотистой корочки.',
            timerSeconds: 180,
          ),
          RecipeStep(
            id: 'bts_4',
            order: 4,
            instruction:
                'Выложить тартар через кулинарное кольцо на холодную тарелку, сверху поместить желток, подавать с тёплым бриошем.',
            tip: 'Солите тартар непосредственно перед подачей, чтобы мясо сохранило яркий рубиновый цвет.',
          ),
        ],
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now.subtract(const Duration(days: 1)),
        viewCount: 6,
      ),
    ];
  }

  static List<ChefNote> buildSeedNotes({String localeCode = 'ru'}) {
    if (localeCode.toLowerCase() == 'en') {
      return ChefSeedDataEn.buildSeedNotes();
    }
    final now = seedEpoch;
    return [
      ChefNote(
        id: 'note_steaks_temp',
        title: 'Температуры прожарки стейков',
        content:
            '• Blue Rare: 46–48°C (отдых 5 мин)\n'
            '• Rare: 50–52°C\n'
            '• Medium Rare: 54–56°C (идеал для Рибай и Филе-миньон)\n'
            '• Medium: 58–61°C\n'
            '• Medium Well: 64–67°C\n\n'
            'Снимать с гриля на 2–3°C ниже целевой температуры — дойдёт во время отдыха под фольгой.',
        tag: 'Температуры',
        isPinned: true,
        colorIndex: 0,
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 2)),
      ),
      ChefNote(
        id: 'note_shrinkage',
        title: 'Коэффициенты ужарки / уварки (ПФ)',
        content:
            '• Говядина жарка: -28% .. -32%\n'
            '• Куриная грудка су-вид: -10% .. -12%\n'
            '• Лосось су-вид 50°C: -6% .. -8%\n'
            '• Баклажаны запекание: -20%\n'
            '• Рис жасмин привар: +180% (1:1.5 вода)\n'
            '• Паста аль денте: +120%',
        tag: 'Пропорции',
        isPinned: true,
        colorIndex: 2,
        createdAt: now.subtract(const Duration(days: 8)),
        updatedAt: now.subtract(const Duration(days: 3)),
      ),
      ChefNote(
        id: 'note_menu_ideas',
        title: 'Идеи осеннего спешл-меню',
        content:
            '1. Тартар из говядины + чипс из топинамбура\n'
            '2. Баклажан мисо с йогуртовым муссом\n'
            '3. Утиная грудка с пюре из пастернака и вишнёвым демигласом\n'
            '4. Zucchini Brownies с шариком мороженого и фисташками',
        tag: 'Идеи меню',
        isPinned: false,
        colorIndex: 3,
        createdAt: now.subtract(const Duration(days: 3)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  static List<MealPlanEntry> buildSeedMealPlan({String localeCode = 'ru'}) {
    if (localeCode.toLowerCase() == 'en') {
      return ChefSeedDataEn.buildSeedMealPlan();
    }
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
        note: 'Подать с рисом жасмин',
      ),
      MealPlanEntry(
        id: 'mp_seed_2',
        date: d0,
        mealType: MealType.dinner,
        recipeId: 'recipe_miso_eggplant',
        servings: 2,
        note: 'Проверить остаток Мисо-глазури',
      ),
      MealPlanEntry(
        id: 'mp_seed_3',
        date: d0,
        mealType: MealType.prep,
        recipeId: 'prep_miso_glaze',
        servings: 6,
        note: 'Заготовка на 3 смены',
      ),
      MealPlanEntry(
        id: 'mp_seed_4',
        date: d1,
        mealType: MealType.dinner,
        recipeId: 'recipe_salmon_sousvide',
        servings: 2,
        note: 'Су-вид 50°C заранее',
      ),
    ];
  }

  static List<ShoppingItem> buildSeedShoppingItems({String localeCode = 'ru'}) {
    if (localeCode.toLowerCase() == 'en') {
      return ChefSeedDataEn.buildSeedShoppingItems();
    }
    return const [
      ShoppingItem(
        id: 'shop_seed_1',
        name: 'Баклажан',
        amount: 500,
        unit: 'г',
        category: 'Овощи и зелень',
        recipeId: 'recipe_miso_eggplant',
        recipeTitle: 'Баклажан мисо — карамелизированный',
      ),
      ShoppingItem(
        id: 'shop_seed_2',
        name: 'Креветки тигровые',
        amount: 320,
        unit: 'г',
        category: 'Мясо и рыба',
        recipeId: 'recipe_tom_yum',
        recipeTitle: 'Том Ям с тигровыми креветками',
      ),
      ShoppingItem(
        id: 'shop_seed_3',
        name: 'Кокосовое молоко',
        amount: 250,
        unit: 'мл',
        category: 'Бакалея и соусы',
        recipeId: 'recipe_tom_yum',
        recipeTitle: 'Том Ям с тигровыми креветками',
      ),
    ];
  }
}
