import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/services.dart' show rootBundle;
import 'package:uuid/uuid.dart';

import '../data/nutrition_database.dart';
import '../data/seed_data.dart';
import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/app_update_info.dart';
import '../models/backup_payload.dart';
import '../models/category.dart';
import '../models/chef_note.dart';
import '../models/ingredient.dart';
import '../models/kitchen_timer.dart';
import '../models/meal_plan_entry.dart';
import '../models/nutrition_info.dart';
import '../models/recipe.dart';
import '../models/recipe_book.dart';
import '../models/recipe_card_payload.dart';
import '../models/recipe_tag.dart';
import '../models/shopping_item.dart';
import '../services/ai_service.dart';
import '../services/free_translation_service.dart';
import '../services/google_drive_sync_service.dart';
import '../services/nutrition_service.dart';
import '../services/recipe_importer_service.dart';
import '../services/recipe_search_service.dart';
import '../services/storage_repository.dart';
import '../services/timer_service.dart';
import '../services/unit_converter_service.dart';
import '../services/update_service.dart';
import '../services/voice_recognition_service.dart';
import '../utils/formatters.dart';

enum RecipeSortMode {
  newest('Сначала новые'),
  alphabetical('По алфавиту (А–Я)'),
  cookTime('По времени готовки'),
  calories('По калорийности'),
  popular('По популярности');

  const RecipeSortMode(this.label);
  final String label;
}

/// Реактивный контроллер состояния ChefBook (без 1-сек тиков таймеров и с мемоизацией тяжёлых расчётов)
class AppProvider extends ChangeNotifier {
  static const _uuid = Uuid();

  final StorageRepository storage;
  final NutritionService nutritionService;
  final RecipeImporterService importerService;
  final RecipeSearchService searchService;
  final GoogleDriveSyncService driveSyncService;
  final TimerService timerService;
  final AiService aiService;
  final FreeTranslationService freeTranslationService;
  final UpdateService updateService;
  final VoiceRecognitionService voiceService;

  bool _isReady = false;
  bool _isSyncing = false;
  RecipeViewMode _viewMode = RecipeViewMode.grid;

  // Проверка обновлений
  AppUpdateInfo? _availableUpdate;
  bool _isCheckingUpdate = false;
  String? _updateStatusMessage;
  bool _didSilentUpdateCheck = false;

  // Основные коллекции
  List<Recipe> _recipes = [];
  List<RecipeBook> _books = [];
  List<Category> _categories = [];
  List<RecipeTag> _tags = [];
  List<ShoppingItem> _shoppingItems = [];
  List<MealPlanEntry> _mealPlanEntries = [];
  List<ChefNote> _notes = [];
  AppSettings _settings = const AppSettings();
  Map<String, Map<String, String>> _deletedIds = {};

  // Мемоизированные кэши (пересчитываются только при реальных мутациях)
  Map<String, Recipe>? _recipesByIdCache;
  final Map<String, NutritionCalculationResult> _nutritionCache = {};
  List<Recipe>? _filteredRecipesCache;

  // Отложенное сохранение рецептов для мгновенного UI-отклика (<16ms)
  Timer? _recipesSaveDebounce;
  bool _hasPendingRecipesSave = false;

  // Тихая фоновая автосинхронизация с Google Drive (с дебаунсом)
  final Duration autoSyncDebounceDuration;
  Timer? _autoSyncDebounce;
  bool _pendingAutoSync = false;
  bool _didStartupSilentSync = false;
  int _localMutationEpoch = 0;

  int get localMutationEpoch => _localMutationEpoch;

  // Фильтры и сортировка каталога рецептов
  String? _selectedBookId; // null = Главный обзор (Книги + Избранное)
  bool _includeHiddenBooksInSearch = false;
  String _searchQuery = '';
  String? _selectedCategoryId; // null = Все
  final Set<String> _selectedTagIds = {};
  bool _onlyFavorites = false;
  bool _onlyPreps = false;
  int? _maxTimeMinutes;
  int? _maxCaloriesPerServing;
  String _ingredientFilter = '';
  RecipeSortMode _sortMode = RecipeSortMode.newest;

  // Состояние чекбоксов ингредиентов в текущей сессии готовки (recipeId -> set of ingredientIds)
  final Map<String, Set<String>> _checkedIngredientsByRecipe = {};
  final Map<String, Set<String>> _completedStepsByRecipe = {};

  AppProvider({
    StorageRepository? storage,
    AiService? aiService,
    FreeTranslationService? freeTranslationService,
    NutritionService? nutritionService,
    RecipeImporterService? importerService,
    RecipeSearchService? searchService,
    GoogleDriveSyncService? driveSyncService,
    TimerService? timerService,
    UpdateService? updateService,
    VoiceRecognitionService? voiceService,
    Duration autoSyncDebounceDuration = const Duration(seconds: 4),
  })  : this._internal(
          storage: storage ?? StorageRepository(),
          aiService: aiService ?? AiService(),
          freeTranslationService:
              freeTranslationService ?? FreeTranslationService(),
          nutritionService: nutritionService,
          importerService: importerService,
          searchService: searchService ?? RecipeSearchService(),
          driveSyncService: driveSyncService ?? GoogleDriveSyncService(),
          timerService: timerService ?? TimerService(),
          updateService: updateService ?? UpdateService(),
          voiceService: voiceService,
          autoSyncDebounceDuration: autoSyncDebounceDuration,
        );

  AppProvider._internal({
    required this.storage,
    required this.aiService,
    required this.freeTranslationService,
    NutritionService? nutritionService,
    RecipeImporterService? importerService,
    required this.searchService,
    required this.driveSyncService,
    required this.timerService,
    required this.updateService,
    VoiceRecognitionService? voiceService,
    required this.autoSyncDebounceDuration,
  })  : nutritionService =
            nutritionService ?? NutritionService(aiService: aiService),
        importerService =
            importerService ?? RecipeImporterService(aiService: aiService),
        voiceService = voiceService ??
            VoiceRecognitionService(
              aiService: aiService,
              importerService:
                  importerService ?? RecipeImporterService(aiService: aiService),
            );

  // ==================== ГЕТТЕРЫ ====================

  bool get isReady => _isReady;
  bool get isSyncing => _isSyncing;
  RecipeViewMode get recipeViewMode => _viewMode;
  bool get isGridView => _viewMode == RecipeViewMode.grid;

  String get effectiveChefName {
    final explicit = _settings.chefName.trim();
    if (explicit.isNotEmpty) return explicit;
    final email = _settings.connectedGoogleEmail?.trim() ?? '';
    if (email.contains('@')) return email.split('@').first;
    return '';
  }

  AppUpdateInfo? get availableUpdate => _availableUpdate;
  bool get isCheckingUpdate => _isCheckingUpdate;
  String? get updateStatusMessage => _updateStatusMessage;

  List<Recipe> get recipes => List.unmodifiable(_recipes);
  List<RecipeBook> get books => List.unmodifiable(_books);
  String? get selectedBookId => _selectedBookId;
  bool get includeHiddenBooksInSearch => _includeHiddenBooksInSearch;
  RecipeBook? get selectedBook => _selectedBookId == null
      ? null
      : _books.where((b) => b.id == _selectedBookId).firstOrNull;
  Set<String> get _hiddenBookIds => {
        for (final b in _books)
          if (b.hiddenFromOverview) b.id,
      };
  bool get hasHiddenBooks => _books.any((b) => b.hiddenFromOverview);

  RecipeBook? getBookById(String id) =>
      _books.where((b) => b.id == id).firstOrNull;

  String bookDisplayName(RecipeBook book, {String? localeCode}) {
    final code = localeCode ?? _settings.localeCode;
    if (book.id == RecipeBook.personalId &&
        (book.name == 'Дом' || book.name == 'Home' || book.name.isEmpty)) {
      return code == 'en' ? 'Home' : 'Дом';
    }
    return book.name;
  }

  int countRecipesInBook(String bookId) =>
      _recipes.where((r) => r.effectiveBookId == bookId).length;

  /// Категории, актуальные для текущей открытой книги (или активных книг на главном)
  List<Category> categoriesForBook(String? bookId) {
    final scoped = bookId != null
        ? _recipes.where((r) => r.effectiveBookId == bookId).toList()
        : _recipes
            .where((r) => !_hiddenBookIds.contains(r.effectiveBookId))
            .toList();
    if (bookId == null || bookId == RecipeBook.personalId) {
      // В личной книге показываем все системные категории + используемые пользовательские (без пустых чужих ресторанных)
      final usedIds = <String>{for (final r in scoped) ...r.categoryIds};
      return _categories
          .where((c) => c.isSystem || usedIds.contains(c.id))
          .toList();
    }
    final usedIds = <String>{for (final r in scoped) ...r.categoryIds};
    final hasPreps = scoped.any((r) => r.isPrep);
    return _categories
        .where(
          (c) =>
              usedIds.contains(c.id) ||
              (c.id == 'cat_prep' && hasPreps),
        )
        .toList();
  }

  /// Теги (разделы), актуальные для текущей книги (например: Суши, Соусы, WOK внутри Fuji)
  List<RecipeTag> tagsForBook(String? bookId) {
    final scoped = bookId != null
        ? _recipes.where((r) => r.effectiveBookId == bookId).toList()
        : _recipes
            .where((r) => !_hiddenBookIds.contains(r.effectiveBookId))
            .toList();
    final usedTagIds = <String>{for (final r in scoped) ...r.tagIds};
    return _tags
        .where((t) => usedTagIds.contains(t.id) && t.id != 'tag_fuji')
        .toList();
  }

  /// Рецепты для главного экрана (когда книга не открыта и фильтры/поиск не заданы):
  /// по умолчанию только Избранные из активных (не скрытых) книг!
  List<Recipe> get homeFeedRecipes {
    final base = filteredRecipes;
    if (_selectedBookId != null || hasActiveFilters) return base;
    switch (_settings.homeFeedMode) {
      case HomeFeedMode.favorites:
        return base.where((r) => r.isFavorite).toList();
      case HomeFeedMode.recent:
        final copy = List<Recipe>.from(base);
        copy.sort((a, b) {
          final da = a.lastViewedAt ?? a.updatedAt;
          final db = b.lastViewedAt ?? b.updatedAt;
          return db.compareTo(da);
        });
        return copy.take(20).toList();
      case HomeFeedMode.allActive:
        return base;
    }
  }

  List<Category> get categories => List.unmodifiable(_categories);
  List<RecipeTag> get tags => List.unmodifiable(_tags);
  List<ShoppingItem> get shoppingItems => List.unmodifiable(_shoppingItems);
  List<MealPlanEntry> get mealPlanEntries => List.unmodifiable(_mealPlanEntries);
  List<ChefNote> get notes => List.unmodifiable(_notes);
  List<KitchenTimer> get timers => timerService.timers;
  AppSettings get settings => _settings;

  String get searchQuery => _searchQuery;
  String? get selectedCategoryId => _selectedCategoryId;
  Set<String> get selectedTagIds => Set.unmodifiable(_selectedTagIds);
  bool get onlyFavorites => _onlyFavorites;
  bool get onlyPreps => _onlyPreps;
  int? get maxTimeMinutes => _maxTimeMinutes;
  int? get maxCaloriesPerServing => _maxCaloriesPerServing;
  String get ingredientFilter => _ingredientFilter;
  RecipeSortMode get sortMode => _sortMode;

  int get uncheckedShoppingCount =>
      _shoppingItems.where((e) => !e.isChecked).length;

  int get activeTimersCount =>
      timerService.timers.where((t) => t.isRunning || t.isFinished).length;

  bool get hasActiveAdvancedFilters =>
      _selectedTagIds.isNotEmpty ||
      _onlyPreps ||
      _maxTimeMinutes != null ||
      _maxCaloriesPerServing != null ||
      _ingredientFilter.trim().isNotEmpty;

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategoryId != null ||
      _onlyFavorites ||
      hasActiveAdvancedFilters;

  Map<String, Recipe> get recipesById {
    return _recipesByIdCache ??= {
      for (final r in _recipes) r.id: r,
    };
  }

  List<Recipe> get prepRecipes =>
      _recipes.where((r) => r.isPrep).toList()
        ..sort((a, b) => a.title.compareTo(b.title));

  List<Recipe> get recentlyViewedRecipes {
    final viewed = _recipes.where((r) => r.lastViewedAt != null).toList()
      ..sort((a, b) => b.lastViewedAt!.compareTo(a.lastViewedAt!));
    return viewed.take(25).toList();
  }

  /// Мемоизированный расчёт КБЖУ для рецепта
  NutritionCalculationResult getRecipeNutrition(Recipe recipe) {
    final cached = _nutritionCache[recipe.id];
    if (cached != null && _recipesByIdCache?[recipe.id] == recipe) {
      return cached;
    }
    final result = nutritionService.calculateRecipeNutrition(
      recipe,
      recipesById,
      sharedCache: _nutritionCache,
    );
    if (recipesById[recipe.id] == recipe) {
      _nutritionCache[recipe.id] = result;
    }
    return result;
  }

  /// Обратная совместимость: делегирует в кэшированный [getRecipeNutrition]
  NutritionCalculationResult calculateNutrition(Recipe recipe) =>
      getRecipeNutrition(recipe);

  /// Отфильтрованный и отсортированный список рецептов для главного экрана (мемоизирован)
  List<Recipe> get filteredRecipes {
    final existing = _filteredRecipesCache;
    if (existing != null) return existing;

    final q = _searchQuery.trim().toLowerCase().replaceAll('ё', 'е');
    final ingQ = _ingredientFilter.trim().toLowerCase().replaceAll('ё', 'е');
    final hiddenIds = _hiddenBookIds;

    final list = _recipes.where((r) {
      if (_selectedBookId != null) {
        if (r.effectiveBookId != _selectedBookId) return false;
      } else {
        // На главном экране скрытые книги не участвуют в просмотре и общем поиске
        // (если только пользователь сам не включил поиск по скрытым книгам).
        final allowHidden =
            _includeHiddenBooksInSearch && (q.isNotEmpty || ingQ.isNotEmpty);
        if (!allowHidden && hiddenIds.contains(r.effectiveBookId)) {
          return false;
        }
      }
      if (_selectedCategoryId != null) {
        if (_selectedCategoryId == 'cat_prep') {
          if (!r.isPrep && !r.categoryIds.contains('cat_prep')) return false;
        } else if (!r.categoryIds.contains(_selectedCategoryId)) {
          return false;
        }
      }
      if (_onlyFavorites && !r.isFavorite) return false;
      if (_onlyPreps && !r.isPrep) return false;
      if (_selectedTagIds.isNotEmpty &&
          !_selectedTagIds.any((tid) => r.tagIds.contains(tid))) {
        return false;
      }
      if (_maxTimeMinutes != null &&
          r.totalTimeMinutes > 0 &&
          r.totalTimeMinutes > _maxTimeMinutes!) {
        return false;
      }
      if (_maxCaloriesPerServing != null) {
        final nut = getRecipeNutrition(r);
        if (nut.perServing.calories > _maxCaloriesPerServing!) return false;
      }
      if (ingQ.isNotEmpty) {
        final hasIng = r.ingredients.any(
          (i) => i.name.toLowerCase().replaceAll('ё', 'е').contains(ingQ),
        );
        if (!hasIng) return false;
      }
      if (q.isNotEmpty) {
        final titleHit = r.title.toLowerCase().replaceAll('ё', 'е').contains(q);
        final descHit =
            r.description.toLowerCase().replaceAll('ё', 'е').contains(q);
        final ingHit = r.ingredients.any(
          (i) => i.name.toLowerCase().replaceAll('ё', 'е').contains(q),
        );
        if (!titleHit && !descHit && !ingHit) return false;
      }
      return true;
    }).toList();

    switch (_sortMode) {
      case RecipeSortMode.newest:
        list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case RecipeSortMode.alphabetical:
        list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      case RecipeSortMode.cookTime:
        list.sort((a, b) {
          final ta = a.totalTimeMinutes == 0 ? 99999 : a.totalTimeMinutes;
          final tb = b.totalTimeMinutes == 0 ? 99999 : b.totalTimeMinutes;
          return ta.compareTo(tb);
        });
      case RecipeSortMode.calories:
        list.sort((a, b) {
          final ca = getRecipeNutrition(a).perServing.calories;
          final cb = getRecipeNutrition(b).perServing.calories;
          return ca.compareTo(cb);
        });
      case RecipeSortMode.popular:
        list.sort((a, b) => b.viewCount.compareTo(a.viewCount));
    }

    _filteredRecipesCache = List.unmodifiable(list);
    return _filteredRecipesCache!;
  }

  void _invalidateRecipeCaches({bool clearNutrition = true}) {
    _recipesByIdCache = null;
    _filteredRecipesCache = null;
    if (clearNutrition) {
      _nutritionCache.clear();
    }
  }

  void _invalidateFilterCache() {
    _filteredRecipesCache = null;
  }

  void _scheduleDebouncedRecipesSave() {
    _hasPendingRecipesSave = true;
    _recipesSaveDebounce?.cancel();
    _recipesSaveDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(flushPendingSaves());
    });
  }

  Future<void> flushPendingSaves() async {
    _recipesSaveDebounce?.cancel();
    _recipesSaveDebounce = null;
    if (_hasPendingRecipesSave) {
      _hasPendingRecipesSave = false;
      await storage.saveRecipes(_recipes);
    }
  }

  // ==================== ИНИЦИАЛИЗАЦИЯ ====================

  Future<void> initialize({
    String? systemLanguageCode,
    String? explicitLocaleOverride,
  }) async {
    final hasSavedSettings = await storage.hasStoredSettings();
    _settings = await storage.loadSettings();
    _viewMode = _settings.recipeViewMode;
    _deletedIds = await storage.loadDeletedIds();

    final customNut = await storage.loadCustomNutrition();
    nutritionService.loadCustomEntries(customNut);

    final initialized = await storage.isInitialized();
    if (!initialized) {
      // Свежая установка: приоритет ?lang= -> язык ОС (ru/uk/be/kk -> RU, остальные -> EN)
      String? targetLocale;
      if (explicitLocaleOverride != null &&
          explicitLocaleOverride.trim().isNotEmpty) {
        targetLocale = AppSettings.normalizeLocaleCode(explicitLocaleOverride);
      } else if (!hasSavedSettings &&
          systemLanguageCode != null &&
          systemLanguageCode.trim().isNotEmpty) {
        targetLocale =
            AppSettings.detectLocaleForLanguageCode(systemLanguageCode);
      }
      if (targetLocale != null && targetLocale != _settings.localeCode) {
        _settings = _settings.copyWith(
          localeCode: targetLocale,
          settingsUpdatedAt: DateTime.now().toUtc(),
        );
        await storage.saveSettings(_settings);
      }

      final seedLocale = _settings.localeCode;
      _books = [RecipeBook.defaultPersonal(localeCode: seedLocale)];
      _categories = List<Category>.from(ChefSeedData.categories);
      _tags = List<RecipeTag>.from(ChefSeedData.tags);
      _recipes = ChefSeedData.buildSeedRecipes(localeCode: seedLocale);
      _notes = ChefSeedData.buildSeedNotes(localeCode: seedLocale);
      _mealPlanEntries = ChefSeedData.buildSeedMealPlan(localeCode: seedLocale);
      _shoppingItems = List<ShoppingItem>.from(
        ChefSeedData.buildSeedShoppingItems(localeCode: seedLocale),
      );

      await storage.saveBooks(_books);
      await storage.saveCategories(_categories);
      await storage.saveTags(_tags);
      await storage.saveRecipes(_recipes);
      await storage.saveNotes(_notes);
      await storage.saveMealPlan(_mealPlanEntries);
      await storage.saveShoppingItems(_shoppingItems);
      await storage.markInitialized();
    } else {
      // Существующая база: применяем явный ?lang= только если он передан из /start/
      if (explicitLocaleOverride != null &&
          explicitLocaleOverride.trim().isNotEmpty) {
        final forced = AppSettings.normalizeLocaleCode(explicitLocaleOverride);
        if (forced != _settings.localeCode) {
          _settings = _settings.copyWith(
            localeCode: forced,
            settingsUpdatedAt: DateTime.now().toUtc(),
          );
          await storage.saveSettings(_settings);
        }
      }

      if (!_settings.hasCompletedOnboarding) {
        _settings = _settings.copyWith(hasCompletedOnboarding: true);
        await storage.saveSettings(_settings);
      }

      _books = await storage.loadBooks();
      _categories = await storage.loadCategories();
      if (_categories.isEmpty) {
        _categories = List<Category>.from(ChefSeedData.categories);
        await storage.saveCategories(_categories);
      }
      _tags = await storage.loadTags();
      _recipes = await storage.loadRecipes();
      _notes = await storage.loadNotes();
      _mealPlanEntries = await storage.loadMealPlan();
      _shoppingItems = await storage.loadShoppingItems();

      final migrated = _ensureBooksAndMigrateFuji();
      if (migrated) {
        await storage.saveBooks(_books);
        await storage.saveRecipes(_recipes);
      }
    }

    _invalidateRecipeCaches();
    _isReady = true;
    notifyListeners();

    // На Web / iPhone PWA: если вернулись с редиректа Google OAuth, сохраняем аккаунт и сразу синхронизируем
    if (kIsWeb) {
      unawaited(driveSyncService.completeWebOAuthIfPresent(_settings).then((res) async {
        if (!res.success || _disposed) return;
        final needsUpdate = res.fromRedirect ||
            _settings.storagePreference != AppSettings.storageGoogleDrive ||
            (res.email != null && _settings.connectedGoogleEmail != res.email);
        if (needsUpdate) {
          await updateSettings(
            _settings.copyWith(
              storagePreference: AppSettings.storageGoogleDrive,
              connectedGoogleEmail: res.email ?? _settings.connectedGoogleEmail,
            ),
            syncToCloud: false,
          );
        }
        if (res.fromRedirect && !_disposed) {
          await syncWithGoogleDrive(allowInteractiveSignIn: false);
        }
      }));
    }

    // Ленивая неблокирующая подгрузка расширенной базы КБЖУ после первого кадра
    unawaited(NutritionDatabase.ensureExtraLoaded().then((loaded) {
      if (loaded && !_disposed) {
        _nutritionCache.clear();
        notifyListeners();
      }
    }));
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _recipesSaveDebounce?.cancel();
    _autoSyncDebounce?.cancel();
    timerService.dispose();
    voiceService.dispose();
    super.dispose();
  }

  // ==================== ОБНОВЛЕНИЯ ПРИЛОЖЕНИЯ ====================

  Future<AppUpdateInfo?> checkForUpdates({bool silent = false}) async {
    if (silent && (_didSilentUpdateCheck || !_settings.autoCheckUpdates)) {
      return _availableUpdate;
    }
    if (_isCheckingUpdate) return _availableUpdate;

    if (silent) _didSilentUpdateCheck = true;
    _isCheckingUpdate = true;
    if (!silent) {
      _updateStatusMessage = null;
      notifyListeners();
    }

    try {
      final res = await updateService.checkForUpdate(
        customManifestUrl: _settings.customUpdateManifestUrl,
      );
      final s = AppStrings.forCode(_settings.localeCode);
      if (res.hasUpdate) {
        _availableUpdate = res.update;
        _updateStatusMessage =
            '${s.updateAvailableBadge} v${res.update!.version}';
        return res.update;
      } else if (res.isUpToDate) {
        _availableUpdate = null;
        if (!silent) {
          _updateStatusMessage = s.upToDateMessage;
        }
        return null;
      } else {
        if (!silent) {
          _updateStatusMessage = s.updateCheckFailed;
        }
        return null;
      }
    } finally {
      _isCheckingUpdate = false;
      notifyListeners();
    }
  }

  // ==================== ФИЛЬТРЫ И ВИД ====================

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    _invalidateFilterCache();
    notifyListeners();
  }

  void selectCategory(String? categoryId) {
    if (_selectedCategoryId == categoryId) return;
    _selectedCategoryId = categoryId;
    _invalidateFilterCache();
    notifyListeners();
  }

  void toggleGridView() {
    cycleRecipeViewMode();
  }

  void cycleRecipeViewMode() {
    setRecipeViewMode(_viewMode.next);
  }

  Future<void> setRecipeViewMode(RecipeViewMode mode) async {
    if (_viewMode == mode && _settings.recipeViewMode == mode) return;
    _viewMode = mode;
    await updateSettings(
      _settings.copyWith(
        recipeViewMode: mode,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  void toggleOnlyFavorites() {
    _onlyFavorites = !_onlyFavorites;
    _invalidateFilterCache();
    notifyListeners();
  }

  void setSortMode(RecipeSortMode mode) {
    if (_sortMode == mode) return;
    _sortMode = mode;
    _invalidateFilterCache();
    notifyListeners();
  }

  void applyAdvancedFilters({
    Set<String>? tagIds,
    bool? onlyPreps,
    int? maxTimeMinutes,
    bool clearMaxTime = false,
    int? maxCaloriesPerServing,
    bool clearMaxCalories = false,
    String? ingredientFilter,
  }) {
    if (tagIds != null) {
      _selectedTagIds
        ..clear()
        ..addAll(tagIds);
    }
    if (onlyPreps != null) _onlyPreps = onlyPreps;
    if (clearMaxTime) {
      _maxTimeMinutes = null;
    } else if (maxTimeMinutes != null) {
      _maxTimeMinutes = maxTimeMinutes;
    }
    if (clearMaxCalories) {
      _maxCaloriesPerServing = null;
    } else if (maxCaloriesPerServing != null) {
      _maxCaloriesPerServing = maxCaloriesPerServing;
    }
    if (ingredientFilter != null) _ingredientFilter = ingredientFilter;
    _invalidateFilterCache();
    notifyListeners();
  }

  void resetAllFilters({bool clearBook = false}) {
    if (clearBook) {
      _selectedBookId = null;
    }
    _searchQuery = '';
    _selectedCategoryId = null;
    _selectedTagIds.clear();
    _onlyFavorites = false;
    _onlyPreps = false;
    _maxTimeMinutes = null;
    _maxCaloriesPerServing = null;
    _ingredientFilter = '';
    _includeHiddenBooksInSearch = false;
    _invalidateFilterCache();
    notifyListeners();
  }

  // ==================== КНИГИ / КУХНИ (RECIPE BOOKS) ====================

  void selectBook(String? bookId) {
    if (_selectedBookId == bookId) return;
    _selectedBookId = bookId;
    _selectedCategoryId = null;
    _selectedTagIds.clear();
    _onlyPreps = false;
    _onlyFavorites = false;
    _searchQuery = '';
    _invalidateFilterCache();
    notifyListeners();
  }

  void toggleIncludeHiddenBooksInSearch() {
    _includeHiddenBooksInSearch = !_includeHiddenBooksInSearch;
    _invalidateFilterCache();
    notifyListeners();
  }

  Future<void> setHomeFeedMode(HomeFeedMode mode) async {
    if (_settings.homeFeedMode == mode) return;
    await updateSettings(
      _settings.copyWith(
        homeFeedMode: mode,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  Future<RecipeBook> saveBook(RecipeBook book) async {
    _localMutationEpoch++;
    final now = DateTime.now().toUtc();
    final updated = book.copyWith(updatedAt: now);
    final idx = _books.indexWhere((b) => b.id == updated.id);
    if (idx >= 0) {
      _books[idx] = updated;
    } else {
      _books.add(updated);
    }
    _books.sort((a, b) {
      if (a.isSystem && !b.isSystem) return -1;
      if (!a.isSystem && b.isSystem) return 1;
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.createdAt.compareTo(b.createdAt);
    });
    _deletedIds['books']?.remove(updated.id);
    _invalidateFilterCache();
    await storage.saveBooks(_books);
    notifyListeners();
    _scheduleAutoSync();
    return updated;
  }

  Future<void> toggleBookHiddenFromOverview(String bookId) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx < 0) return;
    final current = _books[idx];
    await saveBook(
      current.copyWith(hiddenFromOverview: !current.hiddenFromOverview),
    );
  }

  Future<void> deleteBook(
    String bookId, {
    bool deleteContainedRecipes = false,
  }) async {
    if (bookId == RecipeBook.personalId) return;
    _localMutationEpoch++;
    _books.removeWhere((b) => b.id == bookId);
    _recordDeletion('books', bookId);
    if (_selectedBookId == bookId) {
      _selectedBookId = null;
    }
    if (deleteContainedRecipes) {
      final toDelete =
          _recipes.where((r) => r.effectiveBookId == bookId).map((r) => r.id).toList();
      for (final rid in toDelete) {
        _recordDeletion('recipes', rid);
      }
      _recipes.removeWhere((r) => r.effectiveBookId == bookId);
    } else {
      final now = DateTime.now().toUtc();
      _recipes = _recipes
          .map(
            (r) => r.effectiveBookId == bookId
                ? r.copyWith(bookId: RecipeBook.personalId, updatedAt: now)
                : r,
          )
          .toList();
    }
    _invalidateRecipeCaches();
    await storage.saveBooks(_books);
    await storage.saveRecipes(_recipes);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  /// Гарантирует наличие базовой книги «Дом» и автоматически переносит рецепты
  /// категории/тега `Fuji` (без назначенной книги) в изолированную скрытую книгу «Fuji».
  bool _ensureBooksAndMigrateFuji() {
    var changed = false;
    if (!_books.any((b) => b.id == RecipeBook.personalId)) {
      _books.insert(
        0,
        RecipeBook.defaultPersonal(localeCode: _settings.localeCode),
      );
      changed = true;
    }

    final hasUnassignedFuji = _recipes.any(
      (r) =>
          (r.bookId == null || r.bookId!.isEmpty) &&
          (r.categoryIds.contains('cat_fuji') || r.tagIds.contains('tag_fuji')),
    );
    if (hasUnassignedFuji) {
      if (!_books.any((b) => b.id == RecipeBook.fujiId)) {
        _books.add(RecipeBook.defaultFuji());
        changed = true;
      }
      _recipes = _recipes.map((r) {
        if ((r.bookId == null || r.bookId!.isEmpty) &&
            (r.categoryIds.contains('cat_fuji') ||
                r.tagIds.contains('tag_fuji'))) {
          changed = true;
          return r.copyWith(bookId: RecipeBook.fujiId);
        }
        return r;
      }).toList();
    }

    // Упорядочиваем книги: системная «Дом» всегда первая
    _books.sort((a, b) {
      if (a.isSystem && !b.isSystem) return -1;
      if (!a.isSystem && b.isSystem) return 1;
      final byOrder = a.sortOrder.compareTo(b.sortOrder);
      return byOrder != 0 ? byOrder : a.createdAt.compareTo(b.createdAt);
    });
    return changed;
  }

  // ==================== РЕЦЕПТЫ CRUD ====================

  Recipe? getRecipeById(String id) => recipesById[id];

  int countRecipesInCategory(String? categoryId, {String? bookId}) {
    final effectiveScopeBook = bookId ?? _selectedBookId;
    final hiddenIds = _hiddenBookIds;
    final scoped = _recipes.where((r) {
      if (effectiveScopeBook != null) {
        return r.effectiveBookId == effectiveScopeBook;
      }
      return !hiddenIds.contains(r.effectiveBookId);
    });
    if (categoryId == null) return scoped.length;
    if (categoryId == 'cat_prep') {
      return scoped
          .where((r) => r.isPrep || r.categoryIds.contains('cat_prep'))
          .length;
    }
    return scoped.where((r) => r.categoryIds.contains(categoryId)).length;
  }

  String categoryNamesFor(Recipe recipe, {String? localeCode}) {
    final s = AppStrings.forCode(localeCode ?? _settings.localeCode);
    final names = <String>[];
    for (final cid in recipe.categoryIds) {
      final cat = _categories.where((c) => c.id == cid).firstOrNull;
      if (cat != null) {
        names.add(s.categoryName(cat.id, cat.name));
      }
    }
    final prepCatLabel = s.categoryName('cat_prep', 'ЗАГОТОВКИ');
    if (recipe.isPrep && !names.contains(prepCatLabel)) {
      names.add(prepCatLabel);
    }
    return names.isEmpty ? s.uncategorized : names.join(' · ');
  }

  Future<void> saveRecipe(Recipe recipe) async {
    _localMutationEpoch++;
    final now = DateTime.now().toUtc();
    var normalized = recipe.copyWith(updatedAt: now);
    if (normalized.isPrep && !normalized.categoryIds.contains('cat_prep')) {
      normalized = normalized.copyWith(
        categoryIds: [...normalized.categoryIds, 'cat_prep'],
      );
    }

    final idx = _recipes.indexWhere((r) => r.id == normalized.id);
    if (idx >= 0) {
      _recipes[idx] = normalized;
    } else {
      _recipes.insert(0, normalized);
    }
    _deletedIds['recipes']?.remove(normalized.id);
    _invalidateRecipeCaches();
    _recipesSaveDebounce?.cancel();
    _hasPendingRecipesSave = false;
    await storage.saveRecipes(_recipes);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> deleteRecipe(String recipeId) async {
    _localMutationEpoch++;
    _recipes.removeWhere((r) => r.id == recipeId);
    _mealPlanEntries.removeWhere((m) => m.recipeId == recipeId);
    _recordDeletion('recipes', recipeId);
    _invalidateRecipeCaches();
    _recipesSaveDebounce?.cancel();
    _hasPendingRecipesSave = false;
    await storage.saveRecipes(_recipes);
    await storage.saveMealPlan(_mealPlanEntries);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<Recipe> duplicateRecipe(Recipe original) async {
    final now = DateTime.now().toUtc();
    final copySuffix = _settings.isEnglish ? ' (copy)' : ' (копия)';
    final copy = original.copyWith(
      id: _uuid.v4(),
      title: '${original.title}$copySuffix',
      createdAt: now,
      updatedAt: now,
      viewCount: 0,
    );
    await saveRecipe(copy);
    return copy;
  }

  Future<void> toggleFavorite(String recipeId) async {
    final idx = _recipes.indexWhere((r) => r.id == recipeId);
    if (idx < 0) return;
    _localMutationEpoch++;
    final updated = _recipes[idx].copyWith(
      isFavorite: !_recipes[idx].isFavorite,
      updatedAt: DateTime.now().toUtc(),
    );
    _recipes[idx] = updated;
    // Update map cache in-place and keep nutrition cache intact (ingredients unchanged)
    _recipesByIdCache?[recipeId] = updated;
    _filteredRecipesCache = null;
    notifyListeners();
    _scheduleDebouncedRecipesSave();
    _scheduleAutoSync();
  }

  Future<void> recordRecipeView(String recipeId) async {
    final idx = _recipes.indexWhere((r) => r.id == recipeId);
    if (idx < 0) return;
    final updated = _recipes[idx].copyWith(
      lastViewedAt: DateTime.now().toUtc(),
      viewCount: _recipes[idx].viewCount + 1,
    );
    _recipes[idx] = updated;
    _recipesByIdCache?[recipeId] = updated;
    if (_sortMode == RecipeSortMode.popular) {
      _filteredRecipesCache = null;
    }
    notifyListeners();
    _scheduleDebouncedRecipesSave();
  }

  Future<void> clearViewHistory() async {
    _recipes = _recipes
        .map((r) => Recipe(
              id: r.id,
              title: r.title,
              description: r.description,
              categoryIds: r.categoryIds,
              tagIds: r.tagIds,
              photoUrl: r.photoUrl,
              photoBase64: r.photoBase64,
              placeholderColorIndex: r.placeholderColorIndex,
              prepTimeMinutes: r.prepTimeMinutes,
              cookTimeMinutes: r.cookTimeMinutes,
              servings: r.servings,
              targetYieldGrams: r.targetYieldGrams,
              isFavorite: r.isFavorite,
              isPrep: r.isPrep,
              isImported: r.isImported,
              sourceUrl: r.sourceUrl,
              ingredients: r.ingredients,
              steps: r.steps,
              manualNutritionOverride: r.manualNutritionOverride,
              createdAt: r.createdAt,
              updatedAt: r.updatedAt,
              lastViewedAt: null,
              viewCount: r.viewCount,
            ))
        .toList();
    _invalidateRecipeCaches(clearNutrition: false);
    _recipesSaveDebounce?.cancel();
    _hasPendingRecipesSave = false;
    await storage.saveRecipes(_recipes);
    notifyListeners();
  }

  /// Проверить, добавлен ли уже рецепт из раздела «Обзор» в книгу пользователя
  bool isRecipeAlreadySaved(Recipe candidate) {
    if (recipesById.containsKey(candidate.id)) return true;
    final normTitle = candidate.title.trim().toLowerCase().replaceAll('ё', 'е');
    return _recipes.any(
      (r) => r.title.trim().toLowerCase().replaceAll('ё', 'е') == normTitle,
    );
  }

  // Чекбоксы готовки в текущей сессии
  bool isIngredientChecked(String recipeId, String ingredientId) =>
      _checkedIngredientsByRecipe[recipeId]?.contains(ingredientId) ?? false;

  void toggleIngredientChecked(String recipeId, String ingredientId) {
    final set = _checkedIngredientsByRecipe.putIfAbsent(recipeId, () => {});
    if (!set.add(ingredientId)) {
      set.remove(ingredientId);
    }
    notifyListeners();
  }

  void clearCheckedIngredients(String recipeId) {
    _checkedIngredientsByRecipe.remove(recipeId);
    notifyListeners();
  }

  bool isStepCompleted(String recipeId, String stepId) =>
      _completedStepsByRecipe[recipeId]?.contains(stepId) ?? false;

  void toggleStepCompleted(String recipeId, String stepId) {
    final set = _completedStepsByRecipe.putIfAbsent(recipeId, () => {});
    if (!set.add(stepId)) {
      set.remove(stepId);
    }
    notifyListeners();
  }

  // Пользовательское КБЖУ для продукта
  Future<void> saveCustomNutritionEntry(
    String ingredientName,
    NutritionInfo per100g,
  ) async {
    nutritionService.setCustomEntry(ingredientName, per100g);
    _nutritionCache.clear();
    _filteredRecipesCache = null;
    await storage.saveCustomNutrition(nutritionService.customEntries);
    notifyListeners();
  }

  Future<int> lookupMissingNutritionWithAi(List<String> names) async {
    if (!_settings.hasEffectiveAiAccess) return 0;
    final res = await nutritionService.lookupMissingWithAi(
      missingNames: names,
      settings: _settings,
    );
    if (res.isNotEmpty) {
      await consumeFreeAiCreditIfNeeded();
      _nutritionCache.clear();
      _filteredRecipesCache = null;
      await storage.saveCustomNutrition(nutritionService.customEntries);
      notifyListeners();
    }
    return res.length;
  }

  // ==================== КАТЕГОРИИ И МЕТКИ ====================

  Future<void> saveCategory(Category category) async {
    _localMutationEpoch++;
    final idx = _categories.indexWhere((c) => c.id == category.id);
    if (idx >= 0) {
      _categories[idx] = category;
    } else {
      _categories.add(category);
    }
    _deletedIds['categories']?.remove(category.id);
    await storage.saveCategories(_categories);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> deleteCategory(String categoryId) async {
    _localMutationEpoch++;
    _categories.removeWhere((c) => c.id == categoryId && !c.isSystem);
    if (_selectedCategoryId == categoryId) {
      _selectedCategoryId = null;
      _invalidateFilterCache();
    }
    _recordDeletion('categories', categoryId);
    await storage.saveCategories(_categories);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> saveTag(RecipeTag tag) async {
    _localMutationEpoch++;
    final idx = _tags.indexWhere((t) => t.id == tag.id);
    if (idx >= 0) {
      _tags[idx] = tag;
    } else {
      _tags.add(tag);
    }
    _deletedIds['tags']?.remove(tag.id);
    await storage.saveTags(_tags);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> deleteTag(String tagId) async {
    _localMutationEpoch++;
    _tags.removeWhere((t) => t.id == tagId);
    if (_selectedTagIds.remove(tagId)) {
      _invalidateFilterCache();
    }
    _recordDeletion('tags', tagId);
    await storage.saveTags(_tags);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  // ==================== СПИСОК ПОКУПОК ====================

  Future<void> addShoppingItem({
    required String name,
    double amount = 0,
    String unit = 'г',
    String? category,
    String? recipeId,
    String? recipeTitle,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;
    _localMutationEpoch++;

    final normName = cleanName.toLowerCase().replaceAll('ё', 'е');
    final normUnit = unit.trim().toLowerCase();
    final existingIdx = _shoppingItems.indexWhere(
      (item) =>
          !item.isChecked &&
          item.name.toLowerCase().replaceAll('ё', 'е') == normName &&
          item.unit.trim().toLowerCase() == normUnit,
    );

    if (existingIdx >= 0 && amount > 0) {
      final ex = _shoppingItems[existingIdx];
      _shoppingItems[existingIdx] = ex.copyWith(
        amount: ex.amount + amount,
        recipeTitle: ex.recipeTitle ?? recipeTitle,
      );
    } else {
      _shoppingItems.insert(
        0,
        ShoppingItem(
          id: _uuid.v4(),
          name: cleanName,
          amount: amount,
          unit: unit,
          category:
              category ?? ChefFormatters.classifyShoppingDepartment(cleanName),
          recipeId: recipeId,
          recipeTitle: recipeTitle,
        ),
      );
    }

    await storage.saveShoppingItems(_shoppingItems);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<int> addIngredientsToShoppingList({
    required Recipe recipe,
    required List<Ingredient> ingredients,
    required double scaleFactor,
  }) async {
    var added = 0;
    for (final ing in ingredients) {
      await addShoppingItem(
        name: ing.name,
        amount: ing.amount * scaleFactor,
        unit: ing.unit,
        recipeId: recipe.id,
        recipeTitle: recipe.title,
      );
      added++;
    }
    return added;
  }

  Future<void> toggleShoppingItem(String id) async {
    final idx = _shoppingItems.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    _localMutationEpoch++;
    _shoppingItems[idx] = _shoppingItems[idx].copyWith(
      isChecked: !_shoppingItems[idx].isChecked,
    );
    await storage.saveShoppingItems(_shoppingItems);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> updateShoppingItemAmount(String id, double amount, String unit) async {
    final idx = _shoppingItems.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    _localMutationEpoch++;
    _shoppingItems[idx] = _shoppingItems[idx].copyWith(amount: amount, unit: unit);
    await storage.saveShoppingItems(_shoppingItems);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> removeShoppingItem(String id) async {
    _localMutationEpoch++;
    _shoppingItems.removeWhere((e) => e.id == id);
    _recordDeletion('shopping', id);
    await storage.saveShoppingItems(_shoppingItems);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> restoreShoppingItem(ShoppingItem item) async {
    if (_shoppingItems.any((e) => e.id == item.id)) return;
    _localMutationEpoch++;
    _shoppingItems.insert(0, item);
    _deletedIds['shopping']?.remove(item.id);
    await storage.saveShoppingItems(_shoppingItems);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> clearCheckedShoppingItems() async {
    _localMutationEpoch++;
    final removed = _shoppingItems.where((e) => e.isChecked).map((e) => e.id).toList();
    for (final id in removed) {
      _recordDeletion('shopping', id);
    }
    _shoppingItems.removeWhere((e) => e.isChecked);
    await storage.saveShoppingItems(_shoppingItems);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  // ==================== КАЛЕНДАРЬ МЕНЮ ====================

  List<MealPlanEntry> entriesForDate(DateTime date) {
    final target = DateTime(date.year, date.month, date.day);
    return _mealPlanEntries
        .where((e) =>
            e.date.year == target.year &&
            e.date.month == target.month &&
            e.date.day == target.day)
        .toList();
  }

  Future<void> addMealPlanEntry(MealPlanEntry entry) async {
    _localMutationEpoch++;
    _mealPlanEntries.add(entry);
    _deletedIds['mealPlan']?.remove(entry.id);
    await storage.saveMealPlan(_mealPlanEntries);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> removeMealPlanEntry(String id) async {
    _localMutationEpoch++;
    _mealPlanEntries.removeWhere((e) => e.id == id);
    _recordDeletion('mealPlan', id);
    await storage.saveMealPlan(_mealPlanEntries);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<int> sendMealPlanRangeToShopping(DateTime start, DateTime end) async {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    var totalAdded = 0;

    for (final entry in _mealPlanEntries) {
      final d = entry.normalizedDate;
      if (d.isBefore(s) || d.isAfter(e)) continue;
      final recipe = getRecipeById(entry.recipeId);
      if (recipe == null) continue;
      final scale = recipe.servings > 0 ? entry.servings / recipe.servings : 1.0;
      totalAdded += await addIngredientsToShoppingList(
        recipe: recipe,
        ingredients: recipe.ingredients,
        scaleFactor: scale,
      );
    }
    return totalAdded;
  }

  // ==================== ЗАМЕТКИ ШЕФА ====================

  Future<void> saveNote(ChefNote note) async {
    _localMutationEpoch++;
    final updated = note.copyWith(updatedAt: DateTime.now().toUtc());
    final idx = _notes.indexWhere((n) => n.id == updated.id);
    if (idx >= 0) {
      _notes[idx] = updated;
    } else {
      _notes.insert(0, updated);
    }
    _deletedIds['notes']?.remove(updated.id);
    await storage.saveNotes(_notes);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> toggleNotePin(String id) async {
    final idx = _notes.indexWhere((n) => n.id == id);
    if (idx < 0) return;
    _localMutationEpoch++;
    _notes[idx] = _notes[idx].copyWith(
      isPinned: !_notes[idx].isPinned,
      updatedAt: DateTime.now().toUtc(),
    );
    await storage.saveNotes(_notes);
    notifyListeners();
    _scheduleAutoSync();
  }

  Future<void> deleteNote(String id) async {
    _localMutationEpoch++;
    _notes.removeWhere((n) => n.id == id);
    _recordDeletion('notes', id);
    await storage.saveNotes(_notes);
    await storage.saveDeletedIds(_deletedIds);
    notifyListeners();
    _scheduleAutoSync();
  }

  // ==================== ТАЙМЕРЫ (ДЕЛЕГАЦИЯ БЕЗ REBUILD APPPROVIDER) ====================

  KitchenTimer startTimer({
    required String label,
    required int durationSeconds,
    String? recipeId,
    String? recipeTitle,
  }) {
    final created = timerService.startNewTimer(
      label: label,
      durationSeconds: durationSeconds,
      recipeId: recipeId,
      recipeTitle: recipeTitle,
    );
    unawaited(storage.saveTimers(timerService.timers));
    return created;
  }

  void toggleTimerPause(String id) {
    timerService.toggleStartPause(id);
    unawaited(storage.saveTimers(timerService.timers));
  }

  void addTimerSeconds(String id, int delta) {
    timerService.addSeconds(id, delta);
    unawaited(storage.saveTimers(timerService.timers));
  }

  void resetTimer(String id) {
    timerService.resetTimer(id);
    unawaited(storage.saveTimers(timerService.timers));
  }

  void removeTimer(String id) {
    timerService.removeTimer(id);
    unawaited(storage.saveTimers(timerService.timers));
  }

  // ==================== НАСТРОЙКИ, ТЕМА И ЯЗЫК ====================

  Future<void> updateSettings(
    AppSettings updated, {
    bool syncToCloud = false,
  }) async {
    final safeChanged = updated.localeCode != _settings.localeCode ||
        updated.themeMode != _settings.themeMode ||
        updated.cookingMode != _settings.cookingMode ||
        updated.recipeViewMode != _settings.recipeViewMode ||
        updated.measurementSystem != _settings.measurementSystem ||
        updated.homeFeedMode != _settings.homeFeedMode ||
        updated.voiceRecognitionMode != _settings.voiceRecognitionMode ||
        updated.chefName != _settings.chefName ||
        updated.autoTranslateImports != _settings.autoTranslateImports ||
        updated.autoCalculateNutritionWithAi !=
            _settings.autoCalculateNutritionWithAi ||
        updated.cookModeKeepScreenOn != _settings.cookModeKeepScreenOn ||
        updated.aiProvider != _settings.aiProvider ||
        updated.aiModel != _settings.aiModel ||
        updated.searchProxyUrl != _settings.searchProxyUrl;

    _settings = safeChanged
        ? updated.copyWith(
            settingsUpdatedAt: updated.settingsUpdatedAt ?? DateTime.now().toUtc(),
          )
        : updated;
    _viewMode = _settings.recipeViewMode;
    await storage.saveSettings(_settings);
    notifyListeners();
    if (syncToCloud || safeChanged) {
      _scheduleAutoSync();
    }
  }

  Future<void> toggleThemeQuick() async {
    final nextMode = _settings.themeMode == AppThemeMode.light
        ? AppThemeMode.dark
        : AppThemeMode.light;
    await updateSettings(
      _settings.copyWith(
        themeMode: nextMode,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  Future<void> setLocaleCode(String code) async {
    final normalized = AppSettings.normalizeLocaleCode(code);
    if (_settings.localeCode == normalized) return;
    await updateSettings(
      _settings.copyWith(
        localeCode: normalized,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
    await _relocalizeUntouchedSeedsIfNeeded(normalized);
  }

  /// Если база ещё содержит только исходные стартовые карточки (например, во время
  /// онбординга или сразу после установки), переключает их на выбранный язык.
  Future<void> _relocalizeUntouchedSeedsIfNeeded(String localeCode) async {
    final onlySeedRecipes = _recipes.isNotEmpty &&
        _recipes.every((r) => ChefSeedData.seedRecipeIds.contains(r.id));
    final onlySeedNotes =
        _notes.every((n) => ChefSeedData.seedNoteIds.contains(n.id));

    if (!onlySeedRecipes && _settings.hasCompletedOnboarding) {
      return;
    }

    var changed = false;
    if (onlySeedRecipes) {
      final localizedById = {
        for (final r in ChefSeedData.buildSeedRecipes(localeCode: localeCode))
          r.id: r,
      };
      _recipes = _recipes
          .map((existing) => localizedById[existing.id] ?? existing)
          .toList();
      await storage.saveRecipes(_recipes);
      changed = true;
    }

    if (onlySeedNotes && _notes.isNotEmpty) {
      final localizedNotesById = {
        for (final n in ChefSeedData.buildSeedNotes(localeCode: localeCode))
          n.id: n,
      };
      _notes = _notes
          .map((existing) => localizedNotesById[existing.id] ?? existing)
          .toList();
      await storage.saveNotes(_notes);
      changed = true;
    }

    final onlySeedShopping = _shoppingItems.isNotEmpty &&
        _shoppingItems.every((s) => s.id.startsWith('shop_seed_'));
    if (onlySeedShopping) {
      _shoppingItems = List<ShoppingItem>.from(
        ChefSeedData.buildSeedShoppingItems(localeCode: localeCode),
      );
      await storage.saveShoppingItems(_shoppingItems);
      changed = true;
    }

    final onlySeedPlan = _mealPlanEntries.isNotEmpty &&
        _mealPlanEntries.every((m) => m.id.startsWith('mp_seed_'));
    if (onlySeedPlan) {
      _mealPlanEntries =
          ChefSeedData.buildSeedMealPlan(localeCode: localeCode);
      await storage.saveMealPlan(_mealPlanEntries);
      changed = true;
    }

    if (changed) {
      _invalidateRecipeCaches();
      notifyListeners();
    }
  }

  Future<void> toggleLocaleQuick() async {
    final next = _settings.localeCode == 'ru' ? 'en' : 'ru';
    await setLocaleCode(next);
  }

  Future<void> setMeasurementSystem(MeasurementSystem system) async {
    if (_settings.measurementSystem == system) return;
    await updateSettings(
      _settings.copyWith(
        measurementSystem: system,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  Future<void> setChefName(String name) async {
    final cleaned = name.trim();
    if (_settings.chefName == cleaned) return;
    await updateSettings(
      _settings.copyWith(
        chefName: cleaned,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  Future<void> setCookingMode(String mode) async {
    final normalized = AppSettings.normalizeCookingMode(mode);
    if (_settings.cookingMode == normalized) return;
    await updateSettings(
      _settings.copyWith(
        cookingMode: normalized,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  Future<void> setVoiceRecognitionMode(VoiceRecognitionMode mode) async {
    if (_settings.voiceRecognitionMode == mode) return;
    await updateSettings(
      _settings.copyWith(
        voiceRecognitionMode: mode,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
      syncToCloud: true,
    );
  }

  Future<void> setStoragePreference(String pref) async {
    final normalized = AppSettings.normalizeStoragePreference(pref);
    if (_settings.storagePreference == normalized) return;
    await updateSettings(_settings.copyWith(storagePreference: normalized));
  }

  Future<void> setDeveloperModeEnabled(bool enabled) async {
    if (_settings.developerModeEnabled == enabled) return;
    await updateSettings(_settings.copyWith(developerModeEnabled: enabled));
  }

  Future<void> completeOnboarding({
    String? localeCode,
    AppThemeMode? themeMode,
    String? storagePreference,
    String? cookingMode,
  }) async {
    final nextLocale = localeCode != null
        ? AppSettings.normalizeLocaleCode(localeCode)
        : _settings.localeCode;
    await updateSettings(
      _settings.copyWith(
        hasCompletedOnboarding: true,
        localeCode: nextLocale,
        themeMode: themeMode,
        storagePreference: storagePreference,
        cookingMode: cookingMode,
        settingsUpdatedAt: DateTime.now().toUtc(),
      ),
    );
    await _relocalizeUntouchedSeedsIfNeeded(nextLocale);
  }

  // ==================== ТЕХКАРТА (.chefcard) И ПЕРЕВОД РЕЦЕПТОВ ====================

  /// Собрать самодостаточную техкарту `.chefcard` (с фото, подписью шефа и вложенными ЗАГОТОВКАМИ)
  Future<RecipeCardPayload> buildRecipeCardPayload(Recipe recipe) async {
    final lookup = recipesById;
    final collectedSubs = <String, Recipe>{};

    void collectDeps(Recipe current) {
      for (final ing in current.ingredients) {
        final subId = ing.subRecipeId;
        if (subId != null &&
            subId.isNotEmpty &&
            subId != recipe.id &&
            !collectedSubs.containsKey(subId)) {
          final sub = lookup[subId];
          if (sub != null) {
            collectedSubs[subId] = sub;
            collectDeps(sub);
          }
        }
      }
    }

    collectDeps(recipe);

    // Если у рецепта встроенный asset: (например, фирменный Zucchini Brownies),
    // пакуем его в photoBase64, чтобы карточка открылась с фото на любом устройстве.
    Recipe exportRecipe = recipe;
    final rawUrl = recipe.photoUrl?.trim() ?? '';
    if ((recipe.photoBase64 == null || recipe.photoBase64!.isEmpty) &&
        rawUrl.startsWith('asset:')) {
      try {
        final assetPath = rawUrl.substring('asset:'.length).trim();
        final data = await rootBundle.load(assetPath);
        exportRecipe = recipe.copyWith(
          photoBase64: base64Encode(data.buffer.asUint8List()),
          clearPhotoUrl: true,
        );
      } catch (_) {}
    }

    final usedCatIds = <String>{
      ...exportRecipe.categoryIds,
      for (final sub in collectedSubs.values) ...sub.categoryIds,
    };
    final usedTagIds = <String>{
      ...exportRecipe.tagIds,
      for (final sub in collectedSubs.values) ...sub.tagIds,
    };

    return RecipeCardPayload(
      sharedByChef: effectiveChefName,
      sharedAt: DateTime.now().toUtc(),
      recipe: exportRecipe,
      subRecipes: collectedSubs.values.toList(),
      categories:
          _categories.where((c) => usedCatIds.contains(c.id)).toList(),
      tags: _tags.where((t) => usedTagIds.contains(t.id)).toList(),
    );
  }

  /// Импортировать полученную техкарту `.chefcard` (включая её вложенные ЗАГОТОВКИ и категории)
  Future<Recipe> importRecipeCard(RecipeCardPayload card) async {
    final now = DateTime.now().toUtc();

    // 1. Добавить недостающие категории и теги
    var catsChanged = false;
    final existingCatIds = _categories.map((c) => c.id).toSet();
    for (final cat in card.categories) {
      if (cat.id.isNotEmpty && !existingCatIds.contains(cat.id)) {
        _categories.add(cat);
        existingCatIds.add(cat.id);
        catsChanged = true;
      }
    }
    if (catsChanged) await storage.saveCategories(_categories);

    var tagsChanged = false;
    final existingTagIds = _tags.map((t) => t.id).toSet();
    for (final tag in card.tags) {
      if (tag.id.isNotEmpty && !existingTagIds.contains(tag.id)) {
        _tags.add(tag);
        existingTagIds.add(tag.id);
        tagsChanged = true;
      }
    }
    if (tagsChanged) await storage.saveTags(_tags);

    // 2. Добавить вложенные заготовки (если их ещё нет в книге)
    for (final sub in card.subRecipes) {
      if (getRecipeById(sub.id) == null) {
        await saveRecipe(
          sub.copyWith(
            isImported: true,
            updatedAt: now,
          ),
        );
      }
    }

    // 3. Сохранить сам рецепт (при совпадении ID создаём новую копию, чтобы не затереть чужую правку)
    final hasConflict = getRecipeById(card.recipe.id) != null;
    final targetId = hasConflict ? _uuid.v4() : (card.recipe.id.isEmpty ? _uuid.v4() : card.recipe.id);
    final imported = card.recipe.copyWith(
      id: targetId,
      isImported: true,
      createdAt: now,
      updatedAt: now,
    );
    await saveRecipe(imported);
    return imported;
  }

  /// Перевести рецепт на текущий язык приложения:
  /// 1) ИИ (если подключён API-ключ),
  /// 2) Бесплатный онлайн-перевод всей техкарты (название, описание, ингредиенты, заметки и шаги),
  /// 3) Офлайн-словарь ингредиентов, единиц и заметок (если нет интернета).
  Future<({Recipe recipe, bool usedAi})> translateRecipeToAppLanguage(
    Recipe recipe, {
    bool saveToBook = false,
  }) async {
    final targetLocale = _settings.localeCode;
    Recipe? result;
    var translatedFully = false;

    if (_settings.hasEffectiveAiAccess) {
      try {
        result = await aiService.translateRecipe(
          recipe: recipe,
          settings: _settings,
          targetLocale: targetLocale,
        );
        if (result != null) {
          translatedFully = true;
          await consumeFreeAiCreditIfNeeded();
        }
      } catch (_) {}
    }

    if (result == null) {
      try {
        result = await freeTranslationService.translateRecipe(
          recipe,
          targetLocale: targetLocale,
        );
        if (result != null) translatedFully = true;
      } catch (_) {}
    }

    result ??= UnitConverterService.translateIngredientsOffline(
      recipe,
      targetLocale: targetLocale,
      nutritionService: nutritionService,
    );

    if (saveToBook && getRecipeById(recipe.id) != null) {
      await saveRecipe(result);
    }
    return (recipe: result, usedAi: translatedFully);
  }

  // ==================== ЛИМИТ БЕСПЛАТНЫХ ИИ-ПРОБНЫХ ДЕЙСТВИЙ ====================

  /// Списать 1 бесплатное ИИ-действие (если нет собственного API-ключа и не активен Pro).
  Future<bool> consumeFreeAiCreditIfNeeded() async {
    if (_settings.hasProAiAccess) return true;
    if (_settings.freeAiCreditsRemaining <= 0) return false;
    await updateSettings(
      _settings.copyWith(
        freeAiCreditsRemaining: _settings.freeAiCreditsRemaining - 1,
      ),
      syncToCloud: false,
    );
    return true;
  }

  /// Сбросить счётчик бесплатных AI-запросов (для тестирования).
  Future<void> resetFreeAiCredits({
    int credits = AppSettings.defaultFreeAiCredits,
  }) async {
    await updateSettings(
      _settings.copyWith(freeAiCreditsRemaining: credits),
      syncToCloud: false,
    );
  }

  // ==================== СИНХРОНИЗАЦИЯ И JSON БЭКАП ====================

  Map<String, dynamic> buildSafeSettingsMap() => {
        'themeMode': _settings.themeMode.name,
        'localeCode': _settings.localeCode,
        'cookingMode': _settings.cookingMode,
        'autoTranslateImports': _settings.autoTranslateImports,
        'autoCalculateNutritionWithAi': _settings.autoCalculateNutritionWithAi,
        'defaultGridView': _settings.recipeViewMode == RecipeViewMode.grid,
        'recipeViewMode': _settings.recipeViewMode.name,
        'measurementSystem': _settings.measurementSystem.name,
        'homeFeedMode': _settings.homeFeedMode.name,
        'voiceRecognitionMode': _settings.voiceRecognitionMode.name,
        if (_settings.chefName.isNotEmpty) 'chefName': _settings.chefName,
        if (_settings.settingsUpdatedAt != null)
          'settingsUpdatedAt':
              _settings.settingsUpdatedAt!.toUtc().toIso8601String(),
        'cookModeKeepScreenOn': _settings.cookModeKeepScreenOn,
        'aiProvider': _settings.aiProvider.name,
        'aiModel': _settings.aiModel,
        'freeAiCreditsRemaining': _settings.freeAiCreditsRemaining,
        'isChefBookPro': _settings.isChefBookPro,
        if (_settings.searchProxyUrl != null)
          'searchProxyUrl': _settings.searchProxyUrl,
      };

  ChefBookBackupPayload buildBackupPayload() {
    return ChefBookBackupPayload(
      schemaVersion: StorageRepository.currentSchemaVersion,
      exportedAt: DateTime.now().toUtc(),
      appVersion: UpdateService.currentVersion,
      recipes: _recipes,
      books: _books,
      categories: _categories,
      tags: _tags,
      shoppingItems: _shoppingItems,
      mealPlanEntries: _mealPlanEntries,
      notes: _notes,
      deletedIds: _deletedIds,
      safeSettings: buildSafeSettingsMap(),
    );
  }

  String exportBackupJsonPretty() {
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(buildBackupPayload().toJson());
  }

  Future<SyncResult> importBackupJson(
    String rawJson, {
    bool merge = true,
    String? targetBookId,
  }) async {
    final now = DateTime.now().toUtc();
    final isEn = _settings.isEnglish;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return SyncResult(
          success: false,
          message: isEn
              ? 'Invalid backup file format (expected JSON object)'
              : 'Некорректный формат файла бэкапа (ожидается JSON-объект)',
          timestamp: now,
        );
      }
      var incoming = ChefBookBackupPayload.fromJson(decoded);
      if (targetBookId != null && targetBookId.trim().isNotEmpty) {
        incoming = ChefBookBackupPayload(
          schemaVersion: incoming.schemaVersion,
          exportedAt: incoming.exportedAt,
          appVersion: incoming.appVersion,
          recipes: incoming.recipes
              .map((r) => r.copyWith(bookId: targetBookId.trim()))
              .toList(),
          books: incoming.books,
          categories: incoming.categories,
          tags: incoming.tags,
          shoppingItems: incoming.shoppingItems,
          mealPlanEntries: incoming.mealPlanEntries,
          notes: incoming.notes,
          deletedIds: incoming.deletedIds,
          safeSettings: incoming.safeSettings,
        );
      }
      final target = merge
          ? GoogleDriveSyncService.mergePayloads(
              local: buildBackupPayload(),
              remote: incoming,
            )
          : incoming;

      await _applyPayload(target, forceApplySettings: !merge);
      await updateSettings(
        _settings.copyWith(
          lastSyncAt: now,
          lastSyncStatus: isEn
              ? 'Backup restored (${merge ? 'merged' : 'replaced'}): ${target.recipes.length} recipes'
              : 'База обновлена (${merge ? 'объединено' : 'заменено'}): ${target.recipes.length} рец.',
        ),
      );
      return SyncResult(
        success: true,
        message: isEn
            ? 'Restored (${merge ? 'merged' : 'replaced'}): ${target.recipes.length} recipes, ${target.notes.length} notes'
            : 'Восстановлено (${merge ? 'объединено' : 'заменено'}): ${target.recipes.length} рецептов, ${target.notes.length} заметок',
        recipesMerged: target.recipes.length,
        notesMerged: target.notes.length,
        timestamp: now,
        mergedPayload: target,
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: isEn ? 'File read error: $e' : 'Ошибка чтения файла: $e',
        timestamp: now,
      );
    }
  }

  void _scheduleAutoSync() {
    if (!_settings.autoSyncOnChanges) return;
    if (_settings.connectedGoogleEmail == null ||
        _settings.connectedGoogleEmail!.trim().isEmpty) {
      return;
    }
    if (_settings.storagePreference != AppSettings.storageGoogleDrive) return;

    _autoSyncDebounce?.cancel();
    _autoSyncDebounce = Timer(autoSyncDebounceDuration, () {
      unawaited(syncWithGoogleDrive(allowInteractiveSignIn: false));
    });
  }

  /// Тихое восстановление Google-сессии и фоновая синхронизация 1 раз при запуске
  Future<void> syncWithGoogleDriveSilentlyOnStartup() async {
    if (_didStartupSilentSync) return;
    _didStartupSilentSync = true;
    if (!_settings.autoSyncOnChanges) return;
    if (_settings.connectedGoogleEmail == null ||
        _settings.connectedGoogleEmail!.trim().isEmpty) {
      return;
    }
    if (_settings.storagePreference != AppSettings.storageGoogleDrive) return;

    final silent = await driveSyncService.signInSilently(_settings);
    if (!silent.success) return;
    await syncWithGoogleDrive(allowInteractiveSignIn: false);
  }

  Future<({bool success, String message})> signInGoogle() async {
    _isSyncing = true;
    notifyListeners();
    try {
      final res = await driveSyncService.signIn(_settings);
      if (res.success && res.email != null) {
        await updateSettings(
          _settings.copyWith(
            connectedGoogleEmail: res.email,
            storagePreference: AppSettings.storageGoogleDrive,
            autoSyncOnChanges: true,
          ),
        );
      }
      return (success: res.success, message: res.message);
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> signOutGoogle() async {
    _autoSyncDebounce?.cancel();
    _pendingAutoSync = false;
    await driveSyncService.signOut();
    await updateSettings(
      _settings.copyWith(clearConnectedGoogleEmail: true),
    );
  }

  Future<SyncResult> syncWithGoogleDrive({
    bool allowInteractiveSignIn = true,
  }) async {
    if (_isSyncing) {
      if (!allowInteractiveSignIn) {
        _pendingAutoSync = true;
      }
      return SyncResult(
        success: false,
        message: _settings.isEnglish
            ? 'Sync already in progress...'
            : 'Синхронизация уже выполняется...',
        timestamp: DateTime.now().toUtc(),
      );
    }
    _autoSyncDebounce?.cancel();
    _isSyncing = true;
    notifyListeners();
    try {
      await flushPendingSaves();
      final epochAtStart = _localMutationEpoch;
      final result = await driveSyncService.syncWithDrive(
        localPayload: buildBackupPayload(),
        settings: _settings,
        allowInteractiveSignIn: allowInteractiveSignIn,
      );
      if (result.success && result.mergedPayload != null) {
        final mutatedDuringSync = _localMutationEpoch != epochAtStart;
        final payloadToApply = mutatedDuringSync
            ? GoogleDriveSyncService.mergePayloads(
                local: buildBackupPayload(),
                remote: result.mergedPayload!,
              )
            : result.mergedPayload!;
        await _applyPayload(payloadToApply);
        await updateSettings(
          _settings.copyWith(
            connectedGoogleEmail:
                driveSyncService.currentUser?.email ?? _settings.connectedGoogleEmail,
            lastSyncAt: result.timestamp,
            lastSyncStatus: result.message,
          ),
        );
        if (mutatedDuringSync) {
          _pendingAutoSync = true;
        }
      } else {
        await updateSettings(
          _settings.copyWith(lastSyncStatus: result.message),
        );
      }
      return result;
    } finally {
      _isSyncing = false;
      notifyListeners();
      if (_pendingAutoSync) {
        _pendingAutoSync = false;
        _scheduleAutoSync();
      }
    }
  }

  Future<void> resetToDemoData() async {
    _books = [RecipeBook.defaultPersonal(localeCode: _settings.localeCode)];
    _selectedBookId = null;
    _categories = List<Category>.from(ChefSeedData.categories);
    _tags = List<RecipeTag>.from(ChefSeedData.tags);
    _recipes = ChefSeedData.buildSeedRecipes(localeCode: _settings.localeCode);
    _notes = ChefSeedData.buildSeedNotes(localeCode: _settings.localeCode);
    _mealPlanEntries =
        ChefSeedData.buildSeedMealPlan(localeCode: _settings.localeCode);
    _deletedIds = {};
    _invalidateRecipeCaches();
    _recipesSaveDebounce?.cancel();
    _hasPendingRecipesSave = false;
    await storage.saveFullPayload(buildBackupPayload());
    resetAllFilters(clearBook: true);
    notifyListeners();
  }

  Future<void> _applyPayload(
    ChefBookBackupPayload payload, {
    bool forceApplySettings = false,
  }) async {
    _recipes = List<Recipe>.from(payload.recipes);
    if (payload.books.isNotEmpty) {
      _books = List<RecipeBook>.from(payload.books);
    }
    _categories = payload.categories.isNotEmpty
        ? List<Category>.from(payload.categories)
        : List<Category>.from(ChefSeedData.categories);
    _tags = List<RecipeTag>.from(payload.tags);
    _shoppingItems = List<ShoppingItem>.from(payload.shoppingItems);
    _mealPlanEntries = List<MealPlanEntry>.from(payload.mealPlanEntries);
    _notes = List<ChefNote>.from(payload.notes);
    _deletedIds = payload.deletedIds.map(
      (k, v) => MapEntry(k, Map<String, String>.from(v)),
    );
    _ensureBooksAndMigrateFuji();
    _invalidateRecipeCaches();
    _recipesSaveDebounce?.cancel();
    _hasPendingRecipesSave = false;
    await storage.saveFullPayload(buildBackupPayload());
    final safe = payload.safeSettings;
    if (safe != null && safe.isNotEmpty) {
      final remoteSettingsAt = DateTime.tryParse(
        safe['settingsUpdatedAt']?.toString() ?? '',
      )?.toUtc();
      final localSettingsAt = _settings.settingsUpdatedAt;
      final shouldApplyRemoteSettings = forceApplySettings ||
          localSettingsAt == null ||
          (remoteSettingsAt != null && remoteSettingsAt.isAfter(localSettingsAt));

      if (shouldApplyRemoteSettings) {
        final restoredProxy = safe['searchProxyUrl']?.toString();
        final restoredViewMode = safe['recipeViewMode'] != null
            ? RecipeViewMode.fromString(
                safe['recipeViewMode']?.toString(),
                fallbackGrid: safe['defaultGridView'] != false,
              )
            : (safe['defaultGridView'] is bool
                ? ((safe['defaultGridView'] as bool)
                    ? RecipeViewMode.grid
                    : RecipeViewMode.list)
                : null);
        _settings = _settings.copyWith(
          themeMode: safe['themeMode'] != null
              ? AppThemeMode.fromString(safe['themeMode']?.toString())
              : null,
          localeCode: safe['localeCode']?.toString(),
          cookingMode: safe['cookingMode']?.toString(),
          autoTranslateImports: safe['autoTranslateImports'] is bool
              ? safe['autoTranslateImports'] as bool
              : null,
          autoCalculateNutritionWithAi:
              safe['autoCalculateNutritionWithAi'] is bool
                  ? safe['autoCalculateNutritionWithAi'] as bool
                  : null,
          recipeViewMode: restoredViewMode,
          measurementSystem: safe['measurementSystem'] != null
              ? MeasurementSystem.fromString(
                  safe['measurementSystem']?.toString(),
                )
              : null,
          homeFeedMode: safe['homeFeedMode'] != null
              ? HomeFeedMode.fromString(safe['homeFeedMode']?.toString())
              : null,
          voiceRecognitionMode: safe['voiceRecognitionMode'] != null
              ? VoiceRecognitionMode.fromString(
                  safe['voiceRecognitionMode']?.toString(),
                )
              : null,
          chefName: safe['chefName']?.toString(),
          settingsUpdatedAt: remoteSettingsAt ?? payload.exportedAt,
          cookModeKeepScreenOn: safe['cookModeKeepScreenOn'] is bool
              ? safe['cookModeKeepScreenOn'] as bool
              : null,
          aiProvider: safe['aiProvider'] != null
              ? AiProvider.fromString(safe['aiProvider']?.toString())
              : null,
          aiModel: safe['aiModel']?.toString(),
          searchProxyUrl:
              (restoredProxy != null && restoredProxy.trim().isNotEmpty)
                  ? restoredProxy.trim()
                  : null,
          freeAiCreditsRemaining: safe['freeAiCreditsRemaining'] is num
              ? (safe['freeAiCreditsRemaining'] as num).toInt().clamp(0, 999)
              : null,
          isChefBookPro: safe['isChefBookPro'] is bool
              ? safe['isChefBookPro'] as bool
              : null,
        );
        _viewMode = _settings.recipeViewMode;
        await storage.saveSettings(_settings);
      }
    }
    notifyListeners();
  }

  void _recordDeletion(String bucket, String id) {
    final map = _deletedIds.putIfAbsent(bucket, () => {});
    map[id] = DateTime.now().toUtc().toIso8601String();
  }
}
