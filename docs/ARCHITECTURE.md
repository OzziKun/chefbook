# Архитектура и техническая спецификация — ChefBook (Мобильное приложение для повара)

> **Целевая платформа:** Flutter 3.50.0 / Dart 3.14.0 (Android APK + Flutter Web)  
> **Рабочая директория проекта:** `/home/antigravity/chef_recipe_box`  
> **Язык интерфейса:** Русский (RU) с поддержкой импорта и поиска рецептов на RU/EN  

---

## 1. Обзор системы и архитектурные принципы

**ChefBook** — кроссплатформенное приложение для профессиональных поваров и увлечённых кулинаров, вдохновлённое *My Recipe Box*, но расширенное инструментами профессиональной кухни:

- **Техкарты и заготовки (ПФ / Sub-recipes):** любой рецепт можно пометить как «Заготовка» (`isPrep = true`) и использовать как ингредиент внутри других рецептов с автоматическим рекурсивным пересчётом веса и КБЖУ.
- **Пересчёт выходов:** масштабирование ингредиентов как по количеству порций (`servings`), так и по целевому весу выхода готового блюда (`targetYieldGrams`, с учётом ужарки/уварки).
- **Умный импорт из сети (2-уровневый пайплайн):** бесплатный локальный парсер (Schema.org JSON-LD / Microdata / OpenGraph / HTML-эвристика) + ИИ-фолбэк (Gemini / OpenAI) для сложных сайтов, перевода на русский и дорасчёта КБЖУ.
- **Встроенный офлайн-движок КБЖУ:** справочник 150+ кулинарных ингредиентов (RU/EN), конвертация объёмных и штучных мер в граммы, рекурсия по заготовкам, ручная корректировка и ИИ-фолбэк.
- **Кухонный режим и мультитаймеры:** пошаговое приготовление с автоизвлечением таймеров из текста шагов, одновременным запуском нескольких таймеров поверх всех вкладок и расчётом списка покупок / плана меню.
- **Синхронизация и бэкап:** Google Drive v3 REST API (умное слияние по меткам времени `updatedAt`) + мгновенный локальный JSON-бэкап/восстановление без привязки к облаку.

### Архитектурная схема слоёв

```mermaid
flowchart TD
    UI["UI Layer (Screens & Widgets)\nMaterial 3 • Adaptive Android & Web"]
    PROV["State Layer (lib/providers/)\nProvider / ChangeNotifier"]
    SVC["Domain & Services (lib/services/)\nNutrition • Importer • Search • DriveSync • Timer"]
    REPO["Storage Layer (lib/repositories/)\nStorageRepository (JSON over SharedPreferences)"]
    EXT["External APIs\nTheMealDB • Web URLs • Gemini/OpenAI • Google Drive v3 REST"]

    UI --> PROV
    PROV --> SVC
    PROV --> REPO
    SVC --> REPO
    SVC --> EXT
```

---

## 2. Технологический стек и кроссплатформенная безопасность (Android + Web)

### 2.1. Базовый стек

| Компонент | Выбор | Обоснование |
|---|---|---|
| **SDK** | Flutter `3.50.0`, Dart `3.14.0` | Единая кодовая база для Android APK и Web (CanvasKit / Skwasm). |
| **State Management** | `provider: ^6.1.5+1` | Нулевой оверхед на codegen (`build_runner` не нужен), быстрая сборка, прозрачная реактивность через `ChangeNotifier`, `Consumer`, `Selector` и `MultiProvider`. |
| **Локальное хранилище** | `shared_preferences: ^2.5.6` + `StorageRepository` (JSON) | 100% идентичная работа на Android (SharedPreferences XML) и Web (`window.localStorage`), отсутствие нативных FFI/C++ зависимостей (`sqflite`, `isar` исключены). |
| **Хранение фото** | URL (`photoUrl`) или сжатый Base64 (`photoBase64`) | Чтение через кроссплатформенный `XFile.readAsBytes()` (`image_picker`), рендер через `Image.memory` / `Image.network`. Фото автоматически попадают в JSON-бэкап Google Drive без отдельной файловой системы. |
| **Google Drive API** | `google_sign_in: ^6.3.0` + прямые REST-вызовы через `http` | Исключает тяжёлый пакет `googleapis` и конфликты транзитивных версий между Android и Web. |

### 2.2. Проверенный `pubspec.yaml` (совместимость с Flutter 3.50 / Dart 3.14)

```yaml
name: chef_recipe_box
description: ChefBook — профессиональная книга рецептов и техкарт для повара.
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: ^3.14.0
  flutter: ">=3.50.0"

dependencies:
  flutter:
    sdk: flutter
  flutter_localizations:
    sdk: flutter

  # State Management
  provider: ^6.1.5+1

  # Cross-platform Storage (Android + Web)
  shared_preferences: ^2.5.6

  # Networking & HTML Parsing
  http: ^1.6.0
  html: ^0.15.7

  # Media, Files & Sharing
  image_picker: ^1.2.4
  file_picker: ^13.6.1
  share_plus: ^13.3.1
  url_launcher: ^6.3.3

  # Auth (Google Drive OAuth 2.0)
  google_sign_in: ^6.3.0

  # Utilities & Formatting
  intl: ^0.20.3
  uuid: ^4.7.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0

flutter:
  uses-material-design: true
```

### 2.3. Критические правила кроссплатформенной безопасности (Zero Crashes на Web и Android)

1. **Полный запрет `dart:io` в бизнес-логике и UI:**
   - Нигде в `lib/models/`, `lib/services/`, `lib/providers/`, `lib/screens/`, `lib/widgets/` нельзя импортировать `dart:io` (`File`, `Platform.isAndroid`, `Directory`).
   - Определение платформы — строго через `package:flutter/foundation.dart` (`kIsWeb`, `defaultTargetPlatform`).
2. **Работа с изображениями (`image_picker`):**
   - Всегда задавать лимит сжатия при выборе фото:
     ```dart
     final XFile? picked = await ImagePicker().pickImage(
       source: source,
       maxWidth: 1024,
       maxHeight: 1024,
       imageQuality: 75,
     );
     final Uint8List bytes = await picked.readAsBytes();
     final String base64Photo = base64Encode(bytes);
     ```
   - Ограничение размера: если `bytes.lengthInBytes > 350 * 1024` (350 КБ), показать предупреждение и при необходимости повторно сжать/уменьшить на Android или предупредить о квоте Web `localStorage` (~5–10 МБ на домен).
3. **Работа с файлами (`file_picker` v13 и `share_plus` v13):**
   - Импорт JSON-бэкапа: обязательно передавать `withData: true` в `FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true)`, чтобы на Web гарантированно получать `result.files.single.bytes` без обращения к `path`.
   - Экспорт JSON-бэкапа: использовать современный API `share_plus` v13 (`SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, name: 'chefbook_backup.json', mimeType: 'application/json')], text: 'Резервная копия ChefBook'))`) + условный хелпер `lib/utils/file_export_helper.dart` (на Web — мгновенное скачивание файла через `package:web/web.dart` Blob + `<a download>`, на Android — `SharePlus`).
4. **Почему `google_sign_in: ^6.3.0` (а не `7.x`):**
   - В ветке `6.3.x` сохраняется единый, предсказуемый кроссплатформенный API (`GoogleSignIn(scopes: [...])`, `signIn()`, `signInSilently()`, `account.authHeaders`) для Android и Web, без необходимости переписывать поток авторизации на `renderButton`-only виджет для Web.
5. **Хранилище и квота Web `localStorage`:**
   - Данные разделены по независимым ключам `SharedPreferences` (неймспейсы), чтобы обновление одного таймера или элемента списка покупок не пересериализовывало все рецепты с фотографиями:
     - `chefbook_schema_version` (`int`, текущая `1`)
     - `chefbook_recipes_v1` (`String` JSON array)
     - `chefbook_categories_v1` (`String` JSON array)
     - `chefbook_tags_v1` (`String` JSON array)
     - `chefbook_shopping_v1` (`String` JSON array)
     - `chefbook_meal_plan_v1` (`String` JSON array)
     - `chefbook_notes_v1` (`String` JSON array)
     - `chefbook_timers_v1` (`String` JSON array)
     - `chefbook_settings_v1` (`String` JSON object)
     - `chefbook_deleted_ids_v1` (`String` JSON map `{"recipes": {"id": "isoDate"}, ...}` для синхронизации удалений)
   - Все операции `save*` обёрнуты в `try/catch` с обработкой `QuotaExceededError` на Web.

---

## 3. Модели данных (`lib/models/`)

Все модели — иммутабельные Dart-классы с методами `copyWith(...)`, `Map<String, dynamic> toJson()`, `factory Model.fromJson(Map<String, dynamic> json)`, устойчивые к отсутствующим/null полям при миграции версий.

### 3.1. `Recipe` (`lib/models/recipe.dart`)

Основная сущность — рецепт / технологическая карта блюда или заготовки (ПФ).

```dart
class Recipe {
  final String id;                        // UUID v4
  final String title;                     // Название блюда / заготовки
  final String description;               // Описание, подача, органолептика
  final List<String> categoryIds;         // Связь с Category.id
  final List<String> tagIds;              // Связь с RecipeTag.id
  final String? photoUrl;                 // Внешний URL изображения
  final String? photoBase64;              // Локальное фото в Base64 (без data: префикса)
  final int placeholderColorIndex;        // 0..7 индекс градиента-заглушки
  final int prepTimeMinutes;              // Время подготовки (мин)
  final int cookTimeMinutes;              // Время приготовления (мин)
  final int servings;                     // Базовое кол-во порций (>= 1)
  final double? targetYieldGrams;         // Выход готового блюда (г) с учётом уварки/ужарки; если null — сумма весов ингредиентов
  final bool isFavorite;                  // Избранное
  final bool isPrep;                      // true = Заготовка (ПФ), можно вставлять как subRecipeId в другие рецепты
  final String? sourceUrl;                // URL источника (если импортировано из сети)
  final List<Ingredient> ingredients;     // Список ингредиентов / полуфабрикатов
  final List<RecipeStep> steps;           // Пошаговая технология
  final NutritionInfo? manualNutritionOverride; // Ручное переопределение КБЖУ на 100 г (если повар задал вручную)
  final DateTime createdAt;               // UTC timestamp создания
  final DateTime updatedAt;               // UTC timestamp последнего изменения (ключ для sync merge)
  final DateTime? lastViewedAt;           // Для блока «Недавно открытые»

  int get totalTimeMinutes => prepTimeMinutes + cookTimeMinutes;
  bool get hasPhoto => (photoBase64 != null && photoBase64!.isNotEmpty) ||
                       (photoUrl != null && photoUrl!.isNotEmpty);
}
```

### 3.2. `Ingredient` (`lib/models/ingredient.dart`)

Поддерживает обычные продукты и вложенные рецепты-заготовки (`subRecipeId`).

```dart
class Ingredient {
  final String id;                              // UUID v4
  final String name;                            // Название (или кэш названия заготовки)
  final double amount;                          // Количество (>= 0; 0 допустимо для «по вкусу»)
  final String unit;                            // Нормализованная единица: г, кг, мл, л, шт, ст.л., ч.л., стакан, зубчик, щепотка, пучок, банк, по вкусу
  final String? subRecipeId;                    // Опциональная ссылка на Recipe.id (где isPrep == true)
  final NutritionInfo? nutritionPer100gOverride;// Ручное КБЖУ на 100 г для редкого ингредиента
  final String? note;                           // Уточнение («мелкий кубик», «комнатной t°», «без костей»)

  bool get isSubRecipe => subRecipeId != null && subRecipeId!.isNotEmpty;
}
```

> **Правило пересчёта техкарты:**
> - По порциям: `scaleFactor = requestedServings / recipe.servings`.
> - По целевому весу выхода: `scaleFactor = requestedYieldGrams / baseYieldGrams`.
> - Каждый ингредиент с `amount > 0` масштабируется как `amount * scaleFactor` с умным округлением (`г`/`мл` до целых при `>= 10`, иначе до 1 знака; `шт`/`ст.л.` до 0.25 или 0.5).

### 3.3. `RecipeStep` (`lib/models/recipe_step.dart`)

```dart
class RecipeStep {
  final String id;           // UUID v4
  final int order;           // Порядковый номер шага (1-based)
  final String instruction;  // Текст технологического шага
  final int? timerSeconds;   // Опциональный встроенный таймер (например, 900 для 15 мин)
  final String? tip;         // Совет шефа / контрольная точка (t° внутри, текстура)
}
```

### 3.4. `Category` (`lib/models/category.dart`)

```dart
class Category {
  final String id;        // Например, 'cat_soups' или UUID
  final String name;      // Название категории
  final String iconName;  // Ключ из маппинга иконок Material Icons (см. ниже)
  final int colorValue;   // ARGB int (например, 0xFFE65100)
  final bool isSystem;    // Системные категории нельзя удалить, можно переименовать/скрыть
}
```

**Системные категории по умолчанию (`seedCategories`):**
1. `cat_breakfast` — Завтраки (`free_breakfast`)
2. `cat_soups` — Супы (`soup_kitchen`)
3. `cat_mains` — Горячее (`dinner_dining`)
4. `cat_salads` — Салаты и закуски (`eco`)
5. `cat_sides` — Гарниры (`rice_bowl`)
6. `cat_prep` — Соусы и заготовки (`science` / `blender`)
7. `cat_bakery` — Выпечка и десерты (`bakery_dining`)
8. `cat_drinks` — Напитки (`local_cafe`)

### 3.5. `RecipeTag` (`lib/models/recipe_tag.dart`)

```dart
class RecipeTag {
  final String id;        // UUID или системный slug
  final String name;      // Название тега («Заготовка», «Быстро», «Веган», «Острое», «Шеф-меню», «Без глютена»)
  final int colorValue;   // ARGB int
}
```

### 3.6. `NutritionInfo` и `NutritionCalculationResult` (`lib/models/nutrition_info.dart`)

```dart
class NutritionInfo {
  final double calories; // ккал
  final double protein;  // белки, г
  final double fat;      // жиры, г
  final double carbs;    // углеводы, г

  const NutritionInfo({
    this.calories = 0,
    this.protein = 0,
    this.fat = 0,
    this.carbs = 0,
  });

  static const NutritionInfo zero = NutritionInfo();

  NutritionInfo operator +(NutritionInfo other) => NutritionInfo(
        calories: calories + other.calories,
        protein: protein + other.protein,
        fat: fat + other.fat,
        carbs: carbs + other.carbs,
      );

  NutritionInfo scale(double factor) => NutritionInfo(
        calories: calories * factor,
        protein: protein * factor,
        fat: fat * factor,
        carbs: carbs * factor,
      );
}

class NutritionCalculationResult {
  final NutritionInfo total;              // Суммарное КБЖУ всего рецепта
  final NutritionInfo per100g;            // КБЖУ на 100 г готового выхода
  final NutritionInfo perServing;         // КБЖУ на 1 порцию
  final double totalRawWeightGrams;       // Суммарный вес сырых ингредиентов (г)
  final double effectiveYieldGrams;       // Итоговый выход (targetYieldGrams ?? totalRawWeightGrams)
  final int matchedIngredientsCount;      // Сколько ингредиентов распознано
  final int unmatchedIngredientsCount;    // Сколько не найдено в базе
  final List<String> unmatchedNames;      // Названия нераспознанных ингредиентов (для ИИ-фолбэка)
  final bool isManualOverride;            // true, если использован manualNutritionOverride
  final bool isAiAssisted;                // true, если часть данных дополнена ИИ
  final bool hasCircularSubRecipe;        // Предупреждение, если обнаружен цикл в заготовках
}
```

### 3.7. `ShoppingItem` (`lib/models/shopping_item.dart`)

```dart
class ShoppingItem {
  final String id;           // UUID v4
  final String name;         // Название продукта
  final double amount;       // Количество
  final String unit;         // Единица измерения
  final String category;     // Отдел магазина: Овощи, Мясо/Рыба, Молочка, Бакалея, Специи, Заморозка, Другое
  final bool isChecked;      // Куплено / в корзине
  final String? recipeId;    // Из какого рецепта добавлено
  final String? recipeTitle; // Название рецепта (для группировки и подсказок)
}
```

### 3.8. `MealPlanEntry` (`lib/models/meal_plan_entry.dart`)

```dart
enum MealType {
  breakfast, // Завтрак
  lunch,     // Обед
  dinner,    // Ужин
  prep,      // Заготовка (ПФ / смена)
}

class MealPlanEntry {
  final String id;         // UUID v4
  final DateTime date;     // Календарная дата (нормализована до 00:00:00)
  final MealType mealType; // Тип приёма пищи / заготовка
  final String recipeId;   // Ссылка на Recipe.id
  final int servings;      // Планируемое кол-во порций
  final String? note;      // Заметка повара («поставить мариноваться с вечера»)
}
```

### 3.9. `ChefNote` (`lib/models/chef_note.dart`)

```dart
class ChefNote {
  final String id;           // UUID v4
  final String title;        // Заголовок заметки
  final String content;      // Текст (температурные режимы, поставщики, идеи проработок)
  final bool isPinned;       // Закреплена наверху списка
  final int colorIndex;      // 0..5 цветовая карточка
  final DateTime createdAt;
  final DateTime updatedAt;
}
```

### 3.10. `KitchenTimer` (`lib/models/kitchen_timer.dart`)

```dart
class KitchenTimer {
  final String id;            // UUID v4
  final String label;         // Название («Бульон на малом огне», «Шаг 3»)
  final String? recipeId;     // Опциональная привязка к рецепту
  final String? recipeTitle;
  final int totalSeconds;     // Исходная длительность в секундах
  final int remainingSeconds; // Оставшееся время в секундах
  final bool isRunning;       // Идёт ли отсчёт
  final bool isFinished;      // Завершён ли таймер (требует сброса/подтверждения)
  final DateTime? targetEndTime; // Расчётное время окончания (для точного восстановления после паузы/сворачивания)
}
```

### 3.11. `AppSettings` (`lib/models/app_settings.dart`)

```dart
enum AppThemeMode { dark, light, system }
enum AiProvider { gemini, openai }

class AppSettings {
  final AppThemeMode themeMode;            // По умолчанию AppThemeMode.dark (профессиональная кухня)
  final AiProvider aiProvider;             // gemini | openai
  final String aiApiKey;                   // Пользовательский API-ключ (хранится локально, НЕ синхронизируется в открытый Drive-бэкап по умолчанию)
  final String aiModel;                    // По умолчанию 'gemini-2.5-flash' или 'gpt-4o-mini'
  final bool autoTranslateImports;         // Автоперевод иностранных рецептов на русский через ИИ
  final bool autoCalculateNutritionWithAi; // Автоматический запрос ИИ для нераспознанных ингредиентов
  final String googleDriveFolderName;      // По умолчанию 'ChefBook_Backup'
  final bool googleDriveUseAppData;        // false = видимая папка ChefBook_Backup (drive.file), true = скрытая appDataFolder
  final String? googleClientIdWeb;         // Опциональный OAuth Client ID для Web
  final DateTime? lastSyncAt;              // Время последней успешной синхронизации
  final String? lastSyncStatus;            // Текстовый статус ('Успешно: загружено 12, обновлено 3' / 'Ошибка...')
}
```

---

## 4. Сервисный слой (`lib/services/`)

### 4.1. `NutritionService` (`lib/services/nutrition_service.dart`) + `NutritionDatabase` (`lib/data/nutrition_database.dart`)

Движок расчёта КБЖУ работает **мгновенно и 100% офлайн**, с опциональным ИИ-дополнением.

#### Встроенная база продуктов (`lib/data/nutrition_database.dart`)
- Минимум **150+ базовых продуктов** на русском и английском (с синонимами и алиасами), сгруппированных по категориям:
  - **Мясо и птица (20+):** говядина (вырезка, лопатка, фарш), свинина (шея, корейка, бекон, сало), куриная грудка, куриное бедро, индейка, утка, баранина, телятина, печень, ветчина.
  - **Рыба и морепродукты (16+):** лосось/сёмга, форель, тунец, треска, дорадо, сибас, скумбрия, сельдь, креветки, кальмары, мидии, осьминог, икра.
  - **Овощи, грибы и зелень (35+):** картофель, лук репчатый, лук красный, лук-шалот, лук-порей, чеснок, морковь, томаты, черри, огурцы, перец болгарский, чили, кабачок, баклажан, капуста (белокочанная, брокколи, цветная, пекинская), шпинат, руккола, айсберг, сельдерей, свёкла, тыква, авокадо, кукуруза, горошек, фасоль стручковая, шампиньоны, белые грибы, вешенки, укроп, петрушка, кинза, базилик, мята, розмарин, тимьян, имбирь.
  - **Фрукты и ягоды (15+):** лимон, лайм, апельсин, яблоко, груша, банан, манго, ананас, клубника, малина, черника, вишня, виноград, изюм, чернослив.
  - **Молочные продукты и яйца (18+):** яйцо куриное, желток, белок, молоко 3.2%, сливки 10%/20%/33%, сливочное масло, сметана 20%, творог, кефир, йогурт греческий, пармезан, моцарелла, чеддер, рикотта, маскарпоне, фета, сливочный сыр (крем-чиз), сгущёнка.
  - **Масла, жиры и орехи (14+):** оливковое масло, подсолнечное, кунжутное, кокосовое, рапсовое, грецкий орех, миндаль, фундук, кешью, арахис, кедровый орех, кунжут, тыквенные семечки, семена чиа.
  - **Крупы, мука, паста, бобовые и выпечка (22+):** мука пшеничная, ржаная, кукурузная, миндальная, крахмал (кукурузный/картофельный), рис (белый, басмати, арборио, бурый), гречка, овсянка, киноа, кускус, булгур, паста/макароны (сухие), нут, чечевица, фасоль, хлеб, багет, панировочные сухари/панко, слоёное тесто, сахар, мёд, кленовый сироп, какао, тёмный/молочный шоколад, желатин.
  - **Соусы, бульоны и азиатская кухня (22+):** томатная паста, протёртые томаты (пассата), майонез, горчица, кетчуп, уксус (винный, яблочный, бальзамический, рисовый), вино (белое/красное сухое), соевый соус, паста мисо, терияки, устричный соус, рыбный соус, соус шрирача, вустерширский соус, кокосовое молоко, мирин, нори, тофу, кимчи, карри-паста, тахини, бульон куриный/говяжий/овощной.
  - **Специи и соль (10+):** соль, перец чёрный, паприка, куркума, зира, кориандр, корица, мускатный орех, дрожжи сухие, разрыхлитель, сода.

Каждая запись словаря:
```dart
class NutritionDbEntry {
  final String canonicalName;      // Например, 'яйцо куриное'
  final List<String> aliases;      // ['яйцо', 'яйца', 'egg', 'eggs', 'куриные яйца']
  final NutritionInfo per100g;     // КБЖУ на 100 г
  final double densityGPerMl;      // Плотность для мл/л/стаканов (по умолчанию 1.0)
  final double? averagePieceGrams; // Средний вес 1 шт (например, яйцо = 55 г, чеснок зубчик = 5 г, луковица = 100 г)
}
```

#### Конвертер единиц измерения в граммы (`convertToGrams`)

| Единица (RU / EN) | Базовый коэффициент | Учёт продукта (`entry`) |
|---|---|---|
| `г`, `гр`, `g`, `gram` | `amount * 1.0` | — |
| `кг`, `kg` | `amount * 1000.0` | — |
| `мл`, `ml` | `amount * densityGPerMl` | Масло `0.92`, мёд `1.42`, сливки `1.0`, молоко `1.03` |
| `л`, `l` | `amount * 1000.0 * densityGPerMl` | Аналогично `мл` |
| `ст.л.`, `ст л`, `tbsp` | `amount * 15.0 * densityGPerMl` | Для сыпучих/специй отдельный коэффициент (мука 10г, сахар 15г, масло 14г) |
| `ч.л.`, `ч л`, `tsp` | `amount * 5.0 * densityGPerMl` | Соль 7г, специи 3г, масло 4.5г |
| `стакан`, `ст`, `cup` | `amount * 240.0 * densityGPerMl` | Мука 150г, рис 200г, вода/молоко 240г |
| `шт`, `pcs`, `piece` | `amount * (averagePieceGrams ?? 80.0)` | Яйцо 55г, лук 100г, помидор 120г, лимон 110г, авокадо 170г |
| `зубчик`, `зуб`, `clove` | `amount * 5.0` | Чеснок = 5г |
| `щепотка`, `pinch` | `amount * 1.0` | Соль/специи = 1г |
| `пучок`, `bunch` | `amount * 40.0` | Зелень = 40г |
| `банк`, `банка`, `can` | `amount * 400.0` | Томаты в собств. соку / кокос. молоко / нут |
| `oz` / `lb` | `amount * 28.35` / `amount * 453.59` | Импорт из EN-рецептов |
| `по вкусу`, `to taste` | `0.0` (или 1 г для соли/перца) | Не искажает общий вес блюда |

#### Алгоритм расчёта с рекурсией по заготовкам (Защита от циклов)

```dart
NutritionCalculationResult calculateRecipeNutrition(
  Recipe recipe,
  Map<String, Recipe> allRecipesById, {
  Set<String>? visitedIds,
})
```

1. **Приоритет ручного переопределения:** если `recipe.manualNutritionOverride != null`, берём его как `per100g`, вычисляем `effectiveYieldGrams` (из `targetYieldGrams` или суммы весов ингредиентов), рассчитываем `total = per100g.scale(effectiveYieldGrams / 100)` и `perServing = total.scale(1 / recipe.servings)`.
2. **Защита от циклов:** инициализируем `final visited = {...?visitedIds, recipe.id};`.
3. Для каждого `ingredient` в `recipe.ingredients`:
   - **Ветка А — Вложенная заготовка (`ingredient.subRecipeId != null`):**
     - Если `visited.contains(ingredient.subRecipeId)` — помечаем `hasCircularSubRecipe = true` и пропускаем (исключаем бесконечную рекурсию `StackOverflowError`).
     - Иначе находим `subRecipe = allRecipesById[ingredient.subRecipeId]`, рекурсивно вызываем `calculateRecipeNutrition(subRecipe, allRecipesById, visitedIds: visited)`, получаем `subResult.per100g`, переводим `ingredient.amount/unit` в граммы (поддерживаются `г`, `кг`, `мл`, `л`, `ст.л.`, `ч.л.`, `порц`/`шт` -> `subResult.effectiveYieldGrams / subRecipe.servings`) и прибавляем `subResult.per100g.scale(grams / 100)`.
   - **Ветка Б — Ручное КБЖУ ингредиента (`ingredient.nutritionPer100gOverride != null`):**
     - Конвертируем вес в граммы и прибавляем.
   - **Ветка В — Поиск в `NutritionDatabase`:**
     - Нормализация строки: `toLowerCase()`, замена `ё -> е`, удаление скобок и шумовых прилагательных («свежий», «охлаждённый», «нарезанный», «fresh», «chopped», «large»).
     - Порядок сопоставления: (1) точное совпадение по `canonicalName`/`aliases` -> (2) совпадение всех значимых токенов -> (3) наибольшее подстрочное совпадение.
     - Если не найден — увеличиваем `unmatchedIngredientsCount` и добавляем имя в `unmatchedNames`.
4. **Итоговый пересчёт:**
   - `effectiveYieldGrams = recipe.targetYieldGrams ?? totalRawWeightGrams`.
   - `per100g = effectiveYieldGrams > 0 ? total.scale(100 / effectiveYieldGrams) : NutritionInfo.zero`.
   - `perServing = recipe.servings > 0 ? total.scale(1 / recipe.servings) : total`.
5. **ИИ-фолбэк (`estimateMissingNutritionWithAi`):**
   - Если в `AppSettings` задан `aiApiKey` и `unmatchedNames.isNotEmpty`, сервис отправляет один компактный батч-запрос в Gemini/OpenAI, прося вернуть JSON `{ "ingredientName": { "calories": ..., "protein": ..., "fat": ..., "carbs": ... } }` на 100 г, кэширует результат в оперативной памяти (и сохраняет в `nutritionPer100gOverride` при желании пользователя).

---

### 4.2. `RecipeImporterService` (`lib/services/recipe_importer_service.dart`)

Двухуровневый пайплайн импорта рецепта по URL (а также из вставленного текста/HTML).

```mermaid
flowchart LR
    URL["URL рецепта"] --> FETCH["HTTP GET\n(Web: Direct -> CORS Proxy)"]
    FETCH --> T1A["Tier 1a: JSON-LD\nSchema.org Recipe (@graph)"]
    T1A -->|Не найдено| T1B["Tier 1b: Microdata\n+ OpenGraph + HTML Heuristics"]
    T1A -->|Найдено| PARSE["Парсеры:\nISO-8601 • Ингредиенты • Таймеры"]
    T1B --> PARSE
    PARSE --> CHECK{"Пустые шаги/ингредиенты\nИЛИ нужен перевод?"}
    CHECK -->|Нет| DONE["Готовый Recipe Draft\n(Предпросмотр -> Сохранить)"]
    CHECK -->|Да и есть AI Key| T2["Tier 2: AI Fallback\nGemini / OpenAI JSON Mode"]
    CHECK -->|Да, но нет AI Key| DONE
    T2 --> DONE
```

#### Tier 1 — Бесплатный локальный парсер (Zero API Cost)

1. **Загрузка HTML (`fetchHtml(String url)`):**
   - Android: прямой `http.get(Uri.parse(url))` с заголовками `User-Agent: Mozilla/5.0 ...` и `Accept-Language: ru-RU,ru;q=0.9,en;q=0.8`, таймаут 15 сек.
   - Flutter Web (`kIsWeb == true`): сначала попытка прямого запроса (работает для CORS-открытых сайтов), при `ClientException` (CORS) — автоматический фолбэк по цепочке публичных CORS-прокси:
     1. `https://api.allorigins.win/raw?url=${Uri.encodeComponent(url)}`
     2. `https://corsproxy.io/?${Uri.encodeComponent(url)}`
   - Если сайт защищён от ботов/CORS — UI предлагает вкладку «Вставить текст рецепта» (работает 100% везде, с локальным парсером строк или ИИ).
2. **Парсер JSON-LD (`_extractJsonLdRecipe`):**
   - Через `package:html/parser.dart` извлекаются все `<script type="application/ld+json">`.
   - Рекурсивный поиск объекта, у которого `@type == 'Recipe'` или `@type` является списком, содержащим `'Recipe'` (обязательно разворачиваются корневые `List` и вложенные `@graph` массивы — критично для WordPress Yoast/RankMath, Eda.ru, Allrecipes, Serious Eats).
   - Поддержка всех форматов полей Schema.org:
     - `image`: `String` | `List<String>` | `Map {'url': ...}` | `List<Map>`.
     - `recipeInstructions`: `String` | `List<String>` | `List<HowToStep>` | `List<HowToSection>` (с вложенным `itemListElement`).
     - `recipeYield`: `int` | `String` («4 порции», «6-8 servings» -> извлекается первое число) | `List`.
     - `nutrition`: `calories`, `proteinContent`, `fatContent`, `carbohydrateContent` (парсинг чисел из строк вида `"320 kcal"`, `"14.5 g"`).
3. **Fallback Tier 1b (Microdata + OpenGraph + HTML Heuristics):**
   - Поиск элементов с `itemprop="recipeIngredient"`, `itemprop="recipeInstructions"`, `itemprop="name"`.
   - Заголовок и картинка из `meta[property="og:title"]`, `meta[property="og:image"]`, `meta[property="og:description"]`.
   - Эвристика списков (`ul li`, `ol li`), находящихся под заголовками `h2/h3` со словами `ингредиенты|состав|ingredients` и `приготовление|инструкция|шаги|directions|instructions`.
4. **Вспомогательные локальные парсеры:**
   - **ISO-8601 длительность (`parseIsoDuration`):** `RegExp(r'P(?:(\d+)D)?T?(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?')` -> целые минуты (`PT1H20M` -> `80`).
   - **Парсер строки ингредиента (`parseIngredientLine`):**
     - Преобразует дроби (`½ -> 0.5`, `¼ -> 0.25`, `¾ -> 0.75`, `⅓ -> 0.33`, `1 1/2 -> 1.5`), запятые (`1,5 -> 1.5`), диапазоны (`2-3 -> 2.5`).
     - Извлекает `(amount, unit, name, note)` для RU и EN форматов (включая «Мука — 200 г», «200 г муки», «2 tbsp olive oil (extra virgin)»).
   - **Автоизвлечение таймеров из шагов (`extractTimerSeconds`):**
     - Регулярные выражения для RU (`(\d+(?:[.,]\d+)?)\s*(?:-\s*\d+\s*)?(час\w*|мин\w*|сек\w*)`) и EN (`(\d+(?:[.,]\d+)?)\s*(?:-\s*\d+\s*)?(hours?|hrs?|minutes?|mins?|seconds?|secs?)`).
     - При совпадении автоматически заполняет `RecipeStep.timerSeconds`.

#### Tier 2 — AI Fallback, очистка и перевод (`AiService` / `lib/services/ai_service.dart`)

Срабатывает в одном из 3 случаев (при наличии `AppSettings.aiApiKey`):
1. Tier 1 не нашёл ингредиенты или шаги (сайт без разметки или вставлен сырой текст).
2. `settings.autoTranslateImports == true` и язык извлечённого рецепта не русский (определяется по доле кириллицы `< 30%`).
3. Пользователь нажал кнопку «Распознать / перевести через ИИ».

**Поддерживаемые REST-провайдеры (без тяжёлых SDK, напрямую через `http`):**
- **Google Gemini:**
  - Endpoint: `POST https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={apiKey}`
  - Модель по умолчанию: `gemini-2.5-flash`
  - В теле запроса: `generationConfig: { "responseMimeType": "application/json", "temperature": 0.2 }`.
- **OpenAI:**
  - Endpoint: `POST https://api.openai.com/v1/chat/completions`
  - Заголовок: `Authorization: Bearer {apiKey}`
  - Модель по умолчанию: `gpt-4o-mini`
  - В теле запроса: `response_format: { "type": "json_object" }`, `temperature: 0.2`.

**Оптимизация токенов:** перед отправкой HTML очищается от `<script>`, `<style>`, `<svg>`, `<nav>`, `<footer>`, текст сжимается и обрезается до `8000` символов. ИИ возвращает строгий JSON по контракту `Recipe`, который сразу маппится в модель с сохранением `sourceUrl` и `photoUrl`.

---

### 4.3. `RecipeSearchService` (`lib/services/recipe_search_service.dart`)

Обеспечивает встроенный поиск рецептов прямо внутри ChefBook с импортом в 1 касание:

1. **TheMealDB Public API (бесплатный, без ключа, CORS-совместим с Web и Android):**
   - Поиск по названию: `GET https://www.themealdb.com/api/json/v1/1/search.php?s={query}`
   - Фильтрация по категориям: `GET https://www.themealdb.com/api/json/v1/1/filter.php?c={category}`
   - Случайное вдохновение шефа: `GET https://www.themealdb.com/api/json/v1/1/random.php`
   - Маппинг полей `strIngredient1..20` + `strMeasure1..20` + `strInstructions` + `strMealThumb` напрямую в `Recipe` без дополнительного HTML-парсинга! При включённом `autoTranslateImports` и наличии API-ключа автоматически переводит карточку на русский.
2. **Встроенный курируемый каталог RU/EN рецептов + умные поисковые ссылки:**
   - Встроенный словарь RU->EN кулинарных терминов (например, «борщ» -> поиск по RU-каталогу, «паста карбонара» -> «carbonara», «том ям» -> «tom yum», «рамен» -> «ramen», «стейк» -> «steak», «тирамису» -> «tiramisu»), чтобы русскоязычные запросы находили блюда и в TheMealDB!
   - Подборка проверенных прямых ссылок на популярные техкарты и рецепты (с мгновенным запуском `RecipeImporterService` по нажатию «Импортировать»).
   - Быстрые карточки-переходы на популярные кулинарные порталы (`eda.ru`, `gastronom.ru`, `povarenok.ru`, `seriouseats.com`, `bbcgoodfood.com`) с предзаполненным поисковым запросом через `url_launcher` и кнопкой «Вставить скопированный URL» из буфера обмена.

Унифицированная модель результата поиска:
```dart
class RecipeSearchResult {
  final String id;
  final String title;
  final String? subtitle;      // Кухня / категория
  final String? photoUrl;
  final String sourceName;     // 'TheMealDB', 'ChefBook Каталог', 'Eda.ru' и т.д.
  final String? sourceUrl;     // URL для RecipeImporterService
  final Recipe? prebuiltRecipe;// Заполнен сразу для TheMealDB/каталога (импорт за 0 мс)
}
```

---

### 4.4. `GoogleDriveSyncService` (`lib/services/google_drive_sync_service.dart`)

Облачная синхронизация + локальный бэкап, работающие одинаково надёжно на Android и Web.

#### Архитектура Google Drive v3 REST (без `googleapis`)
- **Авторизация:** `GoogleSignIn(scopes: [scope], clientId: kIsWeb ? settings.googleClientIdWeb : null)`
  - По умолчанию `scope = 'https://www.googleapis.com/auth/drive.file'` (видимая папка `ChefBook_Backup` в Google Диске пользователя).
  - Альтернатива в настройках: `'https://www.googleapis.com/auth/drive.appdata'` (скрытое хранилище приложения).
- **Токен:** `final headers = await account.authHeaders;` (содержит `Authorization: Bearer <access_token>`).
- **Эндпоинты Drive v3:**
  1. Поиск папки `ChefBook_Backup`:
     `GET https://www.googleapis.com/drive/v3/files?q=name='ChefBook_Backup' and mimeType='application/vnd.google-apps.folder' and trashed=false&fields=files(id,name)`
  2. Создание папки (если не найдена):
     `POST https://www.googleapis.com/drive/v3/files` с JSON `{"name": "ChefBook_Backup", "mimeType": "application/vnd.google-apps.folder"}`
  3. Поиск файла бэкапа `chefbook_backup.json` внутри папки:
     `GET https://www.googleapis.com/drive/v3/files?q=name='chefbook_backup.json' and '{folderId}' in parents and trashed=false&fields=files(id,name,modifiedTime)`
  4. Скачивание бэкапа:
     `GET https://www.googleapis.com/drive/v3/files/{fileId}?alt=media`
  5. Загрузка / обновление бэкапа (`multipart/related`):
     - Создание: `POST https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart`
     - Обновление: `PATCH https://www.googleapis.com/upload/drive/v3/files/{fileId}?uploadType=multipart`

#### Формат файла бэкапа `chefbook_backup.json`

```json
{
  "schemaVersion": 1,
  "exportedAt": "2026-12-10T06:00:00.000Z",
  "appVersion": "1.0.0",
  "recipes": [ ... ],
  "categories": [ ... ],
  "tags": [ ... ],
  "shoppingItems": [ ... ],
  "mealPlanEntries": [ ... ],
  "notes": [ ... ],
  "deletedIds": {
    "recipes": { "uuid-1": "2026-12-09T12:00:00.000Z" },
    "notes": { "uuid-2": "2026-12-09T14:30:00.000Z" }
  }
}
```
> **Безопасность:** `AppSettings.aiApiKey` **намеренно исключён** из облачного бэкапа, чтобы приватные ключи ИИ не уходили в JSON-файл на Диске.

#### Алгоритм умного слияния (Timestamp-based Merge + Tombstones)
При синхронизации выполняются 3 шага: **Download -> Merge -> Upload**:
1. Для сущностей с `updatedAt` (`Recipe`, `ChefNote`):
   - Объединяем множества `local` и `remote` по `id`.
   - Проверяем `mergedDeletedIds`: если `id` удалён позже, чем его `updatedAt`, запись исключается.
   - Если запись есть на обеих сторонах — побеждает версия с более поздним `updatedAt` (Last-Write-Wins).
2. Для списков (`Category`, `RecipeTag`, `ShoppingItem`, `MealPlanEntry`):
   - Объединение по `id` (при конфликте приоритет у более свежей стороны по `exportedAt` / локальных правок), с учётом `deletedIds`.
3. Объединённый снапшот сохраняется локально в `StorageRepository` и загружается обратно в `chefbook_backup.json` на Google Диск.

#### Локальный JSON-бэкап / восстановление (работает без настройки Google OAuth)
- **Экспорт:** формирует тот же `chefbook_backup.json` -> на Android открывает системный диалог Share/Save (`SharePlus`), на Web запускает скачивание файла в браузере (плюс кнопка «Скопировать JSON» для быстрого переноса).
- **Импорт:** `FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'], withData: true)` -> валидация `schemaVersion` -> выбор режима пользователем: **«Объединить с текущими»** (smart merge) или **«Полная замена»**.

---

### 4.5. `TimerService` (`lib/services/timer_service.dart`)

Мультитаймер для одновременного контроля нескольких процессов на кухне (бульон, соус, духовка, маринад):

- Единый тикер `Timer.periodic(const Duration(seconds: 1), _onTick)` — активен только пока есть хотя бы один запущенный таймер (`isRunning == true`).
- Точный расчёт через `targetEndTime`: при каждом тике `remainingSeconds = targetEndTime.difference(DateTime.now()).inSeconds.clamp(0, totalSeconds)` — исключает «уплывание» времени при сворачивании вкладки браузера или фоновом режиме Android.
- Автосохранение списка таймеров в `SharedPreferences` при создании/паузе/возобновлении/удалении.
- Поток событий `Stream<KitchenTimer> get onTimerFinished` — корневой `MainShell` подписан на него и показывает заметный баннер/диалог «Таймер завершён: {label}» + `HapticFeedback.heavyImpact()` + `SystemSound.play(SystemSoundType.alert)` вне зависимости от текущей вкладки.
- Операции: `addTimer(...)`, `toggleStartPause(id)`, `resetTimer(id)`, `addSeconds(id, int deltaSeconds)` (кнопки `+1 мин`, `+5 мин`), `removeTimer(id)`, `dismissFinished(id)`.

---

## 5. Слой состояния (`lib/providers/`)

Подключение в `main.dart` через `MultiProvider`:

| Provider | Зона ответственности |
|---|---|
| `SettingsProvider` | Тема (`ThemeMode`), настройки ИИ, статус синхронизации, вызов Google Drive sync и локального JSON-бэкапа/импорта. |
| `RecipeProvider` | Хранит `recipes`, `categories`, `tags`; фильтрация (поиск по названию/ингредиентам, категории, теги, избранное, только заготовки `isPrep`), сортировка (новые, по алфавиту, по времени, недавно открытые), CRUD, расчёт КБЖУ через `NutritionService`, предзагрузка стартовых демо-техкарт при первом запуске. |
| `ShoppingProvider` | Список покупок, группировка по отделам, добавление ингредиентов из рецепта (с учётом множителя порций и **умным сложением** одинаковых продуктов в одинаковых единицах), отметка купленных, очистка купленных. |
| `MealPlanProvider` | Календарь меню (неделя/день), CRUD записей `MealPlanEntry`, генерация сводного списка покупок за выбранный диапазон дат (передаёт данные в `ShoppingProvider`). |
| `NotesProvider` | Заметки шефа (`ChefNote`), закрепление, поиск, цветовые метки. |
| `TimerProvider` | Реактивная обёртка над `TimerService`, отдаёт `activeTimersCount` для бейджа и компактной плавающей панели активных таймеров. |

---

## 6. Точная структура проекта (`/home/antigravity/chef_recipe_box/`)

```text
chef_recipe_box/
├── pubspec.yaml
├── docs/
│   └── ARCHITECTURE.md
├── android/
│   └── app/src/main/AndroidManifest.xml        # INTERNET permission
├── web/
│   ├── index.html                              # UTF-8, title ChefBook, опц. google-signin-client_id meta
│   └── manifest.json                           # PWA метаданные (название, цвета темы)
└── lib/
    ├── main.dart                               # Инициализация intl ('ru_RU'), StorageRepository, MultiProvider
    ├── app.dart                                # MaterialApp, тёмная/светлая Material 3 темы, локализация ru
    │
    ├── theme/
    │   └── app_theme.dart                      # Кулинарная палитра (глубокий графит + тёплый янтарь/терракота), типографика
    │
    ├── models/
    │   ├── recipe.dart                         # Recipe
    │   ├── ingredient.dart                     # Ingredient
    │   ├── recipe_step.dart                    # RecipeStep
    │   ├── category.dart                       # Category
    │   ├── recipe_tag.dart                     # RecipeTag
    │   ├── nutrition_info.dart                 # NutritionInfo + NutritionCalculationResult
    │   ├── shopping_item.dart                  # ShoppingItem
    │   ├── meal_plan_entry.dart                # MealPlanEntry + MealType
    │   ├── chef_note.dart                      # ChefNote
    │   ├── kitchen_timer.dart                  # KitchenTimer
    │   ├── app_settings.dart                   # AppSettings + AppThemeMode + AiProvider
    │   └── backup_payload.dart                 # ChefBookBackupPayload + SyncResult
    │
    ├── data/
    │   ├── nutrition_database.dart             # 150+ RU/EN продуктов с КБЖУ, плотностью и средним весом шт
    │   ├── seed_data.dart                      # Системные категории, теги и 4-5 профессиональных демо-рецептов (включая Заготовку!)
    │   └── curated_search_catalog.dart         # Словарь RU->EN поиска и курируемая база ссылок
    │
    ├── repositories/
    │   └── storage_repository.dart             # Единый JSON-репозиторий поверх SharedPreferences + tombstones
    │
    ├── services/
    │   ├── nutrition_service.dart              # КБЖУ, конвертация единиц, рекурсия заготовок, cycle detection
    │   ├── ingredient_parser.dart              # Умный парсер строк ингредиентов (RU/EN) и дробей
    │   ├── recipe_importer_service.dart        # Tier 1 (JSON-LD, Microdata, OG, HTML) + Tier 2 оркестрация
    │   ├── ai_service.dart                     # REST-клиент Gemini & OpenAI (импорт, перевод, КБЖУ)
    │   ├── recipe_search_service.dart          # TheMealDB API + курируемый поиск и 1-tap импорт
    │   ├── google_drive_sync_service.dart      # OAuth google_sign_in + Drive v3 REST + merge + локальный бэкап
    │   └── timer_service.dart                  # Мультитаймер с сохранением состояния и потоком уведомлений
    │
    ├── providers/
    │   ├── settings_provider.dart
    │   ├── recipe_provider.dart
    │   ├── shopping_provider.dart
    │   ├── meal_plan_provider.dart
    │   ├── notes_provider.dart
    │   └── timer_provider.dart
    │
    ├── utils/
    │   ├── formatters.dart                     # Форматирование весов, времени, дат (ru), склонений
    │   ├── icon_mapper.dart                    # Безопасный маппинг String iconName -> IconData (tree-shake friendly!)
    │   ├── file_export_helper.dart             # Условный экспорт JSON (Web download / Android SharePlus)
    │   ├── file_export_helper_stub.dart
    │   └── file_export_helper_web.dart
    │
    ├── screens/
    │   ├── main_shell.dart                     # Адаптивная навигация: BottomNav (мобильный) / NavigationRail (Web) + мини-бар таймеров
    │   ├── recipes/
    │   │   ├── recipes_screen.dart             # Главная: поиск, фильтры, чипы категорий/тегов, грид/список рецептов
    │   │   ├── recipe_detail_screen.dart       # Карточка техкарты: пересчёт порций/выхода, КБЖУ, переход в заготовки, старт таймеров
    │   │   ├── recipe_editor_screen.dart       # Редактор: фото, категории/теги, выбор заготовок, конструктор шагов с таймерами
    │   │   ├── cooking_mode_screen.dart        # Полноэкранный режим готовки: крупный шрифт, чеклист, встроенные таймеры
    │   │   └── import_recipe_screen.dart       # Импорт по URL / тексту + встроенный поиск по интернету (TheMealDB + каталог)
    │   ├── planner/
    │   │   └── meal_plan_screen.dart           # Календарь меню (Завтрак/Обед/Ужин/Заготовка) + «В список покупок»
    │   ├── shopping/
    │   │   └── shopping_list_screen.dart       # Список покупок с группировкой по отделам и быстрым вводом
    │   ├── tools/
    │   │   ├── timers_screen.dart              # Управление всеми активными кухонными таймерами + пресеты
    │   │   └── notes_screen.dart               # Блокнот шефа (заметки, проработки, закрепление)
    │   └── settings/
    │       ├── settings_screen.dart            # Тема, ИИ-провайдер и ключ, Google Drive, локальный бэкап, управление категориями
    │       └── categories_manager_screen.dart  # Редактор категорий и тегов
    │
    └── widgets/
        ├── recipe_card.dart                    # Карточка рецепта с фото/градиентом, бейджем «ПФ», временем и ккал
        ├── recipe_image.dart                   # Универсальный виджет фото (Base64 / URL / цветной плейсхолдер)
        ├── nutrition_summary_card.dart         # Визуализация КБЖУ (переключатель: на 100 г / на порцию / всё блюдо)
        ├── active_timers_banner.dart           # Компактная плавающая полоса идущих таймеров поверх экранов
        ├── sub_recipe_picker_dialog.dart       # Выбор заготовки (isPrep) при добавлении ингредиента
        └── confirm_dialog.dart                 # Унифицированный диалог подтверждения
```

---

## 7. Особенности конфигурации платформ и сборки

### 7.1. Android (`android/app/src/main/AndroidManifest.xml`)
- Разрешение на сеть: `<uses-permission android:name="android.permission.INTERNET"/>`.
- Разрешение на запросы `url_launcher` (Android 11+ `<queries>` для `https`).
- Для Google Sign-In на Android (когда пользователь подключит свой Google Cloud проект): добавление `SHA-1` отпечатка и OAuth Client ID в Google Cloud Console; при отсутствии конфигурации приложение **не падает**, а выводит понятную инструкцию по подключению и предлагает локальный JSON-бэкап.

### 7.2. Web (`web/index.html`)
- Мета-тег `<meta name="google-signin-client_id" content="">` (опционально заполняется при деплое, или задаётся в Настройках).
- Проверка `icon_mapper.dart`: все `IconData` маппятся через статический `switch`/`Map<String, IconData>` (константные `Icons.*`), чтобы не ломать `--tree-shake-icons` при релизной сборке `flutter build apk` и `flutter build web`.

### 7.3. Стартовые данные (`seed_data.dart`)
При первом запуске (если `chefbook_recipes_v1` ещё отсутствует) приложение инициализирует:
- 8 системных категорий и 6 базовых тегов.
- 4 полноценные профессиональные техкарты для мгновенной демонстрации всех возможностей:
  1. **Соус Демиглас / Базовый томатный соус Наполи** (`isPrep: true`) — заготовка, демонстрирующая вложенность.
  2. **Паста с томатным соусом Наполи и страчателлой** — использует заготовку выше через `subRecipeId` + встроенные таймеры на шагах.
  3. **Том Ям с креветками** — демонстрирует азиатские ингредиенты в офлайн-базе КБЖУ (кокосовое молоко, паста, лайм, кинза, креветки).
  4. **Говядина су-вид / Стейк Рибай с розмарином и сливочным маслом** — демонстрирует выход с учётом ужарки (`targetYieldGrams`) и контрольные советы шефа (`tip`).
- 2 стартовые заметки шефа (температурная таблица прожарок стейков и базовые коэффициенты ужарки).

---

## 8. Критерии готовности (Definition of Done)

1. `flutter analyze` — **0 ошибок** (и отсутствие импортов `dart:io` в `lib/`).
2. `flutter build web --release` — успешная сборка без ошибок tree-shaking и веб-несовместимых плагинов.
3. `flutter build apk --release` (или `--debug`) — успешная сборка Android APK.
4. Unit-тесты покрывают:
   - `NutritionService`: конвертацию единиц, расчёт `per100g`/`perServing`, рекурсию заготовок и защиту от циклических ссылок.
   - `RecipeImporterService`: парсинг JSON-LD (`@graph`, `HowToStep`, `HowToSection`), ISO-8601 длительностей, RU/EN ингредиентов и автоизвлечение таймеров.
   - `GoogleDriveSyncService`: алгоритм timestamp merge + удаление через tombstones.
