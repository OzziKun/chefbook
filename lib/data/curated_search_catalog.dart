import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../models/recipe_step.dart';

/// Коллекции раздела «Обзор / Discover»
class DiscoverCollection {
  final String id;
  final String titleRu;
  final String titleEn;

  const DiscoverCollection({
    required this.id,
    required this.titleRu,
    required this.titleEn,
  });

  String label(String localeCode) => localeCode == 'en' ? titleEn : titleRu;
}

/// Результат интернет-поиска рецептов (из TheMealDB или курируемого каталога)
class RecipeSearchResult {
  final String id;
  final String title;
  final String? titleEn;
  final String subtitle;
  final String? subtitleEn;
  final String? photoUrl;
  final String sourceName;
  final String? sourceUrl;
  final int? estimatedMinutes;
  final List<String> collectionIds;
  final Recipe? prebuiltRecipe;
  final String? wikibooksPageTitle;

  const RecipeSearchResult({
    required this.id,
    required this.title,
    this.titleEn,
    required this.subtitle,
    this.subtitleEn,
    this.photoUrl,
    required this.sourceName,
    this.sourceUrl,
    this.estimatedMinutes,
    this.collectionIds = const [],
    this.prebuiltRecipe,
    this.wikibooksPageTitle,
  });

  String localizedTitle(String localeCode) =>
      localeCode == 'en' && titleEn != null && titleEn!.isNotEmpty
          ? titleEn!
          : title;

  String localizedSubtitle(String localeCode) =>
      localeCode == 'en' && subtitleEn != null && subtitleEn!.isNotEmpty
          ? subtitleEn!
          : subtitle;
}

/// Словарь перевода кулинарных запросов RU -> EN (для поиска в TheMealDB) + 18+ курируемых техкарт шефа
abstract final class CuratedSearchCatalog {
  static const List<DiscoverCollection> collections = [
    DiscoverCollection(
      id: 'all',
      titleRu: 'Все подборки',
      titleEn: 'All Collections',
    ),
    DiscoverCollection(
      id: 'chef_hits',
      titleRu: 'Хиты шефа',
      titleEn: "Chef's Hits",
    ),
    DiscoverCollection(
      id: 'sauces_preps',
      titleRu: 'Соусы и заготовки',
      titleEn: 'Sauces & Preps',
    ),
    DiscoverCollection(
      id: 'under_20',
      titleRu: 'До 20 минут',
      titleEn: 'Under 20 min',
    ),
    DiscoverCollection(
      id: 'high_protein',
      titleRu: 'Высокий белок',
      titleEn: 'High Protein',
    ),
    DiscoverCollection(
      id: 'asia_street',
      titleRu: 'Азия и стритфуд',
      titleEn: 'Asia & Street Food',
    ),
    DiscoverCollection(
      id: 'desserts',
      titleRu: 'Десерты',
      titleEn: 'Desserts',
    ),
  ];

  static const List<String> quickQueries = [
    'Голубцы',
    'Лосось',
    'Курица',
    'Паста',
    'Борщ',
    'Шоколад',
    'Говядина',
    'Чизкейк',
  ];

  static const Map<String, String> ruToEnQueryMap = {
    'лосос': 'salmon',
    'семг': 'salmon',
    'рыб': 'fish',
    'треск': 'cod',
    'тунец': 'tuna',
    'тунц': 'tuna',
    'креветк': 'shrimp',
    'куриц': 'chicken',
    'курин': 'chicken',
    'индейк': 'turkey',
    'утк': 'duck',
    'говядин': 'beef',
    'стейк': 'steak',
    'свинин': 'pork',
    'баранин': 'lamb',
    'паст': 'pasta',
    'макарон': 'pasta',
    'спагетти': 'spaghetti',
    'карбонар': 'carbonara',
    'болоньез': 'bolognese',
    'лазань': 'lasagne',
    'пицц': 'pizza',
    'суп': 'soup',
    'рамен': 'ramen',
    'том ям': 'thai',
    'борщ': 'soup',
    'солянк': 'soup',
    'окрошк': 'soup',
    'харчо': 'soup',
    'уха': 'fish',
    'голубц': 'cabbage',
    'долм': 'cabbage',
    'капуст': 'cabbage',
    'пельмен': 'dumpling',
    'вареник': 'dumpling',
    'хинкал': 'dumpling',
    'мант': 'dumpling',
    'котлет': 'meatball',
    'тефтел': 'meatball',
    'фрикадел': 'meatball',
    'плов': 'pilaf',
    'шашлык': 'kebab',
    'кебаб': 'kebab',
    'шаурм': 'shawarma',
    'бефстроганов': 'stroganoff',
    'строганов': 'stroganoff',
    'гуляш': 'goulash',
    'жарк': 'stew',
    'рагу': 'stew',
    'рататуй': 'ratatouille',
    'карри': 'curry',
    'салат': 'salad',
    'цезар': 'caesar',
    'оливье': 'salad',
    'шоколад': 'chocolate',
    'торт': 'cake',
    'пирог': 'pie',
    'пирожк': 'pie',
    'чизкейк': 'cheesecake',
    'тирамису': 'tiramisu',
    'брауни': 'brownie',
    'блин': 'pancake',
    'олад': 'pancake',
    'драник': 'potato',
    'сырник': 'cheese',
    'запеканк': 'casserole',
    'завтрак': 'breakfast',
    'омлет': 'omelette',
    'яйц': 'egg',
    'яичниц': 'egg',
    'рис': 'rice',
    'ризотт': 'risotto',
    'гречк': 'buckwheat',
    'каш': 'porridge',
    'баклажан': 'eggplant',
    'кабачк': 'zucchini',
    'гриб': 'mushroom',
    'картоф': 'potato',
    'картошк': 'potato',
    'соус': 'sauce',
    'бешамел': 'cream',
    'пест': 'pesto',
    'бургер': 'burger',
    'тако': 'taco',
    'суши': 'sushi',
    'ролл': 'sushi',
    'лапш': 'noodle',
    'вок': 'wok',
    'хлеб': 'bread',
    'булочк': 'bun',
    'десерт': 'cake',
    'выпечк': 'cake',
    'печень': 'cookie',
  };

  /// Лёгкая нормализация русских словоформ (например, «голубцов» -> «голубц», «сырников» -> «сырник»)
  static String stemRussianWord(String raw) {
    final w = raw.trim().toLowerCase().replaceAll('ё', 'е');
    if (w.length < 5) return w;
    const suffixes = [
      'ами',
      'ями',
      'ыми',
      'ими',
      'ого',
      'его',
      'ому',
      'ему',
      'ов',
      'ев',
      'ей',
      'ой',
      'ий',
      'ый',
      'ая',
      'яя',
      'ое',
      'ее',
      'ые',
      'ие',
      'ую',
      'юю',
      'ам',
      'ям',
      'ом',
      'ем',
      'ах',
      'ях',
      'ы',
      'и',
      'а',
      'я',
      'у',
      'ю',
      'е',
      'о',
    ];
    for (final suffix in suffixes) {
      if (w.endsWith(suffix) && w.length - suffix.length >= 4) {
        return w.substring(0, w.length - suffix.length);
      }
    }
    return w;
  }

  /// Перевести русскоязычный кулинарный запрос в EN-ключ для TheMealDB
  static String translateQueryToEn(String query) {
    final normalized = query.trim().toLowerCase().replaceAll('ё', 'е');
    if (normalized.isEmpty) return 'chicken';
    if (ruToEnQueryMap.containsKey(normalized)) {
      return ruToEnQueryMap[normalized]!;
    }
    final tokens = normalized
        .split(RegExp(r'[\s,.-]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    for (final entry in ruToEnQueryMap.entries) {
      if (normalized.contains(entry.key)) {
        return entry.value;
      }
      for (final token in tokens) {
        final stem = stemRussianWord(token);
        if (stem.startsWith(entry.key) || entry.key.startsWith(stem)) {
          return entry.value;
        }
      }
    }
    return normalized;
  }

  /// Курируемые техкарты с опциональным фильтром по коллекции и строке поиска (с учётом словоформ)
  static List<RecipeSearchResult> searchLocalCurated(
    String query, {
    String collectionId = 'all',
  }) {
    final q = query.trim().toLowerCase().replaceAll('ё', 'е');
    final tokens = q
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final all = _curatedRecipes();
    return all.where((item) {
      if (collectionId != 'all' && !item.collectionIds.contains(collectionId)) {
        return false;
      }
      if (tokens.isEmpty) return true;
      final hay = [
        item.title,
        item.titleEn ?? '',
        item.subtitle,
        item.subtitleEn ?? '',
        item.prebuiltRecipe?.description ?? '',
        ...?item.prebuiltRecipe?.ingredients.map((e) => e.name),
      ].join(' ').toLowerCase().replaceAll('ё', 'е');
      return tokens.every((token) {
        if (hay.contains(token)) return true;
        final stem = stemRussianWord(token);
        return stem.length >= 4 && hay.contains(stem);
      });
    }).toList();
  }

  static List<RecipeSearchResult> _curatedRecipes() {
    final now = DateTime.now().toUtc();
    return [
      // 1. Бешамель (Заготовка)
      RecipeSearchResult(
        id: 'curated_bechamel',
        title: 'Соус Бешамель (базовая заготовка)',
        titleEn: 'Classic Béchamel Sauce (Prep)',
        subtitle: 'Французская база · Соусы и ЗАГОТОВКИ',
        subtitleEn: 'French mother sauce · Sauces & PREPS',
        sourceName: 'ChefBook',
        estimatedMinutes: 15,
        collectionIds: const ['sauces_preps', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_bechamel_recipe',
          title: 'Соус Бешамель классический',
          description:
              'Один из 5 материнских соусов французской кухни на белом ру (1:1 сливочное масло и мука) с молоком и мускатным орехом.',
          categoryIds: const ['cat_prep', 'cat_sauces'],
          tagIds: const ['tag_chef', 'tag_fast'],
          placeholderColorIndex: 2,
          prepTimeMinutes: 5,
          cookTimeMinutes: 10,
          servings: 6,
          targetYieldGrams: 540,
          isPrep: true,
          ingredients: const [
            Ingredient(id: 'b_1', name: 'Молоко 3.2%', amount: 500, unit: 'мл'),
            Ingredient(id: 'b_2', name: 'Сливочное масло', amount: 40, unit: 'г'),
            Ingredient(id: 'b_3', name: 'Мука пшеничная', amount: 40, unit: 'г'),
            Ingredient(id: 'b_4', name: 'Мускатный орех', amount: 1, unit: 'г', note: 'свеженатертый'),
            Ingredient(id: 'b_5', name: 'Соль', amount: 4, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'bs_1',
              order: 1,
              instruction:
                  'Растопить сливочное масло в сотейнике, всыпать муку и обжаривать, помешивая венчиком 2 минуты до орехового аромата (светлое ру).',
              timerSeconds: 120,
            ),
            RecipeStep(
              id: 'bs_2',
              order: 2,
              instruction:
                  'Тонкой струйкой влить тёплое молоко, непрерывно взбивая венчиком, чтобы не было комочков.',
            ),
            RecipeStep(
              id: 'bs_3',
              order: 3,
              instruction:
                  'Проварить на слабом огне 6 минут до загустения, приправить солью и мускатным орехом.',
              timerSeconds: 360,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 2. Карбонара
      RecipeSearchResult(
        id: 'curated_carbonara',
        title: 'Паста Карбонара по-римски',
        titleEn: 'Roman Pasta Carbonara',
        subtitle: 'Италия · без сливок · 20 мин',
        subtitleEn: 'Italian classic · no cream · 20 min',
        photoUrl:
            'https://images.unsplash.com/photo-1612874742237-6526221588e3?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 20,
        collectionIds: const ['chef_hits', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_carbonara_recipe',
          title: 'Паста Карбонара по-римски',
          description:
              'Аутентичная карбонара на желтках, тёртом сыре и хрустящем беконе/гуанчиале с эмульсией из воды от варки пасты.',
          categoryIds: const ['cat_mains'],
          tagIds: const ['tag_fast', 'tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1612874742237-6526221588e3?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 4,
          prepTimeMinutes: 8,
          cookTimeMinutes: 12,
          servings: 2,
          targetYieldGrams: 560,
          ingredients: const [
            Ingredient(id: 'cb_1', name: 'Паста / Макароны (сухие)', amount: 200, unit: 'г', note: 'спагетти'),
            Ingredient(id: 'cb_2', name: 'Бекон', amount: 110, unit: 'г', note: 'кубиком'),
            Ingredient(id: 'cb_3', name: 'Яичный желток', amount: 3, unit: 'шт'),
            Ingredient(id: 'cb_4', name: 'Пармезан', amount: 60, unit: 'г'),
            Ingredient(id: 'cb_5', name: 'Перец чёрный молотый', amount: 3, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'cbs_1',
              order: 1,
              instruction:
                  'Отварить спагетти аль денте (~8 мин), сохранив 100 мл крахмалистой воды.',
              timerSeconds: 480,
            ),
            RecipeStep(
              id: 'cbs_2',
              order: 2,
              instruction:
                  'Вытопить жир из бекона на среднем огне 5 минут до хруста, добавить свежемолотый чёрный перец.',
              timerSeconds: 300,
            ),
            RecipeStep(
              id: 'cbs_3',
              order: 3,
              instruction:
                  'Смешать желтки с тёртым сыром. Снять сковороду с огня, переложить пасту и эмульгировать с водой от пасты до шёлкового соуса.',
              tip: 'Сковорода не должна быть горячее 70°C, иначе желтки свернутся.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 3. Баскский чизкейк
      RecipeSearchResult(
        id: 'curated_basque_cheesecake',
        title: 'Баскский чизкейк «Сан-Себастьян»',
        titleEn: 'Basque Burnt Cheesecake',
        subtitle: 'Испанская кондитерка · Десерты',
        subtitleEn: 'Spanish pastry · Desserts',
        photoUrl:
            'https://images.unsplash.com/photo-1533134242443-d4fd215305ad?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 45,
        collectionIds: const ['chef_hits', 'desserts'],
        prebuiltRecipe: Recipe(
          id: 'curated_basque_recipe',
          title: 'Баскский чизкейк «Сан-Себастьян»',
          description:
              'Карамелизированная румяная корочка снаружи и кремовый, слегка текучий центр внутри. Без водяной бани.',
          categoryIds: const ['cat_desserts', 'cat_bakery'],
          tagIds: const ['tag_pastry', 'tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1533134242443-d4fd215305ad?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 0,
          prepTimeMinutes: 15,
          cookTimeMinutes: 30,
          servings: 8,
          targetYieldGrams: 1120,
          ingredients: const [
            Ingredient(id: 'bc_1', name: 'Сливочный сыр (крем-чиз)', amount: 500, unit: 'г'),
            Ingredient(id: 'bc_2', name: 'Сливки 33%', amount: 250, unit: 'мл'),
            Ingredient(id: 'bc_3', name: 'Сахар', amount: 150, unit: 'г'),
            Ingredient(id: 'bc_4', name: 'Яйцо куриное', amount: 4, unit: 'шт'),
            Ingredient(id: 'bc_5', name: 'Крахмал кукурузный', amount: 20, unit: 'г'),
            Ingredient(id: 'bc_6', name: 'Ванильный экстракт', amount: 5, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'bcs_1',
              order: 1,
              instruction:
                  'Пробить сливочный сыр с сахаром до гладкости, по одному вмешать яйца, затем сливки, ваниль и крахмал.',
            ),
            RecipeStep(
              id: 'bcs_2',
              order: 2,
              instruction:
                  'Вылить в форму 18 см со смятым пергаментом. Выпекать при 220°C 28–30 минут до карамельной корочки и дрожащего центра.',
              timerSeconds: 1740,
            ),
            RecipeStep(
              id: 'bcs_3',
              order: 3,
              instruction:
                  'Остудить до комнатной температуры и стабилизировать в холодильнике 6 часов.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 4. Борщ классический
      RecipeSearchResult(
        id: 'curated_borscht',
        title: 'Борщ классический на говяжьем бульоне',
        titleEn: 'Classic Beef Borscht',
        subtitle: 'Домашняя классика · Супы',
        subtitleEn: 'Hearty soup · Beef broth',
        photoUrl:
            'https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 75,
        collectionIds: const ['chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_borscht_recipe',
          title: 'Борщ классический на говяжьем бульоне',
          description:
              'Яркий рубиновый борщ с пассерованной свёклой с яблочным уксусом, чесночной заправкой и нежной говядиной.',
          categoryIds: const ['cat_soups'],
          tagIds: const ['tag_chef', 'tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1547592166-23ac45744acd?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 0,
          prepTimeMinutes: 20,
          cookTimeMinutes: 55,
          servings: 6,
          targetYieldGrams: 2200,
          ingredients: const [
            Ingredient(id: 'br_1', name: 'Говядина лопатка', amount: 450, unit: 'г'),
            Ingredient(id: 'br_2', name: 'Свёкла', amount: 280, unit: 'г', coldLossPercent: 20),
            Ingredient(id: 'br_3', name: 'Капуста белокочанная', amount: 250, unit: 'г'),
            Ingredient(id: 'br_4', name: 'Картофель', amount: 300, unit: 'г', coldLossPercent: 20),
            Ingredient(id: 'br_5', name: 'Морковь', amount: 120, unit: 'г', coldLossPercent: 20),
            Ingredient(id: 'br_6', name: 'Лук репчатый', amount: 120, unit: 'г', coldLossPercent: 16),
            Ingredient(id: 'br_7', name: 'Томатная паста', amount: 45, unit: 'г'),
            Ingredient(id: 'br_8', name: 'Уксус яблочный', amount: 15, unit: 'мл'),
            Ingredient(id: 'br_9', name: 'Подсолнечное масло', amount: 30, unit: 'мл'),
            Ingredient(id: 'br_10', name: 'Чеснок', amount: 15, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'brs_1',
              order: 1,
              instruction:
                  'Сварить прозрачный говяжий бульон в 1.8 л воды (45 мин), снять пену и нарезать мясо порционно.',
              timerSeconds: 2700,
            ),
            RecipeStep(
              id: 'brs_2',
              order: 2,
              instruction:
                  'Пассеровать лук и морковь 5 минут, отдельно потушить свёклу с томатной пастой и яблочным уксусом 10 минут.',
              timerSeconds: 600,
            ),
            RecipeStep(
              id: 'brs_3',
              order: 3,
              instruction:
                  'Закладывать картофель и капусту (12 мин), затем свекольную заправку и рубленый чеснок. Томить 5 минут.',
              timerSeconds: 720,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 5. Сырники из рикотты
      RecipeSearchResult(
        id: 'curated_syrniki',
        title: 'Сырники из рикотты с ванилью',
        titleEn: 'Vanilla Ricotta Syrniki',
        subtitle: 'Завтраки · Высокий белок · 20 мин',
        subtitleEn: 'Breakfast · High protein · 20 min',
        sourceName: 'ChefBook',
        estimatedMinutes: 20,
        collectionIds: const ['under_20', 'high_protein', 'desserts'],
        prebuiltRecipe: Recipe(
          id: 'curated_syrniki_recipe',
          title: 'Сырники из рикотты с ванилью',
          description:
              'Воздушные ресторанные сырники из отвешенного творога и рикотты с хрустящей золотистой корочкой.',
          categoryIds: const ['cat_breakfast', 'cat_desserts'],
          tagIds: const ['tag_fast'],
          placeholderColorIndex: 4,
          prepTimeMinutes: 10,
          cookTimeMinutes: 10,
          servings: 2,
          targetYieldGrams: 360,
          ingredients: const [
            Ingredient(id: 'sy_1', name: 'Творог 5%', amount: 220, unit: 'г'),
            Ingredient(id: 'sy_2', name: 'Рикотта', amount: 100, unit: 'г'),
            Ingredient(id: 'sy_3', name: 'Яичный желток', amount: 1, unit: 'шт'),
            Ingredient(id: 'sy_4', name: 'Сахар', amount: 25, unit: 'г'),
            Ingredient(id: 'sy_5', name: 'Мука пшеничная', amount: 40, unit: 'г'),
            Ingredient(id: 'sy_6', name: 'Сливочное масло', amount: 15, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'sys_1',
              order: 1,
              instruction:
                  'Смешать творог, рикотту, желток, сахар и муку. Сформовать ровные шайбы с помощью ножа.',
            ),
            RecipeStep(
              id: 'sys_2',
              order: 2,
              instruction:
                  'Обжарить на сливочном масле по 3 минуты с каждой стороны и довести под крышкой 3 минуты.',
              timerSeconds: 360,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 6. Соус Песто Дженовезе (Заготовка)
      RecipeSearchResult(
        id: 'curated_pesto',
        title: 'Соус Песто Дженовезе (заготовка)',
        titleEn: 'Basil Pesto Genovese (Prep)',
        subtitle: 'Италия · Соусы и ЗАГОТОВКИ · 10 мин',
        subtitleEn: 'Italian basil sauce · Preps · 10 min',
        photoUrl:
            'https://images.unsplash.com/photo-1626200419199-391ae4be7a41?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 10,
        collectionIds: const ['sauces_preps', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_pesto_recipe',
          title: 'Соус Песто Дженовезе',
          description:
              'Ярко-зелёный ароматный песто из свежего базилика, кедрового ореха, пармезана и оливкового масла Extra Virgin.',
          categoryIds: const ['cat_prep', 'cat_sauces'],
          tagIds: const ['tag_fast', 'tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1626200419199-391ae4be7a41?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 1,
          prepTimeMinutes: 10,
          cookTimeMinutes: 0,
          servings: 6,
          targetYieldGrams: 260,
          isPrep: true,
          ingredients: const [
            Ingredient(id: 'ps_1', name: 'Базилик свежий', amount: 80, unit: 'г'),
            Ingredient(id: 'ps_2', name: 'Оливковое масло', amount: 110, unit: 'мл'),
            Ingredient(id: 'ps_3', name: 'Пармезан', amount: 50, unit: 'г'),
            Ingredient(id: 'ps_4', name: 'Кедровый орех', amount: 30, unit: 'г'),
            Ingredient(id: 'ps_5', name: 'Чеснок', amount: 6, unit: 'г'),
            Ingredient(id: 'ps_6', name: 'Соль', amount: 3, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'pss_1',
              order: 1,
              instruction:
                  'Подсушить кедровые орехи на сухой сковороде 2 минуты до золотистого аромата и остудить.',
              timerSeconds: 120,
            ),
            RecipeStep(
              id: 'pss_2',
              order: 2,
              instruction:
                  'Короткими импульсами пробить базилик, орехи, чеснок, пармезан и холодное оливковое масло, чтобы базилик не потемнел.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 7. Соус Терияки глазурь (Заготовка)
      RecipeSearchResult(
        id: 'curated_teriyaki_sauce',
        title: 'Глазурь Терияки (заготовка П/Ф)',
        titleEn: 'Teriyaki Glaze (Prep)',
        subtitle: 'Япония · Соусы и ЗАГОТОВКИ · 15 мин',
        subtitleEn: 'Japanese glaze · Sauces & Preps · 15 min',
        sourceName: 'ChefBook',
        estimatedMinutes: 15,
        collectionIds: const ['sauces_preps', 'asia_street', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_teriyaki_recipe',
          title: 'Глазурь Терияки (П/Ф)',
          description:
              'Глянцевый соус-глазурь для лосося, курицы и овощей вок. Хранится в холодильнике до 14 дней.',
          categoryIds: const ['cat_prep', 'cat_sauces'],
          tagIds: const ['tag_chef', 'tag_fast'],
          placeholderColorIndex: 5,
          prepTimeMinutes: 5,
          cookTimeMinutes: 10,
          servings: 8,
          targetYieldGrams: 260,
          isPrep: true,
          ingredients: const [
            Ingredient(id: 'tr_1', name: 'Соевый соус', amount: 150, unit: 'мл'),
            Ingredient(id: 'tr_2', name: 'Мирин', amount: 100, unit: 'мл'),
            Ingredient(id: 'tr_3', name: 'Сахар', amount: 45, unit: 'г'),
            Ingredient(id: 'tr_4', name: 'Имбирь свежий', amount: 15, unit: 'г'),
            Ingredient(id: 'tr_5', name: 'Чеснок', amount: 10, unit: 'г'),
            Ingredient(id: 'tr_6', name: 'Крахмал кукурузный', amount: 8, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'trs_1',
              order: 1,
              instruction:
                  'Соединить соевый соус, мирин, сахар, ломтики имбиря и чеснока. Уваривать на среднем огне 7 минут.',
              timerSeconds: 420,
            ),
            RecipeStep(
              id: 'trs_2',
              order: 2,
              instruction:
                  'Процедить соус, влить крахмал, разведённый в 20 мл холодной воды, и проварить 1 минуту до глянцевой консистенции.',
              timerSeconds: 60,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 8. Соус Голландез (Заготовка)
      RecipeSearchResult(
        id: 'curated_hollandaise',
        title: 'Соус Голландез за 5 минут (П/Ф)',
        titleEn: '5-Minute Hollandaise Sauce (Prep)',
        subtitle: 'Французская классика · Соусы и ЗАГОТОВКИ',
        subtitleEn: 'French emulsion · Sauces & Preps',
        sourceName: 'ChefBook',
        estimatedMinutes: 10,
        collectionIds: const ['sauces_preps', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_hollandaise_recipe',
          title: 'Соус Голландез (П/Ф)',
          description:
              'Шёлковая эмульсия из желтков, топлёного сливочного масла и лимонного сока для яиц Бенедикт, спаржи и лосося.',
          categoryIds: const ['cat_prep', 'cat_sauces'],
          tagIds: const ['tag_chef', 'tag_fast', 'tag_gf'],
          placeholderColorIndex: 2,
          prepTimeMinutes: 5,
          cookTimeMinutes: 5,
          servings: 4,
          targetYieldGrams: 220,
          isPrep: true,
          ingredients: const [
            Ingredient(id: 'hl_1', name: 'Яичный желток', amount: 3, unit: 'шт'),
            Ingredient(id: 'hl_2', name: 'Сливочное масло', amount: 150, unit: 'г'),
            Ingredient(id: 'hl_3', name: 'Лимонный сок', amount: 15, unit: 'мл'),
            Ingredient(id: 'hl_4', name: 'Соль', amount: 2, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'hls_1',
              order: 1,
              instruction:
                  'Растопить сливочное масло до 80°C, не доводя до потемнения.',
              timerSeconds: 120,
            ),
            RecipeStep(
              id: 'hls_2',
              order: 2,
              instruction:
                  'В узком стакане соединить желтки, лимонный сок и соль. Взбивая погружным блендером, тонкой струйкой влить горячее масло до густого крема.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 9. Куриная грудка су-вид с брокколи и киноа (Высокий белок)
      RecipeSearchResult(
        id: 'curated_chicken_quinoa',
        title: 'Куриная грудка на гриле с киноа и авокадо',
        titleEn: 'Grilled Chicken Breast with Quinoa & Avocado',
        subtitle: 'Высокий белок · ПП боул · 25 мин',
        subtitleEn: 'High protein · Power bowl · 25 min',
        photoUrl:
            'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 25,
        collectionIds: const ['high_protein', 'chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_chicken_quinoa_recipe',
          title: 'Куриная грудка на гриле с киноа и авокадо',
          description:
              'Сочное филе куриной грудки с хрустящей корочкой, рассыпчатой киноа, спелым авокадо и лимонной заправкой (~46 г белка в порции).',
          categoryIds: const ['cat_mains', 'cat_salads'],
          tagIds: const ['tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 1,
          prepTimeMinutes: 10,
          cookTimeMinutes: 15,
          servings: 2,
          ingredients: const [
            Ingredient(id: 'cq_1', name: 'Куриная грудка (филе)', amount: 360, unit: 'г', hotLossPercent: 22),
            Ingredient(id: 'cq_2', name: 'Киноа (сухая)', amount: 110, unit: 'г', hotLossPercent: -150),
            Ingredient(id: 'cq_3', name: 'Авокадо', amount: 120, unit: 'г', coldLossPercent: 25),
            Ingredient(id: 'cq_4', name: 'Брокколи', amount: 180, unit: 'г'),
            Ingredient(id: 'cq_5', name: 'Оливковое масло', amount: 20, unit: 'мл'),
            Ingredient(id: 'cq_6', name: 'Лимонный сок', amount: 15, unit: 'мл'),
          ],
          steps: const [
            RecipeStep(
              id: 'cqs_1',
              order: 1,
              instruction:
                  'Промыть киноа и отварить в подсоленной воде 14 минут до раскрытия зёрен.',
              timerSeconds: 840,
            ),
            RecipeStep(
              id: 'cqs_2',
              order: 2,
              instruction:
                  'Обжарить куриную грудку на сковороде-гриль по 5 минут с каждой стороны, дать отдохнуть 4 минуты.',
              timerSeconds: 600,
            ),
            RecipeStep(
              id: 'cqs_3',
              order: 3,
              instruction:
                  'Бланшировать брокколи 2 минуты, собрать боул с нарезанной грудкой и авокадо, сбрызнуть оливковым маслом и лимоном.',
              timerSeconds: 120,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 10. Стейк из тунца Татаки с кунжутом (Высокий белок + До 20 мин + Азия)
      RecipeSearchResult(
        id: 'curated_tuna_tataki',
        title: 'Тунец Татаки в кунжутной корочке',
        titleEn: 'Sesame-Crusted Tuna Tataki',
        subtitle: 'Япония · Высокий белок · 15 мин',
        subtitleEn: 'Japanese · High protein · 15 min',
        photoUrl:
            'https://images.unsplash.com/photo-1546069901-d5bfd2cbfb1f?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 15,
        collectionIds: const ['high_protein', 'under_20', 'asia_street', 'chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_tuna_tataki_recipe',
          title: 'Тунец Татаки в кунжутной корочке',
          description:
              'Мгновенно обожжённый стейк тунца с рубиновой сырой серединой, хрустящим чёрным и белым кунжутом и соусом понзу.',
          categoryIds: const ['cat_mains', 'cat_appetizers'],
          tagIds: const ['tag_chef', 'tag_fast'],
          photoUrl:
              'https://images.unsplash.com/photo-1546069901-d5bfd2cbfb1f?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 3,
          prepTimeMinutes: 10,
          cookTimeMinutes: 5,
          servings: 2,
          targetYieldGrams: 340,
          ingredients: const [
            Ingredient(id: 'tt_1', name: 'Тунец свежий', amount: 300, unit: 'г'),
            Ingredient(id: 'tt_2', name: 'Кунжут', amount: 25, unit: 'г'),
            Ingredient(id: 'tt_3', name: 'Соевый соус', amount: 30, unit: 'мл'),
            Ingredient(id: 'tt_4', name: 'Лайм', amount: 30, unit: 'г'),
            Ingredient(id: 'tt_5', name: 'Кунжутное масло', amount: 10, unit: 'мл'),
          ],
          steps: const [
            RecipeStep(
              id: 'tts_1',
              order: 1,
              instruction:
                  'Обсушить филе тунца, слегка смазать кунжутным маслом и плотно обвалять со всех сторон в кунжуте.',
            ),
            RecipeStep(
              id: 'tts_2',
              order: 2,
              instruction:
                  'На раскалённой сковороде обжарить тунец ровно по 45 секунд с каждой стороны, нарезать ломтиками 1 см и подать с соевым соусом и лаймом.',
              timerSeconds: 90,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 11. Креветки в чесночном масле за 12 минут (До 20 мин + Высокий белок)
      RecipeSearchResult(
        id: 'curated_garlic_shrimp',
        title: 'Тигровые креветки в чесночном масле',
        titleEn: 'Spanish Garlic Prawns (Gambas al Ajillo)',
        subtitle: 'Испания · До 20 минут · Высокий белок',
        subtitleEn: 'Spanish tapas · Under 20 min · High protein',
        photoUrl:
            'https://images.unsplash.com/photo-1559742811-822873691df8?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 12,
        collectionIds: const ['under_20', 'high_protein'],
        prebuiltRecipe: Recipe(
          id: 'curated_garlic_shrimp_recipe',
          title: 'Тигровые креветки в чесночном масле',
          description:
              'Гамбас аль Ахильо: сочные креветки в шипящем оливково-сливочном масле с чесноком, чили и белым вином.',
          categoryIds: const ['cat_appetizers', 'cat_mains'],
          tagIds: const ['tag_fast', 'tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1559742811-822873691df8?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 0,
          prepTimeMinutes: 6,
          cookTimeMinutes: 6,
          servings: 2,
          ingredients: const [
            Ingredient(id: 'gs_1', name: 'Креветки тигровые', amount: 350, unit: 'г'),
            Ingredient(id: 'gs_2', name: 'Оливковое масло', amount: 40, unit: 'мл'),
            Ingredient(id: 'gs_3', name: 'Сливочное масло', amount: 25, unit: 'г'),
            Ingredient(id: 'gs_4', name: 'Чеснок', amount: 20, unit: 'г', note: 'слайсами'),
            Ingredient(id: 'gs_5', name: 'Петрушка свежая', amount: 15, unit: 'г'),
            Ingredient(id: 'gs_6', name: 'Лимонный сок', amount: 15, unit: 'мл'),
          ],
          steps: const [
            RecipeStep(
              id: 'gss_1',
              order: 1,
              instruction:
                  'Прогреть оливковое и сливочное масло с чесноком 1 минуту на среднем огне, не давая чесноку сгореть.',
              timerSeconds: 60,
            ),
            RecipeStep(
              id: 'gss_2',
              order: 2,
              instruction:
                  'Выложить обсушенные креветки в один слой и жарить по 1.5 минуты с каждой стороны. Снять с огня, добавить лимонный сок и петрушку.',
              timerSeconds: 180,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 12. Пад Тай с креветками (Азия и стритфуд)
      RecipeSearchResult(
        id: 'curated_pad_thai',
        title: 'Пад Тай с креветками и арахисом',
        titleEn: 'Street-Style Shrimp Pad Thai',
        subtitle: 'Таиланд · Азия и стритфуд · 20 мин',
        subtitleEn: 'Thai wok · Asia & Street Food · 20 min',
        photoUrl:
            'https://images.unsplash.com/photo-1559314809-0d155014e29e?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 20,
        collectionIds: const ['asia_street', 'under_20', 'chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_pad_thai_recipe',
          title: 'Пад Тай с креветками и арахисом',
          description:
              'Легендарная тайская рисовая лапша вок с балансом кислого лайма, сладкого сахара, умами рыбного соуса и хрустящего арахиса.',
          categoryIds: const ['cat_mains'],
          tagIds: const ['tag_fast', 'tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1559314809-0d155014e29e?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 4,
          prepTimeMinutes: 10,
          cookTimeMinutes: 10,
          servings: 2,
          ingredients: const [
            Ingredient(id: 'pt_1', name: 'Рисовая лапша', amount: 160, unit: 'г'),
            Ingredient(id: 'pt_2', name: 'Креветки тигровые', amount: 220, unit: 'г'),
            Ingredient(id: 'pt_3', name: 'Яйцо куриное', amount: 2, unit: 'шт'),
            Ingredient(id: 'pt_4', name: 'Арахис жареный', amount: 35, unit: 'г'),
            Ingredient(id: 'pt_5', name: 'Рыбный соус', amount: 25, unit: 'мл'),
            Ingredient(id: 'pt_6', name: 'Сахар', amount: 20, unit: 'г'),
            Ingredient(id: 'pt_7', name: 'Лайм', amount: 40, unit: 'г'),
            Ingredient(id: 'pt_8', name: 'Лук зелёный', amount: 30, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'pts_1',
              order: 1,
              instruction:
                  'Замочить рисовую лапшу в тёплой воде на 8 минут до эластичности и откинуть на сито.',
              timerSeconds: 480,
            ),
            RecipeStep(
              id: 'pts_2',
              order: 2,
              instruction:
                  'В раскалённом воке быстро обжарить креветки (2 мин), сдвинуть в сторону, взбить яйца скрамблом и добавить лапшу с соусом из рыбного соуса, сахара и сока лайма.',
              timerSeconds: 180,
            ),
            RecipeStep(
              id: 'pts_3',
              order: 3,
              instruction:
                  'Подавать горячим с дроблёным арахисом, зелёным луком и долькой лайма.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 13. Рамен Сёю с яйцом аджитама (Азия и стритфуд)
      RecipeSearchResult(
        id: 'curated_shoyu_ramen',
        title: 'Рамен Сёю с курицей и яйцом аджитама',
        titleEn: 'Chicken Shoyu Ramen with Ajitama Egg',
        subtitle: 'Япония · Азия и стритфуд · Супы',
        subtitleEn: 'Japanese ramen · Asia & Street Food',
        photoUrl:
            'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 35,
        collectionIds: const ['asia_street', 'chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_shoyu_ramen_recipe',
          title: 'Рамен Сёю с курицей и яйцом аджитама',
          description:
              'Ароматный прозрачный куриный бульон с соевой таре, упругой лапшой и яйцом всмятку (6 минут 30 секунд).',
          categoryIds: const ['cat_soups', 'cat_mains'],
          tagIds: const ['tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 5,
          prepTimeMinutes: 15,
          cookTimeMinutes: 20,
          servings: 2,
          ingredients: const [
            Ingredient(id: 'rm_1', name: 'Куриный бульон', amount: 800, unit: 'мл'),
            Ingredient(id: 'rm_2', name: 'Куриное бедро (филе)', amount: 240, unit: 'г'),
            Ingredient(id: 'rm_3', name: 'Паста / Макароны (сухие)', amount: 160, unit: 'г', note: 'лапша рамен'),
            Ingredient(id: 'rm_4', name: 'Яйцо куриное', amount: 2, unit: 'шт'),
            Ingredient(id: 'rm_5', name: 'Соевый соус', amount: 45, unit: 'мл'),
            Ingredient(id: 'rm_6', name: 'Имбирь свежий', amount: 15, unit: 'г'),
            Ingredient(id: 'rm_7', name: 'Лук зелёный', amount: 25, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'rms_1',
              order: 1,
              instruction:
                  'Отварить яйца в кипящей воде ровно 6 минут 30 секунд, затем сразу переложить в ледяную воду.',
              timerSeconds: 390,
            ),
            RecipeStep(
              id: 'rms_2',
              order: 2,
              instruction:
                  'Прогреть бульон с имбирём и соевым соусом 10 минут. Параллельно обжарить куриное бедро до золотистой корочки.',
              timerSeconds: 600,
            ),
            RecipeStep(
              id: 'rms_3',
              order: 3,
              instruction:
                  'Отварить лапшу 3 минуты, разложить по пиалам, залить горячим бульоном и выложить ломтики курицы, половинку яйца и зелёный лук.',
              timerSeconds: 180,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 14. Курица Кунг Пао (Азия и стритфуд + Высокий белок)
      RecipeSearchResult(
        id: 'curated_kung_pao',
        title: 'Курица Кунг Пао с арахисом и сычуаньским перцем',
        titleEn: 'Sichuan Kung Pao Chicken',
        subtitle: 'Китай · Азия и стритфуд · Высокий белок',
        subtitleEn: 'Sichuan wok · Asia & High Protein',
        photoUrl:
            'https://images.unsplash.com/photo-1525755662778-989d0524087e?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 20,
        collectionIds: const ['asia_street', 'high_protein', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_kung_pao_recipe',
          title: 'Курица Кунг Пао',
          description:
              'Огненный вок из сочной курицы в тонкой крахмальной глазури, хрустящего арахиса, перца и кисло-сладкого соевого соуса.',
          categoryIds: const ['cat_mains'],
          tagIds: const ['tag_fast', 'tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1525755662778-989d0524087e?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 0,
          prepTimeMinutes: 10,
          cookTimeMinutes: 10,
          servings: 3,
          ingredients: const [
            Ingredient(id: 'kp_1', name: 'Куриная грудка (филе)', amount: 450, unit: 'г'),
            Ingredient(id: 'kp_2', name: 'Арахис жареный', amount: 60, unit: 'г'),
            Ingredient(id: 'kp_3', name: 'Перец болгарский', amount: 150, unit: 'г'),
            Ingredient(id: 'kp_4', name: 'Соевый соус', amount: 40, unit: 'мл'),
            Ingredient(id: 'kp_5', name: 'Уксус рисовый', amount: 20, unit: 'мл'),
            Ingredient(id: 'kp_6', name: 'Крахмал кукурузный', amount: 15, unit: 'г'),
            Ingredient(id: 'kp_7', name: 'Чеснок', amount: 15, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'kps_1',
              order: 1,
              instruction:
                  'Нарезать курицу кубиком 2 см, перемешать с ложкой соевого соуса и крахмалом.',
            ),
            RecipeStep(
              id: 'kps_2',
              order: 2,
              instruction:
                  'На максимальном огне обжарить курицу 4 минуты, добавить перец, чеснок, соус и арахис, прогреть ещё 2 минуты.',
              timerSeconds: 360,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 15. Шакшука пряная (До 20 мин)
      RecipeSearchResult(
        id: 'curated_shakshuka',
        title: 'Шакшука с печёным перцем и фетой',
        titleEn: 'Spiced Shakshuka with Feta',
        subtitle: 'Ближний Восток · Завтрак · 18 мин',
        subtitleEn: 'Middle Eastern · Breakfast · 18 min',
        photoUrl:
            'https://images.unsplash.com/photo-1590412200988-a436970781fa?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 18,
        collectionIds: const ['under_20', 'high_protein'],
        prebuiltRecipe: Recipe(
          id: 'curated_shakshuka_recipe',
          title: 'Шакшука с печёным перцем и фетой',
          description:
              'Пряный томатный соус матбуха с зирой и копчёной паприкой, нежные яйца с жидким желтком и солоноватая фета.',
          categoryIds: const ['cat_breakfast'],
          tagIds: const ['tag_fast', 'tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1590412200988-a436970781fa?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 0,
          prepTimeMinutes: 6,
          cookTimeMinutes: 12,
          servings: 2,
          ingredients: const [
            Ingredient(id: 'sh_1', name: 'Яйцо куриное', amount: 4, unit: 'шт'),
            Ingredient(id: 'sh_2', name: 'Томаты в собственном соку', amount: 400, unit: 'г'),
            Ingredient(id: 'sh_3', name: 'Перец болгарский', amount: 120, unit: 'г'),
            Ingredient(id: 'sh_4', name: 'Сыр фета', amount: 60, unit: 'г'),
            Ingredient(id: 'sh_5', name: 'Лук репчатый', amount: 80, unit: 'г'),
            Ingredient(id: 'sh_6', name: 'Оливковое масло', amount: 20, unit: 'мл'),
          ],
          steps: const [
            RecipeStep(
              id: 'shs_1',
              order: 1,
              instruction:
                  'Пассеровать лук и болгарский перец 5 минут, влить томаты, добавить зиру и копчёную паприку, уварить 4 минуты.',
              timerSeconds: 540,
            ),
            RecipeStep(
              id: 'shs_2',
              order: 2,
              instruction:
                  'Сделать 4 лунки, аккуратно вбить яйца и готовить под крышкой 4 минуты до схватывания белка. Посыпать фетой и кинзой.',
              timerSeconds: 240,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 16. Стейк Рибай с чесночным маслом (Высокий белок + Хиты шефа)
      RecipeSearchResult(
        id: 'curated_ribeye_steak',
        title: 'Стейк Рибай с розмарином и сливочным бастингом',
        titleEn: 'Butter-Basted Ribeye Steak with Rosemary',
        subtitle: 'Гриль-шеф · Высокий белок · 18 мин',
        subtitleEn: 'Steakhouse · High protein · 18 min',
        photoUrl:
            'https://images.unsplash.com/photo-1600891964092-4316c288032e?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 18,
        collectionIds: const ['chef_hits', 'high_protein', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_ribeye_recipe',
          title: 'Стейк Рибай с розмарином',
          description:
              'Идеальная прожарка Medium Rare (55°C внутри) с карамелизированной корочкой Майяра и ароматическим сливочным маслом.',
          categoryIds: const ['cat_mains'],
          tagIds: const ['tag_chef', 'tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1600891964092-4316c288032e?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 5,
          prepTimeMinutes: 5,
          cookTimeMinutes: 13,
          servings: 2,
          ingredients: const [
            Ingredient(id: 'rb_1', name: 'Говядина вырезка', amount: 400, unit: 'г', hotLossPercent: 24),
            Ingredient(id: 'rb_2', name: 'Сливочное масло', amount: 40, unit: 'г'),
            Ingredient(id: 'rb_3', name: 'Чеснок', amount: 15, unit: 'г'),
            Ingredient(id: 'rb_4', name: 'Подсолнечное масло', amount: 15, unit: 'мл'),
            Ingredient(id: 'rb_5', name: 'Соль', amount: 6, unit: 'г', note: 'хлопья Maldon'),
          ],
          steps: const [
            RecipeStep(
              id: 'rbs_1',
              order: 1,
              instruction:
                  'Обсушить стейк комнатной температуры, посолить. Обжарить на раскалённой чугунной сковороде по 2.5 минуты с каждой стороны.',
              timerSeconds: 300,
            ),
            RecipeStep(
              id: 'rbs_2',
              order: 2,
              instruction:
                  'Убавить огонь, добавить сливочное масло, раздавленный чеснок и розмарин. Поливать стейк пенящимся маслом 2 минуты.',
              timerSeconds: 120,
            ),
            RecipeStep(
              id: 'rbs_3',
              order: 3,
              instruction:
                  'Дать стейку отдохнуть на тёплой решётке 6 минут перед нарезкой.',
              timerSeconds: 360,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 17. Тирамису классический (Десерты)
      RecipeSearchResult(
        id: 'curated_tiramisu',
        title: 'Тирамису на маскарпоне с эспрессо',
        titleEn: 'Classic Espresso Mascarpone Tiramisu',
        subtitle: 'Италия · Десерты · без выпечки',
        subtitleEn: 'Italian dessert · No-bake',
        photoUrl:
            'https://images.unsplash.com/photo-1571877227200-a0d98ea607e9?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 25,
        collectionIds: const ['desserts', 'chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_tiramisu_recipe',
          title: 'Тирамису классический с эспрессо',
          description:
              'Нежный крем сабайон с сыром маскарпоне, савоярди в свежесваренном эспрессо и горький алкализованный какао.',
          categoryIds: const ['cat_desserts'],
          tagIds: const ['tag_pastry', 'tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1571877227200-a0d98ea607e9?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 2,
          prepTimeMinutes: 25,
          cookTimeMinutes: 0,
          servings: 6,
          targetYieldGrams: 920,
          ingredients: const [
            Ingredient(id: 'tm_1', name: 'Маскарпоне', amount: 500, unit: 'г'),
            Ingredient(id: 'tm_2', name: 'Яичный желток', amount: 4, unit: 'шт'),
            Ingredient(id: 'tm_3', name: 'Сахар', amount: 90, unit: 'г'),
            Ingredient(id: 'tm_4', name: 'Сливки 33%', amount: 150, unit: 'мл'),
            Ingredient(id: 'tm_5', name: 'Печенье савоярди', amount: 200, unit: 'г'),
            Ingredient(id: 'tm_6', name: 'Какао-порошок', amount: 20, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'tms_1',
              order: 1,
              instruction:
                  'Взбить желтки с сахаром до пышной светлой массы, аккуратно ввести маскарпоне и полувзбитые сливки.',
            ),
            RecipeStep(
              id: 'tms_2',
              order: 2,
              instruction:
                  'На 1 секунду окунать савоярди в остывший эспрессо, выкладывать слоями с кремом. Охладить 4 часа и посыпать какао перед подачей.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 18. Шоколадный фондан с жидким центром (Десерты + До 20 мин)
      RecipeSearchResult(
        id: 'curated_chocolate_fondant',
        title: 'Шоколадный фондан с текучим центром',
        titleEn: 'Molten Chocolate Fondant (Lava Cake)',
        subtitle: 'Франция · Десерты · 18 мин',
        subtitleEn: 'French pastry · Desserts · 18 min',
        photoUrl:
            'https://images.unsplash.com/photo-1624353365286-3f8d62daad51?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 18,
        collectionIds: const ['desserts', 'under_20', 'chef_hits'],
        prebuiltRecipe: Recipe(
          id: 'curated_fondant_recipe',
          title: 'Шоколадный фондан с жидким центром',
          description:
              'Ресторанный хит из тёмного шоколада 70% с тонким бисквитным бортиком и горячей шоколадной лавой внутри.',
          categoryIds: const ['cat_desserts', 'cat_bakery'],
          tagIds: const ['tag_pastry', 'tag_fast', 'tag_chef'],
          photoUrl:
              'https://images.unsplash.com/photo-1624353365286-3f8d62daad51?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 5,
          prepTimeMinutes: 9,
          cookTimeMinutes: 9,
          servings: 4,
          targetYieldGrams: 460,
          ingredients: const [
            Ingredient(id: 'fn_1', name: 'Шоколад тёмный 70%', amount: 150, unit: 'г'),
            Ingredient(id: 'fn_2', name: 'Сливочное масло', amount: 120, unit: 'г'),
            Ingredient(id: 'fn_3', name: 'Яйцо куриное', amount: 3, unit: 'шт'),
            Ingredient(id: 'fn_4', name: 'Сахар', amount: 80, unit: 'г'),
            Ingredient(id: 'fn_5', name: 'Мука пшеничная', amount: 55, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'fns_1',
              order: 1,
              instruction:
                  'Растопить шоколад со сливочным маслом на водяной бане до 45°C. Взбить яйца с сахаром, соединить с шоколадом и просеянной мукой.',
            ),
            RecipeStep(
              id: 'fns_2',
              order: 2,
              instruction:
                  'Разлить по формочкам, смазанным маслом и какао. Выпекать при 200°C ровно 9 минут, перевернуть на тарелку и сразу подавать с пломбиром.',
              timerSeconds: 540,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),

      // 19. Панна-котта с манго (Десерты)
      RecipeSearchResult(
        id: 'curated_panna_cotta',
        title: 'Сливочная Панна-котта с соусом манго',
        titleEn: 'Vanilla Bean Panna Cotta with Mango',
        subtitle: 'Италия · Десерты · 15 мин',
        subtitleEn: 'Italian dessert · 15 min prep',
        photoUrl:
            'https://images.unsplash.com/photo-1488477181946-6428a0291777?auto=format&fit=crop&w=900&q=80',
        sourceName: 'ChefBook',
        estimatedMinutes: 15,
        collectionIds: const ['desserts', 'under_20'],
        prebuiltRecipe: Recipe(
          id: 'curated_panna_cotta_recipe',
          title: 'Панна-котта с ванилью и манго',
          description:
              'Нежный дрожащий сливочный десерт на желатине с ярким тропическим кули из спелого манго.',
          categoryIds: const ['cat_desserts'],
          tagIds: const ['tag_pastry', 'tag_gf'],
          photoUrl:
              'https://images.unsplash.com/photo-1488477181946-6428a0291777?auto=format&fit=crop&w=900&q=80',
          placeholderColorIndex: 2,
          prepTimeMinutes: 10,
          cookTimeMinutes: 5,
          servings: 4,
          targetYieldGrams: 580,
          ingredients: const [
            Ingredient(id: 'pc_1', name: 'Сливки 33%', amount: 350, unit: 'мл'),
            Ingredient(id: 'pc_2', name: 'Молоко 3.2%', amount: 100, unit: 'мл'),
            Ingredient(id: 'pc_3', name: 'Сахар', amount: 55, unit: 'г'),
            Ingredient(id: 'pc_4', name: 'Желатин', amount: 8, unit: 'г'),
            Ingredient(id: 'pc_5', name: 'Манго', amount: 140, unit: 'г'),
          ],
          steps: const [
            RecipeStep(
              id: 'pcs_1',
              order: 1,
              instruction:
                  'Замочить желатин в 40 мл холодной воды на 8 минут. Прогреть сливки, молоко и сахар до 80°C (не кипятить).',
              timerSeconds: 480,
            ),
            RecipeStep(
              id: 'pcs_2',
              order: 2,
              instruction:
                  'Растворить желатин в горячих сливках, разлить по бокалам и охладить 3 часа. Украсить пюре из свежего манго.',
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      ),
    ];
  }
}
