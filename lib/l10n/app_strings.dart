import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_settings.dart';
import '../models/meal_plan_entry.dart';
import '../providers/app_provider.dart';

/// Полная двуязычная локализация ChefBook: Русский (ru) и English (en)
class AppStrings {
  final String localeCode;

  const AppStrings._(this.localeCode);

  static const AppStrings ru = AppStrings._('ru');
  static const AppStrings en = AppStrings._('en');

  static AppStrings forCode(String code) =>
      code.trim().toLowerCase() == 'en' ? en : ru;

  static AppStrings of(BuildContext context) {
    final code = context.select<AppProvider, String>(
      (p) => p.settings.localeCode,
    );
    return forCode(code);
  }

  static AppStrings read(BuildContext context) {
    return forCode(context.read<AppProvider>().settings.localeCode);
  }

  bool get isEn => localeCode == 'en';
  String t(String ruText, String enText) => isEn ? enText : ruText;

  // ==================== APP & BRAND ====================
  String get appTitle => t('ChefBook — Шеф-книга', 'ChefBook — Chef Recipe Box');
  String get brandSubtitle => t('Шеф-книга', 'Chef Book');
  String get menuTooltip => t('Меню', 'Menu');
  String get backTooltip => t('Назад', 'Back');
  String get cancel => t('Отмена', 'Cancel');
  String get save => t('Сохранить', 'Save');
  String get delete => t('Удалить', 'Delete');
  String get edit => t('Изменить', 'Edit');
  String get create => t('Создать', 'Create');
  String get add => t('Добавить', 'Add');
  String get close => t('Закрыть', 'Close');
  String get reset => t('Сбросить', 'Reset');
  String get done => t('Готово', 'Done');
  String get clear => t('Очистить', 'Clear');
  String get search => t('Поиск', 'Search');
  String get open => t('Открыть', 'Open');
  String get copy => t('Копировать', 'Copy');
  String get copied => t('Скопировано', 'Copied');
  String get lightTheme => t('Светлая тема', 'Light theme');
  String get darkTheme => t('Тёмная тема', 'Dark theme');
  String get language => t('Язык интерфейса', 'App Language');
  String get switchLanguageTooltip =>
      t('Переключить язык (RU / EN)', 'Switch language (RU / EN)');

  String themeModeLabel(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.dark:
        return t('Тёмная', 'Dark');
      case AppThemeMode.light:
        return t('Светлая', 'Light');
      case AppThemeMode.system:
        return t('Система', 'System');
    }
  }

  // ==================== NAVIGATION TABS ====================
  String get tabRecipes => t('Рецепты', 'Recipes');
  String get tabDiscover => t('Обзор', 'Discover');
  String get tabCalendar => t('Календарь', 'Calendar');
  String get tabShopping => t('Покупки', 'Shopping');
  String get tabNotes => t('Заметки', 'Notes');
  String get tabSync => t('Облако', 'Cloud');

  // ==================== ADD SHEET ====================
  String get addToChefBook => t('Добавить в ChefBook', 'Add to ChefBook');
  String get addRecipeTooltip => t('Добавить рецепт', 'Add recipe');
  String get addManualTitle => t('Создать рецепт вручную', 'Create manually');
  String get addManualSubtitle => t(
        'Новая техкарта с ингредиентами, фото и таймерами',
        'New tech card with ingredients, photo, and timers',
      );
  String get addPrepTitle => t('Создать ЗАГОТОВКУ (ПФ)', 'Create PREP (Sub-recipe)');
  String get addPrepSubtitle => t(
        'Соус, бульон, тесто — можно вставлять в другие блюда',
        'Sauce, stock, dough — reusable as an ingredient in dishes',
      );
  String get addImportUrlTitle => t('Импорт по ссылке или из текста', 'Import by URL or text');
  String get addImportUrlSubtitle => t(
        'Бесплатный парсер сайтов + AI-перевод на русский',
        'Free Schema.org/HTML parser + AI fallback & translation',
      );
  String get addSearchOnlineTitle => t('Найти рецепт в интернете', 'Search online');
  String get addSearchOnlineSubtitle => t(
        'Живой поиск TheMealDB + русскоязычный каталог шефа',
        'Live TheMealDB search + curated chef catalog',
      );

  // ==================== DRAWER & UPDATES ====================
  String get driveNotConnected => t('На этом устройстве', 'On this device');
  String get syncActive => t('Синхронизация активна', 'Cloud sync active');
  String get localDbBackup => t('Офлайн · без входа', 'Offline · no sign-in');
  String get synchronization => t('Облако и бэкап', 'Cloud & Backup');
  String get viewHistory => t('История просмотров', 'View history');
  String get advancedFilters => t('Расширенные фильтры', 'Advanced filters');
  String get categoriesAndTags => t('Категории и метки', 'Categories & tags');
  String get nutritionDb => t('Справочник продуктов (БЖУ)', 'Nutrition database');
  String get kitchenTimers => t('Кухонные таймеры', 'Kitchen timers');
  String get settings => t('Настройки', 'Settings');
  String get settingsSubtitle => t(
        'Язык, тема, стиль, облако, база',
        'Language, theme, style, cloud, data',
      );
  String get checkForUpdates => t('Проверить обновления', 'Check for updates');
  String get checkingUpdates => t('Проверка обновлений...', 'Checking for updates...');
  String get updateAvailableBadge => t('Доступно обновление!', 'Update available!');
  String get upToDateMessage => t(
        'У вас установлена последняя версия ChefBook',
        'You are running the latest version of ChefBook',
      );
  String get updateCheckFailed => t(
        'Не удалось проверить обновления. Проверьте подключение к сети.',
        'Could not check for updates. Please check your internet connection.',
      );
  String get updateDialogTitle => t('Доступно обновление ChefBook', 'ChefBook Update Available');
  String get whatsNew => t('Что нового:', "What's new:");
  String get downloadAndInstall => t('Скачать и установить', 'Download & Install');
  String get openDriveFolder => t('Открыть папку ChefBook на Диске', 'Open ChefBook folder on Drive');
  String get iosUpdateHint => t(
        'На iPhone обновления устанавливаются через TestFlight / Xcode. Откройте папку ChefBook на Google Диске для информации о релизе.',
        'On iPhone, install updates via TestFlight or Xcode. Open the ChefBook Google Drive folder for release files.',
      );
  String get webUpdateHint => t(
        'Вы используете веб-версию. Нажмите ниже, чтобы скачать Android APK или открыть папку релизов на Google Диске.',
        'You are on the Web preview. Click below to download the Android APK or open the release folder on Google Drive.',
      );
  String get later => t('Позже', 'Later');
  String get prepShort => t('П/Ф', 'PREP');
  String get prepBadge => t('ЗАГОТОВКА', 'PREP');

  // ==================== SYSTEM CATEGORIES & SORT ====================
  String get allCategory => t('Все', 'All');
  String get allRecipes => t('Все рецепты', 'All recipes');
  String get uncategorized => t('Без категории', 'Uncategorized');

  String categoryName(String id, String fallbackName) {
    if (!isEn) return fallbackName;
    switch (id) {
      case 'cat_prep':
        return 'PREPS';
      case 'cat_mains':
        return 'Mains';
      case 'cat_appetizers':
        return 'Starters';
      case 'cat_soups':
        return 'Soups';
      case 'cat_sauces':
        return 'Sauces';
      case 'cat_desserts':
        return 'Desserts';
      case 'cat_bakery':
        return 'Baking';
      case 'cat_breakfast':
        return 'Breakfast';
      case 'cat_salads':
        return 'Salads';
      case 'cat_sides':
        return 'Sides';
      case 'cat_drinks':
        return 'Drinks';
      default:
        return fallbackName;
    }
  }

  String sortModeLabel(RecipeSortMode mode) {
    switch (mode) {
      case RecipeSortMode.newest:
        return t('Сначала новые', 'Newest first');
      case RecipeSortMode.alphabetical:
        return t('По алфавиту (А–Я)', 'Alphabetical (A–Z)');
      case RecipeSortMode.cookTime:
        return t('По времени готовки', 'By cook time');
      case RecipeSortMode.calories:
        return t('По калорийности', 'By calories');
      case RecipeSortMode.popular:
        return t('По популярности', 'Most viewed');
    }
  }

  String mealTypeLabel(MealType type) {
    switch (type) {
      case MealType.breakfast:
        return t('Завтрак', 'Breakfast');
      case MealType.lunch:
        return t('Обед', 'Lunch');
      case MealType.dinner:
        return t('Ужин', 'Dinner');
      case MealType.prep:
        return t('Заготовки', 'Preps');
    }
  }

  String shoppingDepartmentLabel(String dep) {
    if (!isEn) return dep;
    switch (dep) {
      case 'Овощи и зелень':
        return 'Produce & Herbs';
      case 'Мясо и рыба':
        return 'Meat & Seafood';
      case 'Молочное и яйца':
        return 'Dairy & Eggs';
      case 'Специи и пряности':
        return 'Spices & Seasonings';
      case 'Бакалея и соусы':
        return 'Pantry & Sauces';
      case 'Другое':
        return 'Other';
      default:
        return dep;
    }
  }

  String noteTagLabel(String tag) {
    if (!isEn) return tag;
    switch (tag) {
      case 'Все':
        return 'All';
      case 'Пропорции':
        return 'Ratios';
      case 'Температуры':
        return 'Temperatures';
      case 'Поставщики':
        return 'Suppliers';
      case 'Идеи меню':
        return 'Menu ideas';
      case 'Проработки':
        return 'R&D';
      default:
        return tag;
    }
  }

  // ==================== RECIPES SCREEN ====================
  String get listViewTooltip => t('Вид списком', 'List view');
  String get gridViewTooltip => t('Вид сеткой', 'Grid view');
  String get searchRecipesHint =>
      t('Фильтровать рецепты и продукты...', 'Filter recipes & ingredients...');
  String get sortTooltip => t('Сортировка', 'Sort');
  String get onlyFavoritesTooltip => t('Только избранное', 'Favorites only');
  String get onlyPrepsChip => t('Только ЗАГОТОВКИ', 'PREPS only');
  String upToMinutes(int m) => t('До $m мин', 'Up to $m min');
  String upToKcal(int k) => t('До $k ккал', 'Up to $k kcal');
  String ingredientChip(String ing) => t('Продукт: $ing', 'Ingredient: $ing');
  String get chooseCategory => t('Выберите категорию', 'Choose category');
  String get sortTitle => t('Сортировка', 'Sort by');
  String get resetAll => t('Сбросить всё', 'Reset all');
  String get onlyPrepsTitle => t('Только ЗАГОТОВКИ (полуфабрикаты)', 'PREPS only (sub-recipes)');
  String get onlyPrepsSubtitle =>
      t('Соусы, бульоны, базы и ПФ', 'Sauces, stocks, bases & preps');
  String get containsIngredient => t('Содержит ингредиент', 'Contains ingredient');
  String get containsIngredientHint =>
      t('Например: лосось, мисо, сливки', 'e.g. salmon, miso, cream');
  String get maxCookTime => t('Макс. время готовки', 'Max cook time');
  String get maxCaloriesPerServing =>
      t('Макс. калорийность (на порцию)', 'Max calories (per serving)');
  String get tagsLabel => t('Метки', 'Tags');
  String get applyFilters => t('Применить фильтры', 'Apply filters');
  String get emptyFilteredTitle =>
      t('По заданным фильтрам рецепты не найдены', 'No recipes match these filters');
  String get emptyCatalogTitle =>
      t('Ваша книга рецептов пока пуста', 'Your recipe box is empty');
  String get emptyFilteredSubtitle => t(
        'Попробуйте изменить запрос или сбросить фильтры.',
        'Try changing your search query or resetting filters.',
      );
  String get emptyCatalogSubtitle => t(
        'Создайте техкарту вручную или импортируйте рецепт по ссылке.',
        'Create a tech card manually or import a recipe from a URL.',
      );
  String get resetFilters => t('Сбросить фильтры', 'Reset filters');
  String get addRecipe => t('Добавить рецепт', 'Add recipe');

  // ==================== RECIPE DETAIL & MACROS ====================
  String get recipeNotFound => t('Рецепт не найден', 'Recipe not found');
  String get recipeDeleted => t('Рецепт был удалён.', 'This recipe was deleted.');
  String get cookMode => t('Режим готовки', 'Cook mode');
  String get exitCookMode => t('Выйти из режима готовки', 'Exit cook mode');
  String get cookModeOnMsg => t(
        'Режим готовки включён: крупный шрифт шагов и фокус на кухне',
        'Cook mode enabled: larger step font for hands-busy cooking',
      );
  String get cookModeOffMsg => t('Режим готовки выключен', 'Cook mode disabled');
  String get favoriteTooltip => t('Избранное', 'Favorite');
  String get editTooltip => t('Редактировать', 'Edit');
  String get duplicateCard => t('Дублировать техкарту', 'Duplicate recipe');
  String get shareText => t('Поделиться текстом', 'Share as text');
  String get deleteRecipe => t('Удалить рецепт', 'Delete recipe');
  String copyCreatedMsg(String title) =>
      t('Создана копия «$title»', 'Created copy "$title"');
  String get toShopping => t('В покупки', 'To shopping');
  String get toCalendar => t('В календарь', 'To calendar');
  String get share => t('Поделиться', 'Share');
  String get scalerHeader => t('ПЕРЕСЧЁТ ТЕХКАРТЫ', 'LIVE TECH-CARD SCALER');
  String get byServings => t('По порциям', 'By servings');
  String get byWeightGrams => t('По весу (г)', 'By weight (g)');
  String get tapForExactInput => t('Нажмите для точного ввода', 'Tap for exact input');
  String get baseMultiplier => t('×1 (база)', '×1 (base)');
  String get targetWeightTitle => t('Целевой вес выхода (г)', 'Target yield weight (g)');
  String get servingsCountTitle => t('Количество порций', 'Number of servings');
  String get recalculate => t('Пересчитать', 'Recalculate');
  String get macrosTitle => t('БЖУ и калорийность', 'Macros & Calories');
  String get editMacrosManualTooltip => t('Задать БЖУ вручную', 'Set macros manually');
  String get per100g => t('На 100 г', 'Per 100g');
  String get perServing => t('Порция', 'Serving');
  String get totalYield => t('Весь выход', 'Total');
  String get kcalLabel => t('Ккал', 'kcal');
  String get kcalUnit => t('ккал', 'kcal');
  String get proteinLabel => t('Белки', 'Protein');
  String get fatLabel => t('Жиры', 'Fat');
  String get carbsLabel => t('Углев.', 'Carbs');
  String get pShort => t('Б', 'P');
  String get fShort => t('Ж', 'F');
  String get cShort => t('У', 'C');
  String get gUnit => t('г', 'g');
  String get manualBadge => t('Вручную', 'Manual');
  String yieldLine(String weightStr, int shrinkagePct) {
    final shrink = shrinkagePct != 0
        ? (isEn
            ? ' (${shrinkagePct > 0 ? '+' : ''}$shrinkagePct% vs raw)'
            : ' (${shrinkagePct > 0 ? '+' : ''}$shrinkagePct% к брутто)')
        : '';
    return isEn ? 'Yield: ~$weightStr$shrink' : 'Выход: ~$weightStr$shrink';
  }

  String get addWeightsForYield => t(
        'Добавьте граммовки для расчёта выхода',
        'Add ingredient weights to calculate yield',
      );
  String get circularSubRecipeWarning => t(
        '⚠ Обнаружена циклическая ссылка во вложенных заготовках.',
        '⚠ Circular reference detected in nested sub-recipes.',
      );
  String unmatchedNutritionWarning(int count, String sample) => isEn
      ? 'Missing macros ($count): $sample'
      : 'Не учтён БЖУ ($count): $sample';
  String get specifyAction => t('Указать', 'Specify');
  String ingredientsHeader(int count) =>
      t('ИНГРЕДИЕНТЫ ($count)', 'INGREDIENTS ($count)');
  String get clearChecks => t('Сбросить галки', 'Clear checks');
  String get noIngredientsYet =>
      t('Ингредиенты пока не указаны.', 'No ingredients added yet.');
  String subRecipeTapHint(String countStr, String amountText) => isEn
      ? '↳ $countStr · tap badge to open scaled to $amountText'
      : '↳ $countStr · тап по бейджу откроет на $amountText';
  String stepsHeader(String stepsStr) =>
      t('ПРИГОТОВЛЕНИЕ ($stepsStr)', 'PREPARATION ($stepsStr)');
  String get noStepsYet =>
      t('Шаги приготовления пока не добавлены.', 'No preparation steps yet.');
  String stepLabel(int num) => t('Шаг $num', 'Step $num');
  String startTimerBtn(String time) =>
      t('$time · Запустить таймер', '$time · Start timer');
  String get timerDoneRepeat => t('Готово! Повторить', 'Done! Repeat');
  String runningTimerBtn(String time, bool isRunning) => isEn
      ? '$time · ${isRunning ? 'Pause' : 'Resume'}'
      : '$time · ${isRunning ? 'Пауза' : 'Продолжить'}';
  String get addToShoppingTitle =>
      t('Добавить в список покупок', 'Add to shopping list');
  String addToShoppingSubtitle(String mult) => isEn
      ? 'Current scale ×$mult applied. Uncheck items you already have.'
      : 'Учтён текущий масштаб ×$mult. Снимите галки с продуктов, которые уже есть на кухне.';
  String addedToShoppingMsg(int count) =>
      t('Добавлено в покупки: $count поз.', 'Added to shopping list: $count items');
  String get scheduleInCalendar => t('Запланировать в календарь', 'Schedule in calendar');
  String get optionalComment => t('Комментарий (опционально)', 'Note (optional)');
  String get optionalCommentHint => t(
        'Напр.: поставить мариноваться заранее',
        'e.g. marinate overnight',
      );
  String scheduledMsg(String title, String meal) =>
      t('«$title» добавлен в календарь ($meal)', '"$title" scheduled ($meal)');
  String get resolveNutritionTitle => t('Уточнить КБЖУ продуктов', 'Resolve ingredient macros');
  String calcViaAi(String provider) =>
      t('Рассчитать через $provider', 'Estimate via $provider');
  String aiNutritionUpdated(int count) => t(
        'AI дополнил КБЖУ для $count продуктов',
        'AI filled macros for $count ingredients',
      );
  String get aiNutritionFailed =>
      t('Не удалось получить КБЖУ через AI', 'Failed to fetch macros via AI');
  String get tapToSetPer100g =>
      t('Нажмите, чтобы задать КБЖУ на 100 г', 'Tap to set macros per 100g');
  String get manualMacrosPer100g => t('Ручное КБЖУ на 100 г', 'Manual macros per 100g');
  String get autoCalc => t('Авторасчёт', 'Auto');
  String get saveToDb => t('Сохранить в базу', 'Save to DB');
  String get deleteConfirmTitle => t('Удалить рецепт?', 'Delete recipe?');
  String deleteConfirmBody(String title) => t(
        'Техкарта «$title» будет удалена из каталога и календаря.',
        '"$title" will be removed from your catalog and calendar.',
      );
  String get recipeCopiedToClipboard =>
      t('Текст техкарты скопирован в буфер', 'Recipe copied to clipboard');

  // ==================== TIMERS ====================
  String get timerDoneBanner => t('ГОТОВО!', 'DONE!');
  String timerFinishedSnack(String label, String? recipeTitle) => isEn
      ? 'Timer finished: $label${recipeTitle != null ? ' ($recipeTitle)' : ''}'
      : 'Таймер завершён: $label${recipeTitle != null ? ' ($recipeTitle)' : ''}';
  String get addOneMinShort => t('+1м', '+1m');
  String get addOneMin => t('+1 мин', '+1 min');
  String get pause => t('Пауза', 'Pause');
  String get start => t('Старт', 'Start');
  String get deleteTimerTooltip => t('Удалить таймер', 'Remove timer');
  String kitchenTimersCount(int n) =>
      t('Кухонные таймеры ($n)', 'Kitchen timers ($n)');
  String get newItem => t('Новый', 'New');
  String get noActiveTimers => t(
        'Нет активных таймеров. Запустите пресет выше или таймер из шага рецепта.',
        'No active timers. Start a preset above or launch one from a recipe step.',
      );
  String get newTimerTitle => t('Новый таймер', 'New timer');
  String get defaultTimerName => t('Кухонный таймер', 'Kitchen timer');
  String get processNameLabel => t('Название процесса', 'Timer label');
  String get minutesLabel => t('Минуты', 'Minutes');
  String get secondsLabel => t('Секунды', 'Seconds');
  String get launch => t('Запустить', 'Start');

  // ==================== CALENDAR ====================
  String get today => t('Сегодня', 'Today');
  String get sendWeekToShoppingTooltip =>
      t('Отправить неделю в список покупок', 'Send week to shopping list');
  String get prevWeek => t('Предыдущая неделя', 'Previous week');
  String get nextWeek => t('Следующая неделя', 'Next week');
  String dayDishesCount(String dateStr, int count) => isEn
      ? '$dateStr · $count ${count == 1 ? 'dish' : 'dishes'}'
      : '$dateStr · $count блюд';
  String get addPrepSlot => t('Заготовка', 'Prep');
  String get addDishSlot => t('Блюдо', 'Dish');
  String get nothingPlannedYet =>
      t('Пока ничего не запланировано', 'Nothing scheduled yet');
  String get removeFromPlan => t('Убрать из плана', 'Remove from plan');
  String get servingsColon => t('Порций:', 'Servings:');
  String get shiftNoteLabel =>
      t('Заметка к смене (опционально)', 'Shift note (optional)');
  String get scheduleBtn => t('Запланировать', 'Schedule');
  String get toShoppingListTitle => t('В список покупок', 'Send to shopping list');
  String get toShoppingListBody => t(
        'Собрать ингредиенты всех запланированных блюд и просуммировать одинаковые продукты?',
        'Collect ingredients from all planned dishes and merge duplicates?',
      );
  String forDateBtn(String dateStr) => t('За $dateStr', 'For $dateStr');
  String get forWholeWeekBtn => t('За всю неделю', 'Whole week');
  String get noPlannedDishesInRange => t(
        'За выбранный период нет запланированных блюд',
        'No dishes planned in the selected range',
      );

  // ==================== SHOPPING LIST ====================
  String shoppingListTitle(int count) =>
      t('Список покупок ($count)', 'Shopping list ($count)');
  String get groupingTooltip => t('Группировка', 'Group by');
  String get groupByDepartment => t('По отделам магазина', 'By store aisle');
  String get groupByRecipe => t('По рецептам', 'By recipe');
  String get shareListTooltip => t('Поделиться списком', 'Share list');
  String get quickAddShoppingHint => t(
        '+ Продукт (напр.: Сливки 33% — 500 мл)',
        '+ Item (e.g. Heavy cream 500 ml)',
      );
  String get shoppingEmptyTitle => t('Список покупок пуст', 'Shopping list is empty');
  String get shoppingEmptySubtitle => t(
        'Добавляйте продукты вручную сверху или прямо из техкарты рецепта и календаря.',
        'Add items above or send ingredients directly from a recipe or the calendar.',
      );
  String get manuallyAdded => t('Добавлено вручную', 'Added manually');
  String purchasedHeader(int count) => t('КУПЛЕНО ($count)', 'PURCHASED ($count)');
  String get clearChecked => t('Очистить купленное', 'Clear purchased');
  String get amountLabel => t('Количество', 'Amount');
  String get unitLabel => t('Ед. изм.', 'Unit');
  String get shoppingCopiedMsg =>
      t('Список покупок скопирован в буфер', 'Shopping list copied to clipboard');

  // ==================== NOTES ====================
  String get chefNotesTitle => t('Заметки шефа', 'Chef notes');
  String get searchNotesHint => t('Поиск по заметкам...', 'Search notes...');
  String get closeSearch => t('Закрыть поиск', 'Close search');
  String get noteFab => t('Заметка', 'Note');
  String get noNotesYet => t('Заметок пока нет', 'No notes yet');
  String get noNotesSubtitle => t(
        'Записывайте пропорции, проработки, контакты поставщиков и идеи сезонного меню.',
        'Save ratios, R&D notes, supplier contacts, and seasonal menu ideas.',
      );
  String get untitled => t('Без заголовка', 'Untitled');
  String get newNote => t('Новая заметка', 'New note');
  String get editNote => t('Редактировать заметку', 'Edit note');
  String get pin => t('Закрепить', 'Pin');
  String get unpin => t('Открепить', 'Unpin');
  String get titleLabel => t('Заголовок', 'Title');
  String get noteTitleHint =>
      t('Например: Пропорции бисквита', 'e.g. Sponge cake ratios');
  String get noteBodyLabel => t('Текст заметки', 'Note content');
  String get colorLabel => t('Цвет:', 'Color:');
  String get saveNote => t('Сохранить заметку', 'Save note');

  // ==================== SYNC & BACKUP ====================
  String get syncAndBackupTitle => t('Синхронизация и бэкап', 'Sync & Backup');
  String get primarySyncHeader => t(
        'СИНХРОНИЗАЦИЯ ЧЕРЕЗ GOOGLE ДИСК / ФАЙЛЫ (РАБОТАЕТ СРАЗУ)',
        'GOOGLE DRIVE / FILES SYNC (WORKS OUT OF THE BOX)',
      );
  String get saveToDriveFilesTitle =>
      t('Сохранить базу в Google Диск / Файлы', 'Save backup to Google Drive / Files');
  String get saveToDriveFilesSubtitle => t(
        'Открывает системный выбор папки (Android Google Диск / iOS Файлы / Web загрузка)',
        'Opens native save dialog (Android Google Drive / iOS Files / Web download)',
      );
  String get shareBackupFileTitle =>
      t('Отправить файл в Google Диск / Share', 'Share backup file to Google Drive');
  String get shareBackupFileSubtitle => t(
        'Альтернативный экспорт через системное меню «Поделиться»',
        'Alternative export via system Share sheet',
      );
  String get restoreAndMergeTitle =>
      t('Загрузить и объединить с Google Диска', 'Restore & merge from Google Drive / File');
  String get restoreAndMergeSubtitle => t(
        'Выберите chefbook_backup.json — умное слияние LWW или полная замена',
        'Pick chefbook_backup.json — smart LWW merge or full replace',
      );
  String get openChefBookDriveFolder =>
      t('Открыть папку ChefBook на Google Диске', 'Open ChefBook folder on Google Drive');
  String get clipboardBackupTitle =>
      t('Скопировать / вставить JSON-бэкап', 'Copy / paste JSON backup');
  String get clipboardBackupSubtitle => t(
        'Мгновенный перенос через буфер обмена между Android, iPhone и Web',
        'Instant transfer via clipboard between Android, iPhone & Web',
      );
  String get backupSavedMsg =>
      t('Резервная копия JSON сохранена', 'JSON backup saved');
  String get backupCancelledMsg => t('Сохранение отменено', 'Save cancelled');
  String get restoreModeTitle => t('Режим восстановления', 'Restore mode');
  String get restoreModeBody => t(
        'Объединить рецепты из бэкапа с текущими (умное слияние LWW по дате изменения) или полностью заменить базу?',
        'Merge recipes from backup with current data (smart LWW timestamp merge) or completely replace the local database?',
      );
  String get fullReplace => t('Полная замена', 'Full replace');
  String get mergeAction => t('Объединить (LWW)', 'Merge (LWW)');
  String get oauthSyncHeader => t(
        'ПРЯМАЯ ОБЛАЧНАЯ СИНХРОНИЗАЦИЯ (GOOGLE DRIVE API OAUTH)',
        'DIRECT CLOUD SYNC (GOOGLE DRIVE API OAUTH)',
      );
  String get googleDrive => t('Google Диск', 'Google Drive');
  String get accountNotConnected => t('Аккаунт не подключён', 'Not signed in');
  String get connectedBadge => t('Подключено', 'Connected');
  String get offlineBadge => t('Офлайн', 'Offline');
  String get syncing => t('Синхронизация...', 'Syncing...');
  String get syncNow => t('Синхронизировать сейчас', 'Sync now');
  String get disconnect => t('Отключить', 'Sign out');
  String get signInGoogle => t('Войти через Google', 'Sign in with Google');
  String get oauthSetupTitle =>
      t('Настройка Google Drive OAuth (Package ID + SHA-1)', 'Google Drive OAuth Setup (Package ID + SHA-1)');
  String get oauthSetupSubtitle => t(
        'Параметры для Google Cloud Console, имя папки и Web Client ID',
        'Google Cloud Console credentials, folder name & Web Client ID',
      );
  String get driveFolderNameLabel =>
      t('Имя папки на Google Диске', 'Google Drive folder name');
  String get appDataFolderTitle => t('Скрытая папка appDataFolder', 'Hidden appDataFolder');
  String get appDataFolderSubtitle =>
      t('Иначе создаётся видимая папка ChefBook', 'Otherwise creates visible ChefBook folder');
  String get webClientIdLabel =>
      t('Google OAuth Client ID (для Web)', 'Google OAuth Client ID (for Web)');
  String get saveDriveParams => t('Сохранить параметры Drive', 'Save Drive settings');
  String get driveParamsSaved =>
      t('Параметры Google Drive сохранены', 'Google Drive settings saved');
  String get oauthInstructions => t(
        'Как включить прямой вход через Google (если нужна автосинхронизация в 1 тап):\n'
        '1. Откройте Google Cloud Console → APIs & Services → включите «Google Drive API».\n'
        '2. Создайте OAuth 2.0 Client ID (Android) и вставьте Package ID и SHA-1, указанные выше.\n'
        '3. Без OAuth вы можете в любой момент пользоваться сохранением и слиянием файла Google Диска в верхнем блоке — оно работает сразу!',
        'How to enable 1-tap direct Google Sign-In:\n'
        '1. Open Google Cloud Console → APIs & Services → enable "Google Drive API".\n'
        '2. Create an Android OAuth 2.0 Client ID with the Package ID and SHA-1 shown above.\n'
        '3. Without OAuth, use the primary Google Drive / Files backup & LWW merge above — it works immediately!',
      );
  String get jsonTextTransfer => t('Перенос через JSON-текст', 'Transfer via JSON text');
  String get copyCurrentDbJson =>
      t('Скопировать текущую базу (JSON)', 'Copy current database (JSON)');
  String get jsonCopiedMsg =>
      t('JSON-бэкап скопирован в буфер обмена', 'JSON backup copied to clipboard');
  String get pasteBackupJsonLabel =>
      t('Вставьте JSON-бэкап для восстановления', 'Paste JSON backup to restore');
  String get importFromTextBtn => t('Импортировать из текста', 'Import from text');

  // ==================== SETTINGS ====================
  String get appearanceHeader => t('ВНЕШНИЙ ВИД И ЯЗЫК', 'APPEARANCE & LANGUAGE');
  String get themeTitle => t('Тема оформления', 'Theme');
  String get defaultGridTitle => t('Сетка карточек по умолчанию', 'Grid view by default');
  String get defaultGridSubtitle => t(
        'Вкл — 2-колоночная сетка, Выкл — подробный список с БЖУ',
        'On — 2-column grid, Off — detailed list with macros',
      );
  String get updatesHeader => t('ОБНОВЛЕНИЯ ПРИЛОЖЕНИЯ', 'APP UPDATES');
  String get autoCheckUpdatesTitle =>
      t('Автоматически проверять обновления', 'Auto-check for updates');
  String get autoCheckUpdatesSubtitle => t(
        'Тихая проверка новой версии ChefBook при запуске (не мешает работе офлайн)',
        'Silent background check on launch (fails silently when offline)',
      );
  String get aiHeader => t('AI-ПАРСЕР, ПЕРЕВОД И КБЖУ', 'AI PARSER, TRANSLATION & MACROS');
  String get aiDescription => t(
        'Бесплатный парсер (Schema.org / HTML) работает всегда без ключа. '
        'API-ключ подключается как AI-фолбэк для сложных сайтов, перевода иностранных рецептов на русский и дорасчёта редких продуктов.',
        'The free Schema.org/HTML parser always works without a key. '
        'Add an API key for AI fallback on complex websites, auto-translation, and rare ingredient macros.',
      );
  String get aiModelLabel => t('Модель AI', 'AI Model');
  String get saveKey => t('Сохранить ключ', 'Save key');
  String get aiSavedMsg => t('Настройки AI сохранены', 'AI settings saved');
  String get testBtn => t('Проверить', 'Test');
  String get testingBtn => t('Проверка...', 'Testing...');
  String get autoTranslateTitle =>
      t('Автоперевод при импорте', 'Auto-translate on import');
  String get autoTranslateSubtitle => t(
        'Автоматически переводить иностранные рецепты на русский при импорте',
        'Automatically translate foreign recipes to English on import',
      );
  String get catalogDbHeader => t('КАТАЛОГ И БАЗА ДАННЫХ', 'CATALOG & DATABASE');
  String get manageCategoriesTags =>
      t('Управление категориями и метками', 'Manage categories & tags');
  String get nutritionDbSubtitle =>
      t('160+ продуктов + пользовательские', '160+ foods + custom entries');
  String get resetDemoTitle =>
      t('Восстановить стартовые демо-рецепты', 'Restore starter demo recipes');
  String get resetDemoSubtitle => t(
        'Сбросит базу к 8 исходным техкартам шефа (включая 3 заготовки)',
        'Resets database to the 8 starter chef recipes (including 3 preps)',
      );
  String get resetDemoDialogTitle => t('Сбросить на демо-данные?', 'Reset to demo data?');
  String get resetDemoDialogBody => t(
        'Все пользовательские рецепты и заметки будут заменены стартовым набором ChefBook.',
        'All custom recipes and notes will be replaced with the starter ChefBook set.',
      );
  String get demoRestoredMsg =>
      t('Стартовые рецепты восстановлены', 'Starter recipes restored');

  // ==================== HISTORY, CATEGORIES, NUTRITION DB ====================
  String get historyEmptyTitle => t('История просмотров пуста', 'View history is empty');
  String get historyEmptySubtitle => t(
        'Открытые рецепты и заготовки будут автоматически появляться здесь.',
        'Opened recipes and preps will automatically appear here.',
      );
  String categoriesTab(int n) => t('Категории ($n)', 'Categories ($n)');
  String tagsTab(int n) => t('Метки ($n)', 'Tags ($n)');
  String categoryCountSubtitle(int count, bool isSystem) => isEn
      ? 'Recipes: $count${isSystem ? ' · system' : ''}'
      : 'Рецептов: $count${isSystem ? ' · системная' : ''}';
  String get newCategory => t('Новая категория', 'New category');
  String get editCategory => t('Изменить категорию', 'Edit category');
  String get newTag => t('Новая метка', 'New tag');
  String get editTag => t('Изменить метку', 'Edit tag');
  String get nameLabel => t('Название', 'Name');
  String get tagNameLabel => t('Название метки', 'Tag name');
  String get iconLabel => t('Иконка', 'Icon');
  String nutritionDbTitle(int n) => t('База продуктов ($n)', 'Food database ($n)');
  String get customProductFab => t('Свой продукт', 'Custom food');
  String get searchProductHint =>
      t('Поиск продукта (RU / EN)...', 'Search ingredient (RU / EN)...');
  String myProductsHeader(int n) => t('МОИ ПРОДУКТЫ ($n)', 'MY CUSTOM FOODS ($n)');
  String get addCustomProductTitle =>
      t('Добавить свой продукт (на 100 г)', 'Add custom ingredient (per 100g)');
  String get productNameLabel => t('Название продукта', 'Ingredient name');
  String get caloriesKcalLabel => t('Калории (ккал)', 'Calories (kcal)');

  // ==================== IMPORT & SEARCH ====================
  String get importSearchTitle => t('Импорт и поиск рецептов', 'Import & Search Recipes');
  String get tabByUrl => t('По ссылке', 'By URL');
  String get tabFromText => t('Из текста', 'From Text');
  String get tabWebSearch => t('Поиск', 'Search');
  String get pasteUrlHeading => t(
        'Вставьте ссылку на рецепт (любой сайт и язык)',
        'Paste a recipe URL (any website or language)',
      );
  String get pasteUrlDesc => t(
        'Сначала запускается бесплатный локальный парсер (Schema.org / HTML), затем при необходимости — AI-фолбэк и перевод.',
        'Runs the free local parser (Schema.org / HTML) first, with optional AI fallback and translation.',
      );
  String get pasteBtn => t('Вставить', 'Paste');
  String get translateToRuSwitch =>
      t('Перевести на русский (AI)', 'Translate to English (AI)');
  String get extractRecipeBtn => t('Извлечь рецепт', 'Extract recipe');
  String get extractingRecipeBtn => t('Извлечение рецепта...', 'Extracting recipe...');
  String get parseLog => t('Лог разбора:', 'Parser log:');
  String get pasteUrlSnack =>
      t('Вставьте URL страницы с рецептом', 'Paste a recipe page URL');
  String get pasteTextHeading =>
      t('Вставьте скопированный текст рецепта', 'Paste copied recipe text');
  String get pasteTextDesc => t(
        'Работает на 100% везде (даже если сайт закрыт от парсинга или без интернета). Автоматически разбивает ингредиенты, граммовки и таймеры.',
        'Works 100% offline even on bot-protected sites. Automatically parses ingredients, weights, and timers.',
      );
  String get parseIntoCardBtn => t('Разобрать в техкарту', 'Parse into recipe');
  String get webSearchHint => t(
        'Например: лосось, паста, шоколад, суп...',
        'e.g. salmon, pasta, chocolate, soup...',
      );
  String get findBtn => t('Найти', 'Search');
  String get randomRecipeChip => t('Случайный рецепт', 'Random recipe');
  String get nothingFoundSearch => t(
        'Ничего не найдено. Попробуйте другой запрос (например: «Лосось», «Курица», «Паста»).',
        'Nothing found. Try another query (e.g. Salmon, Chicken, Pasta).',
      );
  String get importBtn => t('Импортировать', 'Import');
  String get translateAndImportBtn => t('Перевести и импорт.', 'Translate & import');
  String get portalsHint => t(
        'Быстрый поиск на кулинарных порталах (скопируйте URL и вставьте во вкладку «По ссылке»):',
        'Quick search on cooking portals (copy the recipe URL and paste it in the "By URL" tab):',
      );
  String importedSnack(String title) =>
      t('Импортировано: «$title»', 'Imported: "$title"');
  String savedSnack(String title) => t('Сохранено: «$title»', 'Saved: "$title"');
  String get toEditorBtn => t('В редактор', 'Edit draft');

  // ==================== RECIPE EDITOR ====================
  String get editRecipeTitle => t('Редактировать техкарту', 'Edit recipe');
  String get newRecipeTitle => t('Новая техкарта', 'New recipe');
  String get removePhoto => t('Убрать фото', 'Remove photo');
  String get galleryFile => t('Галерея / Файл', 'Gallery / File');
  String get camera => t('Камера', 'Camera');
  String get photoUrlBtn => t('URL фото', 'Photo URL');
  String get placeholderColor => t('Цвет заглушки:', 'Cover gradient:');
  String get recipeNameRequired => t('Название рецепта *', 'Recipe title *');
  String get recipeNameHint => t(
        'Например: Баклажан мисо или Соус Демиглас',
        'e.g. Miso Glazed Eggplant or Demi-glace',
      );
  String get enterRecipeName => t('Введите название рецепта', 'Enter a recipe title');
  String get descriptionLabel =>
      t('Описание, подача и заметки шефа', 'Description, plating & chef notes');
  String get descriptionHint => t(
        'Текстура, температура отпуска, сроки хранения...',
        'Texture, serving temp, shelf life...',
      );
  String get isPrepSwitchTitle =>
      t('Это ЗАГОТОВКА (полуфабрикат / ПФ)', 'This is a PREP (sub-recipe)');
  String get isPrepSwitchSubtitle => t(
        'Можно вкладывать как ингредиент в другие рецепты с автопересчётом КБЖУ и веса',
        'Can be embedded as an ingredient in other recipes with automatic macro & weight scaling',
      );
  String get prepTimeLabel => t('Подготовка', 'Prep');
  String get cookTimeLabel => t('Готовка', 'Cook');
  String get servingsFieldLabel => t('Порции', 'Servings');
  String get yieldFieldLabel => t('Выход', 'Yield');
  String get autoHint => t('авто', 'auto');
  String get categoriesLabel => t('Категории', 'Categories');
  String get addSubRecipeBtn => t('+ Заготовка', '+ Prep');
  String get addIngredientBtn => t('Добавить ингредиент', 'Add ingredient');
  String get addStepBtn => t('Добавить шаг', 'Add step');
  String get manualNutritionSwitch =>
      t('Указать КБЖУ на 100 г вручную', 'Override macros per 100g manually');
  String get manualNutritionSubtitle => t(
        'Иначе рассчитывается автоматически из ингредиентов и заготовок',
        'Otherwise calculated automatically from ingredients & preps',
      );
  String get sourceUrlLabel => t('Источник (URL)', 'Source URL');
  String ingredientNumber(int n) => t('Ингредиент $n', 'Ingredient $n');
  String get ingredientNameHint => t('Название продукта', 'Ingredient name');
  String get qtyShortLabel => t('Кол-во', 'Qty');
  String get unitShortLabel => t('Ед.', 'Unit');
  String get noteFieldLabel => t('Уточнение', 'Note');
  String get noteFieldHint => t('кубик, t°...', 'diced, temp...');
  String get stepInstructionHint =>
      t('Опишите технологический процесс...', 'Describe the cooking step...');
  String get timerColon => t('Таймер:', 'Timer:');
  String get chefTipLabel => t('Совет шефа (опционально)', 'Chef tip (optional)');

  // ==================== v1.2.0: ONBOARDING ====================
  String get skip => t('Пропустить', 'Skip');
  String get next => t('Далее', 'Next');
  String get getStarted => t('Начать', 'Get Started');
  String get onboardingWelcomeTitle =>
      t('Добро пожаловать в ChefBook', 'Welcome to ChefBook');
  String get onboardingWelcomeSubtitle => t(
        'Ваша кулинарная книга и техкарты — дома и на кухне',
        'Your personal recipe book & chef tech cards — at home or on the line',
      );
  String get onboardingAppearance => t('Оформление', 'Appearance');
  String get onboardingStorageTitle =>
      t('Где хранить ваши рецепты?', 'Where should we store your recipes?');
  String get onboardingStorageSubtitle => t(
        'Вы всегда сможете переключить хранилище позже в разделе «Облако и бэкап».',
        'You can switch storage anytime later in Cloud & Backup.',
      );
  String get storageLocalTitle => t('На этом устройстве', 'On this device');
  String get storageLocalDesc => t(
        'Работает офлайн без входа. Облако можно включить позже.',
        'Works offline without sign-in. You can enable cloud anytime.',
      );
  String get storageGoogleDriveTitle => t('Google Диск', 'Google Drive');
  String get storageGoogleDriveDesc => t(
        'Синхронизация между Android и iPhone через ваш Google Диск.',
        'Sync across Android & iPhone using your own Google Drive.',
      );
  String get storageICloudTitle => t('Apple iCloud', 'Apple iCloud');
  String get storageICloudDescIos => t(
        'Автоматическая синхронизация через ваш Apple ID.',
        'Automatic sync via your Apple ID.',
      );
  String get storageICloudDescOther => t(
        'Доступно на iPhone и iPad.',
        'Available on iPhone and iPad.',
      );
  String get onboardingPrivacyNote => t(
        'Ваши рецепты принадлежат только вам. ChefBook не хранит их на чужих серверах.',
        'Your recipes belong only to you. ChefBook never stores them on third-party servers.',
      );
  String get onboardingStyleTitle => t('Ваш стиль готовки', 'Your cooking style');
  String get onboardingStyleSubtitle => t(
        'Подстроим интерфейс под вас. Переключить режим можно в Настройках.',
        'We will tailor recipe cards for you. Switch anytime in Settings.',
      );
  String get cookingModeProTitle => t('Шеф / Профи', 'Chef / Pro');
  String get cookingModeProDesc => t(
        'Техкарты, заготовки (П/Ф), % потерь (Брутто/Нетто), КБЖУ и таймеры.',
        'Tech cards, preps (sub-recipes), Brutto/Netto losses, macros & timers.',
      );
  String get cookingModeHomeTitle => t('Домашняя кухня', 'Home Kitchen');
  String get cookingModeHomeDesc => t(
        'Чистые рецепты, порции, покупки и календарь без лишних цифр.',
        'Clean recipes, servings, shopping list & meal calendar with zero clutter.',
      );

  // ==================== v1.2.0: DISCOVER SCREEN ====================
  String get discoverTitle => t('Обзор', 'Discover');
  String get discoverSearchHint => t(
        'Найти блюдо, соус или ингредиент...',
        'Search dishes, sauces or ingredients...',
      );
  String get importUrlTooltip => t('Импорт по ссылке', 'Import URL');
  String get saveToMyRecipes => t('В мою книгу', 'Save to My Recipes');
  String get savedInMyRecipes => t('В вашей книге', 'Saved');
  String get searchOnlinePrompt =>
      t('Искать также в интернете', 'Also search online');
  String get onlineResultsHeader =>
      t('РЕЗУЛЬТАТЫ ИЗ ИНТЕРНЕТА', 'ONLINE RESULTS');
  String get curatedResultsHeader =>
      t('ПОДБОРКИ CHEFBOOK', 'CHEFBOOK COLLECTIONS');
  String get discoverComingSoonTitle => t(
        'Шефы и авторские сборники — скоро',
        'Chefs & Pro Collections — Coming Soon',
      );
  String get discoverComingSoonBody => t(
        'Скоро здесь появятся личные страницы шеф-поваров, проверенные ресторанные сборники и интерактивные курсы с живым пересчётом.',
        'Personal chef pages, curated restaurant collections, and interactive courses with live scaling are coming soon.',
      );

  // ==================== v1.2.0: ZERO-JARGON CLOUD & SETTINGS ====================
  String get cloudAndBackupTitle => t('Облако и бэкап', 'Cloud & Backup');
  String get cloudActiveStorageHeader =>
      t('ГДЕ ХРАНЯТСЯ РЕЦЕПТЫ', 'ACTIVE STORAGE');
  String get cloudFileTransferHeader =>
      t('ПЕРЕНОС ФАЙЛА БАЗЫ (.CHEFBOOK)', 'BACKUP FILE TRANSFER (.CHEFBOOK)');
  String get saveCopyToDriveFiles => t(
        'Сохранить копию в Google Диск / Файлы',
        'Save backup to Google Drive / Files',
      );
  String get saveCopyToDriveFilesSub => t(
        'Сохранит все рецепты, фото и заметки в один файл .chefbook',
        'Saves all recipes, photos & notes into one .chefbook file',
      );
  String get loadAndMergeFromFile => t(
        'Загрузить и объединить из файла',
        'Load & merge from file',
      );
  String get loadAndMergeFromFileSub => t(
        'Поддерживает файлы .chefbook и .json с любого устройства',
        'Supports .chefbook and .json backup files from any device',
      );
  String get shareBookFile => t('Отправить копию книги', 'Share backup copy');
  String get shareBookFileSub => t(
        'Через Telegram, почту, AirDrop или Google Диск',
        'Via Telegram, Email, AirDrop or Google Drive',
      );
  String get mergeAllRecipesBtn =>
      t('Объединить все рецепты', 'Merge all recipes');
  String get replaceCurrentDbBtn =>
      t('Заменить текущую базу', 'Replace current database');
  String friendlyMergeBody(int fileRecipes, int localRecipes) => isEn
      ? 'Found $fileRecipes recipes in the file and $localRecipes on this device. Merge them together without losing anything, or replace your current database?'
      : 'В файле найдено рецептов: $fileRecipes, на устройстве: $localRecipes. Объединить всё без потерь или заменить текущую базу?';
  String get settingsGeneralHeader => t('ОСНОВНЫЕ', 'GENERAL');
  String get settingsAdvancedHeader => t('РАСШИРЕННЫЕ', 'ADVANCED');
  String get settingsAboutHeader => t('О ПРИЛОЖЕНИИ', 'ABOUT');
  String get settingsDeveloperHeader => t('ДЛЯ РАЗРАБОТЧИКОВ', 'DEVELOPER TOOLS');
  String get cookingStyleLabel => t('Стиль готовки', 'Cooking style');
  String get replayOnboardingTitle =>
      t('Повторить знакомство', 'Replay onboarding');
  String get replayOnboardingSubtitle => t(
        'Открыть быструю настройку языка, хранилища и стиля',
        'Re-open quick setup for language, storage & cooking style',
      );
  String get byokAiTitle => t('Свой AI-ключ (для продвинутых)', 'Custom AI Key (BYOK)');
  String get byokAiSubtitle => t(
        'Опционально: Gemini или OpenAI для автоперевода и редких сайтов',
        'Optional: Gemini or OpenAI key for auto-translation & complex sites',
      );
  String get appVersionLabel => t('Версия приложения', 'App Version');
  String get devModeEnabledMsg =>
      t('Режим разработчика включён', 'Developer mode enabled');
  String get devModeDisabledMsg =>
      t('Режим разработчика выключен', 'Developer mode disabled');
  String devModeTapCountdown(int remaining) => isEn
      ? '$remaining more taps to toggle developer mode...'
      : 'Ещё $remaining нажатия до режима разработчика...';
  String get customManifestUrlLabel =>
      t('URL манифеста обновлений (version.json)', 'Custom update manifest URL (version.json)');

  // ==================== v1.2.0: CHEF OS PRO FOUNDATIONS ====================
  String get screenAwakePill => t('Экран не гаснет', 'Screen awake');
  String get undo => t('Отменить', 'Undo');
  String shoppingDeletedSnack(String name) =>
      t('Удалено: $name', 'Removed: $name');
  String get coldLossLabel => t('Отход (Брутто→Нетто) %', 'Cold loss (Trim) %');
  String get hotLossLabel => t('Ужарка / привар %', 'Cook loss / gain %');
  String get lossesPresetsLabel => t('Пресеты потерь:', 'Loss presets:');
  String get presetVegPeel => t('Очистка овощей 20%', 'Veg peel 20%');
  String get presetMeatFry => t('Жарка мяса 28%', 'Meat sear 28%');
  String get presetGrainBoil => t('Варка крупы −150%', 'Boil grains −150%');
  String get bruttoLabel => t('Брутто', 'Gross');
  String get nettoLabel => t('Нетто', 'Net');
  String get cookedYieldLabel => t('Выход', 'Yield');
  String get chefTechCardTitle => t('Техкарта', 'Tech Card');
  String get homeRecipeTitle => t('Рецепт', 'Recipe');
  String get expandMacrosHint => t('подробнее', 'details');

  // ==================== v1.2.1: PREVIEW & MULTI-SOURCE SEARCH ====================
  String get previewBtn => t('Просмотр', 'Preview');
  String get previewScreenTitle => t('Предпросмотр рецепта', 'Recipe Preview');
  String get previewBadge => t('Предпросмотр', 'Preview');
  String get loadingPreviewMsg => t(
        'Загружаем ингредиенты и шаги рецепта...',
        'Loading ingredients and steps...',
      );
  String get previewLoadErrorTitle => t(
        'Не удалось загрузить предпросмотр',
        'Could not load preview',
      );
  String get retryBtn => t('Повторить', 'Retry');
  String get openOriginalSite => t('Открыть на сайте', 'Open source site');
  String get openInMyBook => t('Открыть в моей книге', 'Open in my recipes');
  String get addToMyBook => t('Добавить в книгу', 'Add to my recipes');
  String get noIngredientsFound => t(
        'Список ингредиентов не указан отдельно — смотрите описание и шаги ниже.',
        'Ingredients were not listed separately — see description and steps below.',
      );
  String get noStepsFound => t(
        'Пошаговая инструкция не выделена — откройте оригинал по ссылке ниже.',
        'Step-by-step instructions were not separated — open the source link below.',
      );
  String get searchProxyTitle =>
      t('Прокси-поисковик рецептов (RU/CORS)', 'Recipe Search Proxy (RU/CORS)');
  String get searchProxySubtitle => t(
        'Опционально: свой Cloudflare Worker для поиска по 1000.menu и импорта ссылок на iPhone Web',
        'Optional: your Cloudflare Worker for live web search & CORS-free URL import on Web PWA',
      );
  String get searchProxyUrlLabel =>
      t('URL прокси-воркера', 'Proxy Worker URL');
  String get searchProxySavedMsg =>
      t('Адрес прокси-поисковика сохранён', 'Search proxy URL saved');
  String get onlineSearchEmptyHint => t(
        'По этому запросу ничего не нашлось. Попробуйте другое слово или подключите свой прокси-поисковик в Настройках.',
        'Nothing found for this query. Try another keyword or configure your search proxy in Settings.',
      );

  // ==================== v1.2.4: AUTO CLOUD SYNC ====================
  String get autoSyncOnChangesTitle =>
      t('Автосинхронизация после изменений', 'Auto-sync after changes');
  String get autoSyncOnChangesSubtitle => t(
        'Тихо обновлять бэкап в Google Диске через 4 сек после правки рецептов и заметок',
        'Quietly update Google Drive backup 4s after editing recipes or notes',
      );

  // ==================== v1.3.0: COMPACT VIEW, CHEFCARD, TRANSLATION & UNITS ====================
  String get compactViewTooltip =>
      t('Компактный список без фото', 'Compact list (no photos)');
  String get recipeViewModeTitle =>
      t('Отображение списка рецептов', 'Recipe list layout');
  String get viewModeGrid => t('Сетка', 'Grid');
  String get viewModeList => t('Список', 'List');
  String get viewModeCompact => t('Без фото', 'Compact');

  String get chefNameTitle =>
      t('Имя шефа (подпись техкарт)', 'Chef name (for shared cards)');
  String get chefNameSubtitle => t(
        'Указывается при отправке техкарты коллегам (.chefcard)',
        'Shown when colleagues open your shared .chefcard recipe',
      );
  String get chefNameHint => t('Например: Шеф Александр', 'e.g. Chef Alex');

  String get measurementSystemTitle =>
      t('Система мер по умолчанию', 'Default measurement system');
  String get metricLabel => t('г / мл / °C', 'Metric (g / ml)');
  String get imperialLabel => t('cups / oz / °F', 'US (cups / oz)');
  String get unitsToggleMetric => t('г / мл', 'g / ml');
  String get unitsToggleImperial => t('cups / oz', 'cups / oz');

  String get shareSheetTitle => t('Поделиться рецептом', 'Share recipe');
  String get shareChefCardTitle =>
      t('Поделиться техкартой (.chefcard)', 'Share Tech Card (.chefcard)');
  String get shareChefCardSubtitle => t(
        'Файл с фото, граммовками, шагами и заготовками — открывается сразу в ChefBook',
        'Includes photo, exact weights, steps & nested preps — opens directly in ChefBook',
      );
  String get shareAsTextTitle =>
      t('Поделиться текстом', 'Share as plain text');
  String get shareAsTextSubtitle => t(
        'Удобно для отправки в любой чат, если у получателя нет приложения',
        'Great for any messenger if the recipient does not have ChefBook',
      );
  String receivedChefCardGreeting(String chefName) => chefName.trim().isEmpty
      ? t(
          'Вы получили техкарту от Шефа. Приятного аппетита!',
          'You received a recipe card from a Chef. Bon appétit!',
        )
      : t(
          'Вы получили техкарту от Шефа «$chefName». Приятного аппетита!',
          'You received a recipe card from Chef “$chefName”. Bon appétit!',
        );
  String receivedChefCardSubRecipes(int count) => t(
        'В комплекте также $count вложенных заготовок (ПФ)',
        'Also includes $count nested prep sub-recipe(s)',
      );
  String chefCardShareCaption(String title, String chefName) =>
      chefName.trim().isEmpty
          ? t(
              'Техкарта «$title» из ChefBook — откройте файл в приложении ChefBook',
              'Recipe card “$title” from ChefBook — open the file in ChefBook',
            )
          : t(
              'Техкарта «$title» от Шефа $chefName — откройте файл в приложении ChefBook',
              'Recipe card “$title” from Chef $chefName — open the file in ChefBook',
            );

  String get translateBannerTitle => t(
        'Рецепт на другом языке',
        'Recipe is in another language',
      );
  String get translateToAppLangBtn =>
      t('Перевести на русский', 'Translate to English');
  String get translateRecipeMenu =>
      t('Перевести техкарту', 'Translate recipe');
  String get translatingMsg => t('Переводим...', 'Translating...');
  String get translatedWithAiSnack => t(
        'Рецепт полностью переведён (включая заметки и шаги)',
        'Recipe fully translated (including notes & steps)',
      );
  String get translatedOfflineSnack => t(
        'Ингредиенты, единицы и заметки переведены офлайн (подключите интернет для полного перевода шагов)',
        'Ingredients, units & notes translated offline (connect to the internet for full step translation)',
      );

  String get chefLabelCoverBtn =>
      t('Шеф-этикетка (бутылочка)', 'Chef label (bottle)');
  String get chefLabelCoverTitle =>
      t('Стильная этикетка без фото', 'Offline Chef Label Cover');
  String get chefLabelCoverSubtitle => t(
        'Идеально для соусов, глазурей и заготовок — 0 КБ в бэкапе',
        'Ideal for sauces, glazes, and preps — 0 KB backup size',
      );

  // v1.4.0 — Книги / Кухни и главный экран
  String get booksSectionTitle => t('Мои книги и кухни', 'My Books & Kitchens');
  String get newBookTileLabel => t('Новая книга', 'New book');
  String get createBookTitle => t('Новая книга / ресторан', 'New Book / Kitchen');
  String get editBookTitle => t('Настройки книги', 'Book Settings');
  String get bookNameLabel => t('Название (например, Ресторан Fuji)', 'Name (e.g. Fuji Restaurant)');
  String get bookIconLabel => t('Иконка', 'Icon');
  String get bookColorLabel => t('Цвет', 'Color');
  String get hideBookFromOverviewTitle =>
      t('Скрыть из общего просмотра', 'Hide from main overview');
  String get hideBookFromOverviewSubtitle => t(
        'Рецепты останутся в базе и в этой книге, но не будут засорять главный экран и общий поиск',
        'Recipes stay safely in this book, without cluttering the Home screen or general search',
      );
  String get bookHiddenBadge => t('Скрыта', 'Hidden');
  String bookHiddenSnack(String name) => t(
        'Книга «$name» скрыта из общего просмотра',
        '“$name” hidden from main overview',
      );
  String bookShownSnack(String name) => t(
        'Книга «$name» снова видна в общем просмотре',
        '“$name” is visible in main overview again',
      );
  String get deleteBookBtn => t('Удалить книгу', 'Delete book');
  String deleteBookConfirm(String name, int count) => t(
        'Удалить книгу «$name»? $count рецептов будут перенесены в «Дом» (ничего не пропадёт).',
        'Delete “$name”? Its $count recipe(s) will be moved to “Home” (nothing is lost).',
      );
  String get recipeBookFieldLabel => t('Книга / ресторан', 'Book / Kitchen');
  String searchInBookHint(String bookName) =>
      t('Поиск в «$bookName»...', 'Search in “$bookName”...');
  String get includeHiddenBooksChip =>
      t('Искать в скрытых книгах', 'Include hidden books');
  String get homeFeedFavorites => t('Избранное', 'Favorites');
  String get homeFeedAllActive => t('Все активные', 'All active');
  String get homeFeedRecent => t('Недавние', 'Recent');
  String get homeFeedSettingTitle => t('Главный экран', 'Home screen feed');
  String get homeFeedSettingSubtitle => t(
        'Что показывать под плитками книг на главной вкладке',
        'What to display below your book tiles on the Home tab',
      );
  String get emptyFavoritesHomeTitle =>
      t('В избранном пока пусто', 'No favorite recipes yet');
  String get emptyFavoritesHomeSubtitle => t(
        'Нажмите ♥ на любимых блюдах для быстрого доступа, или откройте нужную книгу сверху.',
        'Tap ♥ on your go-to dishes for instant access, or open any book tile above.',
      );
  String get showAllActiveBtn => t('Показать все активные', 'Show all active');
  String get importIntoBookTitle => t('Куда загрузить рецепты?', 'Import into which book?');
  String get importKeepBookOption =>
      t('Оставить как в файле (авто-группы)', 'Keep book structure from file');
  String get importCreateNewBookOption =>
      t('Создать новую скрытую книгу...', 'Create a new hidden book...');
  String get applyBtn => t('Применить', 'Apply');
  String get reportBugOrIdeaTitle =>
      t('Сообщить об ошибке / Идея', 'Report a bug / Idea');
  String get reportBugOrIdeaSubtitle => t(
        'Написать автору ChefBook напрямую',
        'Send feedback directly to the developer',
      );
  String get addSectionBtn => t('Раздел', 'Section');
  String get sectionFieldLabel =>
      t('Раздел (напр. Бисквит, Крем)', 'Section (e.g. Sponge, Glaze)');
  String get sectionsSummaryLabel => t('Разделы', 'Sections');
  String get extractSectionToPrepBtn =>
      t('В заготовку (П/Ф)', 'Extract to Prep');
  String get extractSectionDialogTitle =>
      t('Вынести раздел в заготовку', 'Extract section to Prep');
  String get replaceSectionWithPrepLabel => t(
        'Заменить раздел ссылкой на заготовку в этом рецепте',
        'Replace this section with a linked prep in this recipe',
      );
  String sectionExtractedSnack(String name) =>
      t('Заготовка «$name» создана', 'Prep "$name" created');

  // ==================== ГОЛОСОВОЙ ВВОД (FREE & AI PRO) ====================
  String get voiceSettingsTitle =>
      t('Голосовой ввод рецептов', 'Voice Recipe Input');
  String get voiceModeFreeLabel => t('Бесплатный', 'Free (Device)');
  String get voiceModeAiProLabel => t('AI Pro', 'AI Pro');
  String get voiceModeFreeDesc => t(
        'Распознавание речи встроенными средствами устройства + локальный кулинарный разбор (без AI-ключа).',
        'Uses built-in device speech recognition + local culinary parser (no AI key needed).',
      );
  String get voiceModeAiProDesc => t(
        'Запись аудио и нейросетевой разбор (Gemini / OpenAI Whisper): разговорные меры, секции и таймеры.',
        'Audio capture + AI parsing (Gemini / OpenAI Whisper): colloquial units, sections & timers.',
      );
  String get voiceAiProTestBtn =>
      t('Проверить Pro-режим', 'Test Pro mode');
  String get voiceAiProTestingBtn => t('Проверка Pro...', 'Testing Pro...');
  String get voiceFutureProNote => t(
        'Сейчас открыто для теста со своим ключом. В v2.0 все AI-функции перейдут в подписку ChefBook Pro.',
        'Open for BYOK testing now. All AI features will move into ChefBook Pro in v2.0.',
      );
  String get addVoiceRecipeTitle =>
      t('Продиктовать рецепт', 'Dictate recipe');
  String get addVoiceRecipeSubtitleFree => t(
        'Голос -> техкарта (бесплатный локальный разбор)',
        'Voice -> recipe card (free device mode)',
      );
  String get addVoiceRecipeSubtitlePro => t(
        'Аудио -> техкарта через AI Pro (секции и таймеры)',
        'Audio -> structured recipe via AI Pro',
      );
  String get dictateWithVoiceBtn => t('Продиктовать', 'Dictate');
  String get dictateNoteTooltip =>
      t('Надиктовать заметку', 'Dictate note');
  String get voiceSheetTitleRecipe =>
      t('Голосовая диктовка рецепта', 'Voice Recipe Dictation');
  String get voiceSheetTitleText => t('Голосовая диктовка', 'Voice Dictation');
  String get voiceTapToSpeak => t('Нажмите и диктуйте', 'Tap mic to speak');
  String get voiceListening =>
      t('Слушаю речь... Нажмите, чтобы остановить', 'Listening... Tap to stop');
  String get voiceRecordingAi =>
      t('Идёт запись аудио для AI Pro... Нажмите стоп', 'Recording audio for AI Pro... Tap to stop');
  String get voiceProcessing =>
      t('Собираю техкарту...', 'Processing dictation...');
  String get voiceTranscriptLabel =>
      t('Распознанный текст (можно поправить)', 'Transcript (editable)');
  String get voiceTranscriptHint => t(
        'Например: Борщ домашний. Ингредиенты: 200 г говядины, полкило картофеля, пол чайной ложки соли. Приготовление: варить полчаса.',
        'Example: Tomato soup. Ingredients: two hundred grams tomatoes, half a teaspoon salt. Steps: simmer for half an hour.',
      );
  String get voiceParseRecipeBtn => t('Разобрать в техкарту', 'Parse recipe');
  String get voiceInsertTextBtn => t('Вставить текст', 'Insert text');
  String get voiceSaveRecipeBtn => t('Сохранить рецепт', 'Save recipe');
  String get voiceEditRecipeBtn => t('Редактировать', 'Edit first');
  String get voiceNoKeyFallbackBanner => t(
        'Выбран AI Pro, но API-ключ не задан — использован бесплатный локальный разбор.',
        'AI Pro is selected without an API key — fell back to free local parsing.',
      );
  String get voicePermissionDeniedMsg => t(
        'Нет доступа к микрофону. Разрешите микрофон или используйте ввод с клавиатуры.',
        'Microphone permission denied. Allow mic access or dictate via keyboard.',
      );
  String get voiceUnavailableHint => t(
        'Нативный микрофон недоступен на этой платформе — можно вставить текст или продиктовать с клавиатуры.',
        'Native microphone unavailable here — you can paste text or use keyboard dictation.',
      );
  String get voiceModeBadgeFree => t('Free', 'Free');
  String get voiceModeBadgePro => t('AI Pro', 'AI Pro');
  String get voiceOpenSettingsBtn => t('Настройки AI', 'AI Settings');
}
