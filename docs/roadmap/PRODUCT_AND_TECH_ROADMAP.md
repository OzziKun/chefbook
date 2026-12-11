# Продуктовая и техническая дорожная карта развития ChefBook (v1.1 → v2.5)

> **Статус документа:** Стратегический аудит и план модернизации (Analytics & Upgrade Plan)  
> **Базовая версия:** ChefBook `v1.1.0+2` (Flutter `3.50.0` / Dart `3.14.0`)  
> **Целевые платформы:** Android (Google Play + Direct APK), iOS (Apple App Store / TestFlight), Web (PWA)  
> **Ключевая продуктовая философия:** **«Установил и сразу пользуешься с минимальными настройками» (Zero-Config Install & Go)**

---

## Содержание

1. [Аудит текущей версии v1.1.0: сильные стороны и блокеры массового релиза](#1-аудит-текущей-версии-v110-сильные-стороны-и-блокеры-массового-релиза)
2. [Архитектура хранения и облачной синхронизации «без настроек» (Local-First + Google Drive & Apple iCloud)](#2-архитектура-хранения-и-облачной-синхронизации-без-настроек-local-first--google-drive--apple-icloud)
3. [Zero-Config импорт из интернета, перевод и движок БЖУ](#3-zero-config-импорт-из-интернета-перевод-и-движок-бжу)
4. [Производительность и размер сборки: доведение до уровня нативного приложения](#4-производительность-и-размер-сборки-доведение-до-уровня-нативного-приложения)
5. [Стратегия релизов, автообновлений и публикации в сторах](#5-стратегия-релизов-автообновлений-и-публикации-в-сторах)
6. [Поэтапная дорожная карта (v1.2 → v2.0 → v2.5): приоритеты, стек и оценка трудоёмкости](#6-поэтапная-дорожная-карта-v12--v20--v25-приоритеты-стек-и-оценка-трудоёмкости)

---

## 1. Аудит текущей версии v1.1.0: сильные стороны и блокеры массового релиза

### 1.1. Что уже сделано на высоком уровне (фундамент, который сохраняем)

Аудит реальной кодовой базы `v1.1.0+2` (`pubspec.yaml`, `lib/`, `android/`, `ios/`, `docs/QA_REPORT.md`) показывает зрелое доменное ядро, пригодное для масштабирования:

- **Богатая кулинарная доменная модель:** полноценные техкарты (`Recipe`), вложенные заготовки/полуфабрикаты (`isPrep = true`, `Ingredient.subRecipeId`) с рекурсивным пересчётом КБЖУ и защитой от циклических ссылок, масштабирование по порциям и по целевому весу выхода (`targetYieldGrams`), план меню, умный список покупок и мультитаймеры.
- **Офлайн-движок КБЖУ:** встроенная база из **182 продуктов** (RU/EN) с конвертацией объёмных/штучных мер, нормализацией кириллицы и защитой от ложных совпадений.
- **Чистая кроссплатформенная бизнес-логика:** `0` импортов `dart:io` в `lib/`, готовность iOS-проекта (`com.chefbook.chefRecipeBox`, iOS 15.0+, полный комплект иконок AppIcon, корректные разрешения в `Info.plist`).
- **Инженерное качество ядра:** `flutter analyze` — 0 замечаний, **50 / 50 автотестов** (unit + widget + layout checks на `390×844` и `1280×800`), изоляция ежесекундных тиков `TimerProvider` от `AppProvider`, мемоизация `getRecipeNutrition` и `filteredRecipes`.
- **Локализация и UI-система:** полная двуязычность (RU/EN), тёмная и светлая темы, адаптивная навигация.

### 1.2. Честный разбор блокеров для массового рынка

То, что отлично сработало для личного MVP (v1.0–v1.1), создаёт **критические потолки роста** при выходе на тысячи пользователей в Google Play и App Store:

| Проблемная область | Текущая реализация в `v1.1.0+2` | Конкретный риск / потолок на массовом рынке |
|---|---|---|
| **1. Хранилище (`SharedPreferences` + Base64 в JSON)** | [`StorageRepository`](file:///home/antigravity/chef_recipe_box/lib/services/storage_repository.dart) сериализует **все рецепты вместе с `photoBase64`** в одну строку ключа `chefbook_recipes_v1`. | **Потолок ~50–100 рецептов с фото:** Base64 увеличивает вес на +33%. 100 рецептов × 250 КБ ≈ **33 МБ** в одной XML-строке `SharedPreferences`. При старте Android грузит весь XML в RAM (долгий старт, риск `OutOfMemoryError`). Сохранение 1 правки синхронно вызывает `jsonEncode` всей базы на UI-потоке (фризы 150–600 мс). На Web `localStorage` падает с `QuotaExceededError` уже на ~15–20 фото. |
| **2. Декодирование и кэш фото** | [`RecipeCover`](file:///home/antigravity/chef_recipe_box/lib/widgets/recipe_cover.dart) вызывает `base64Decode()` прямо внутри `build()` на UI-потоке с LRU-кэшем на 60 записей; `Image.network` без дискового кэша. | При скролле каталога из 200+ рецептов кэш вымывается, происходят микрофризы на каждом экране, а внешние `photoUrl` пропадают в офлайне или при удалении сайта-источника. |
| **3. Размер APK (`61.9 МБ`) и гигиена Gradle** | [`android/app/build.gradle.kts`](file:///home/antigravity/chef_recipe_box/android/app/build.gradle.kts): сборка универсального fat APK (`flutter build apk --release`), без `isMinifyEnabled = true` и `isShrinkResources = true`, пароль keystore прописан открытым текстом. | Пользователи в мобильной сети отказываются качать 62 МБ «книгу рецептов» (ожидаемый размер ~18–22 МБ). Упакованы все 3 ABI (`arm64-v8a`, `armeabi-v7a`, `x86_64`) + неиспользуемый Java/Kotlin-код. Хранение пароля keystore в `build.gradle.kts` недопустимо для публичного/командного репозитория. |
| **4. Облачная синхронизация и OAuth (`ApiException: 10`)** | [`GoogleDriveSyncService`](file:///home/antigravity/chef_recipe_box/lib/services/google_drive_sync_service.dart) требует от пользователя настройки собственного Google Cloud Console / SHA-1 / Web Client ID; нет Apple iCloud; синхронизируется один монолитный `chefbook_backup.json` со всеми Base64-фото. | Обычный повар **никогда** не пойдёт в Google Cloud Console. Кнопка входа выдаёт `ApiException: 10`. Перезаливка одного монолитного JSON при изменении 1 грамма соли гоняет по 30–100 МБ мобильного трафика. Владельцы iPhone не получают привычный iCloud. |
| **5. Автообновление через личный Google Drive** | [`UpdateService`](file:///home/antigravity/chef_recipe_box/lib/services/update_service.dart) обращается к личному `version.json` по ID `1iqD9yt1YIdxGAKb3y0F36xBXM_F3HT6f` и папке Drive. | Личный Google Drive быстро упрётся в лимит скачиваний (HTTP 403 / HTML-страница антивируса). Кроме того, **Google Play и App Store строго запрещают** встроенные загрузчики APK/обход стора. |
| **6. ИИ-ключи пользователя (BYOK-only)** | [`RecipeImporterService`](file:///home/antigravity/chef_recipe_box/lib/services/recipe_importer_service.dart) требует ручного ввода Gemini/OpenAI API-ключа для перевода иностранных рецептов и парсинга сложных сайтов. | 98% массовой аудитории не знает, что такое API-ключ и как оплатить OpenAI/Gemini. Импорт иностранного рецепта или ссылки из Instagram должен работать «из коробки». |
| **7. Перерисовка каталога и UX на кухне** | [`RecipesScreen`](file:///home/antigravity/chef_recipe_box/lib/screens/recipes_screen.dart) подписывается на весь `AppProvider` через `context.watch<AppProvider>()`; в Cook Mode экран гаснет (нет WakeLock); нет системного «Поделиться → ChefBook». | При росте базы любое изменение списка покупок или заметок триггерит rebuild экрана рецептов. Повару с мокрыми руками неудобно будить экран и вручную копировать URL из браузера. |

---

## 2. Архитектура хранения и облачной синхронизации «без настроек» (Local-First + Google Drive & Apple iCloud)

Главная архитектурная идея v2.0 — **строгий Local-First с подключаемым облачным провайдером**:
- Приложение **мгновенно работает после установки без регистрации, без логина и без интернета** (режим по умолчанию: «Только на устройстве»).
- Если пользователь хочет синхронизацию между телефоном, планшетом и новым устройством, он в **1 касание** выбирает своё личное облако: **Google Диск** (Android + iOS) или **Apple iCloud** (iOS).
- Издатель ChefBook **не хранит персональные рецепты пользователей на своих серверах** — это гарантирует приватность, нулевые затраты на серверное хранилище и максимальное доверие аудитории.

```mermaid
flowchart TD
    UI["UI & Providers\n(Recipes, Cook Mode, Shopping, Calendar)"]
    REPO["RecipeRepository (Domain Facade)\nLocal-First Read/Write (< 5ms)"]
    
    subgraph LOCAL["Локальный движок v2.0 (На устройстве)"]
        DB["Drift SQLite + FTS5\n(Структурированные таблицы + Полнотекстовый поиск)"]
        MEDIA["MediaFileStore\nphotos/{sha256}_thumb_360.webp\nphotos/{sha256}_full_1080.webp"]
    end

    subgraph SYNC["Слой облачной синхронизации (CloudSyncCoordinator)"]
        PROTO["Delta Sync Engine\n(SyncManifest + updatedAt + Tombstones + SHA-256 blobs)"]
        P0["LocalOnlyProvider\n(По умолчанию — 0 настроек)"]
        P1["GoogleDriveCloudProvider\n(drive.appdata • Android + iOS • 1 тап)"]
        P2["AppleICloudProvider\n(iCloud Container • iOS • 0 экранов входа)"]
        P3["ChefBookArchiveService\n(.chefbook ZIP для Dropbox / OneDrive / Telegram)"]
    end

    UI --> REPO
    REPO --> DB
    REPO --> MEDIA
    REPO -.->|Фоновая дельта-синхронизация| PROTO
    PROTO --> P0
    PROTO --> P1
    PROTO --> P2
    REPO --> P3
```

### 2.1. Локальный движок хранения v2.0: Drift (SQLite + FTS5) + файловое хранилище WebP

Переход с `SharedPreferences` на **Drift (`drift` + `drift_flutter` + `sqlite3_flutter_libs`)** решает все проблемы масштабирования и при этом сохраняет **единую кодовую базу для Android, iOS и Web** (на Android/iOS используется нативный SQLite C-движок в отдельном фоновом изоляте `NativeDatabase.createInBackground`, на Web — `drift/wasm` + IndexedDB/OPFS).

#### Схема базы данных (`lib/data/db/chefbook_database.dart`)

- **`recipes`**: `id (PK)`, `title`, `description`, `prep_time_minutes`, `cook_time_minutes`, `servings`, `target_yield_grams`, `is_favorite`, `is_prep`, `source_url`, `photo_hash` (SHA-256 локального фото), `photo_url` (резервный источник), `placeholder_color_index`, `ingredients_json` (структурированный JSON-массив, компактный и быстрый), `steps_json`, `manual_nutrition_json`, `cached_nutrition_json` (персистентный кэш КБЖУ!), `created_at_ms`, `updated_at_ms`, `last_viewed_at_ms`.
- **`recipe_categories` / `recipe_tags`**: нормализованные junction-таблицы с индексами для мгновенной фильтрации `WHERE category_id = ?`.
- **`recipes_fts` (виртуальная таблица SQLite FTS5):**
  ```sql
  CREATE VIRTUAL TABLE recipes_fts USING fts5(
    recipe_id UNINDEXED,
    title,
    description,
    ingredients_text,
    tags_text,
    tokenize = 'unicode61 remove_diacritics 2'
  );
  ```
  Обеспечивает мгновенный поиск `< 5 мс` по 1 000+ рецептам, включая поиск по ингредиентам, без загрузки полных карточек в память.
- **`categories`, `tags`, `shopping_items`, `meal_plan_entries`, `chef_notes`, `custom_nutrition_items`**: отдельные таблицы с `updated_at_ms`.
- **`tombstones` (журнал удалений):** `(entity_type, entity_id, deleted_at_ms)` для корректной синхронизации удалений между устройствами.
- **`sync_metadata`**: `(provider_id, last_sync_at_ms, last_remote_revision, account_label)`.

#### Хранение изображений (`MediaFileStore`) — конец эпохи Base64

Каждое добавленное или импортированное фото обрабатывается в фоновом изоляте (`Isolate.run` / нативный компрессор `flutter_image_compress`):
1. Вычисляется `sha256` исходных сжатых байт (content-addressed ID, например `9f86d081...`). Это автоматически дедуплицирует одинаковые фото!
2. Генерируются **два WebP-файла** в `<AppDocumentsDir>/chefbook_media/`:
   - `{sha256}_thumb_360.webp` — ширина 360 px, quality 75, вес **~12–22 КБ** (для сетки каталога, истории, календаря).
   - `{sha256}_full_1080.webp` — макс. сторона 1080 px, quality 80, вес **~80–140 КБ** (для карточки рецепта и облачной синхронизации).
3. При импорте рецепта из интернета картинка по `photoUrl` **фоново скачивается и локально кэшируется как WebP** — рецепт навсегда остаётся с фото в офлайне, даже если сайт-донор закроется.
4. Для Web используется абстракция `MediaFileStore` поверх IndexedDB (`idb_shim` / OPFS) — никакой привязки к `dart:io` в UI-слое (условный импорт `media_store_io.dart` / `media_store_web.dart`).

#### Бесшовная автомиграция `v1.1 → v2.0`
При первом запуске v2.0 `StorageMigrationService` проверяет наличие ключа `chefbook_recipes_v1` в `SharedPreferences`:
1. Читает все v1-коллекции.
2. В фоновом изоляте декодирует каждый `photoBase64`, пережимает в `thumb_360.webp` + `full_1080.webp`, записывает `photoHash`.
3. В **одной SQLite-транзакции** переносит все рецепты, категории, теги, заметки, покупки, календарь и `deletedIds`.
4. Верифицирует совпадение количества записей и ставит флаг `schema_migrated_v2 = true`. Старые ключи `SharedPreferences` сохраняются в резерв на 7 дней (или до первого успешного бэкапа), после чего очищаются.

---

### 2.2. Абстракция облачных провайдеров (`CloudSyncProvider`)

Единый контракт в `lib/services/cloud/cloud_sync_provider.dart` изолирует бизнес-логику от конкретной облачной платформы:

```dart
enum CloudStorageMode { localOnly, googleDrive, appleICloud }

class CloudAccountInfo {
  final CloudStorageMode mode;
  final String displayName; // 'Google Диск (user@gmail.com)' | 'Apple iCloud'
  final String? email;
  final int? usedBytes;
}

class RemoteSyncManifest {
  final int schemaVersion;
  final int revision;
  final DateTime updatedAt;
  final Map<String, String> photoHashes; // sha256 -> remoteFileId / relativePath
  final String dbSnapshotFileId;
}

abstract class CloudSyncProvider {
  CloudStorageMode get mode;
  bool get isSupportedOnCurrentPlatform;
  Future<bool> isAvailable();

  /// Подключение в 1 тап (для iCloud — мгновенно без экрана логина)
  Future<CloudAccountInfo?> signIn({bool silent = false});
  Future<void> signOut();
  Future<CloudAccountInfo?> getCurrentAccount();

  /// Операции дельта-синхронизации
  Future<RemoteSyncManifest?> fetchManifest();
  Future<void> uploadManifest(RemoteSyncManifest manifest);

  Future<Uint8List?> downloadDatabaseDeltaOrSnapshot(String fileId);
  Future<String> uploadDatabaseSnapshot(Uint8List gzippedJsonBytes);

  Future<Uint8List?> downloadPhotoBlob(String sha256, String remoteRef);
  Future<String> uploadPhotoBlob(String sha256, Uint8List webpBytes);
  Future<void> deletePhotoBlob(String remoteRef);
}
```

#### Реализация 4 вариантов хранения

1. **`LocalOnlyProvider` (по умолчанию из коробки):**
   - Нулевые настройки, нулевые разрешения, 100% приватность. Вся база в Drift SQLite + `chefbook_media/`.

2. **`GoogleDriveCloudProvider` (Android + iOS + Web — вход в 1 касание):**
   - **Ключевое изменение против v1.1:** OAuth-проект в Google Cloud Console принадлежит **издателю ChefBook** (один общий verified OAuth-проект на всех пользователей), а не пользователю!
     - Для Android регистрируются 2 OAuth Client ID: SHA-1 от **Google Play App Signing** (для пользователей Play) и SHA-1 от локального release keystore (для Direct APK).
     - Для iOS регистрируется 1 iOS OAuth Client ID + `GIDClientID` / reversed URL scheme в `Info.plist`.
     - Пользователю **никогда** не показываются SHA-1, Package ID или Cloud Console — только кнопка **«Подключить Google Диск»** → стандартное системное окно выбора Google-аккаунта → готово!
   - **Почему критически важно использовать scope `drive.appdata` (`https://www.googleapis.com/auth/drive.appdata`):**
     - **Отсутствие дорогостоящего аудита CASA:** В классификации Google OAuth полные права (`drive`, `drive.readonly`) являются *Restricted scopes* и требуют ежегодного независимого аудита безопасности **CASA Tier 2** (стоимость `$500–$4 500+/год` и месяцы проверок). В отличие от них, `drive.appdata` (как и `drive.file`) относится к **Non-Sensitive / Recommended scopes** — верификация бренда в Google Cloud **бесплатна ($0)** и проходит за 3–7 рабочих дней!
     - **Защита целостности дельта-синхронизации:** В `appDataFolder` хранятся скрытые служебные файлы (`manifest.json`, `db_v2.json.gz`, папка `photos/{sha256}.webp`). Пользователь не может случайно удалить или переименовать отдельный файл фото в интерфейсе Google Диска и сломать базу, при этом он всегда видит размер данных ChefBook в разделе *«Google Диск → Настройки → Управление приложениями»* и может очистить их в любой момент.
     - **100% кроссплатформенность:** Повар с Android-телефоном и iPad (или переходящий с Android на iPhone) получает мгновенную двустороннюю синхронизацию через свой Google Диск!

3. **`AppleICloudProvider` (iOS / iPadOS — 0 экранов входа):**
   - Использует нативный **Apple iCloud Drive Ubiquity Container** (`iCloud.com.chefbook.chefRecipeBox`), подключённый через Capability `iCloud → iCloud Documents` в Xcode (пакет `icloud_storage` или компактный собственный Swift `MethodChannel` поверх `FileManager.url(forUbiquityContainerIdentifier:)` + `NSFileCoordinator` / `NSMetadataQuery` ~200 строк кода).
   - **Почему на iOS это идеально:** на iPhone/iPad пользователь уже авторизован в Apple ID на уровне ОС — подключение iCloud в ChefBook **вообще не требует экрана логина/пароля**.
   - **Единый протокол с Google Drive:** Внутри скрытого контейнера `Documents/` (или приватного контейнера приложения) лежит та же самая файловая структура (`manifest.json`, `db_v2.json.gz`, `photos/{sha256}.webp`). Это позволяет переиспользовать **100% кода дельта-синхронизации и LWW-мерджа**, а в перспективе (v2.5+) добавить тихие push-уведомления через CloudKit Subscription.

4. **Универсальный переносимый формат `.chefbook` (`ChefBookArchiveService`):**
   - Чтобы не раздувать APK/IPA сторонними SDK (Dropbox, OneDrive, Яндекс.Диск), поддерживается открытый самодостаточный архив **`.chefbook`** (стандартный ZIP-архив через пакет `archive`):
     ```text
     my_recipes_2026-12-15.chefbook (ZIP)
     ├── manifest.json          # schemaVersion: 2, appVersion, recipeCount, exportedAt
     ├── database.json          # Все таблицы без Base64 (только ссылки photoHash)
     └── photos/
         ├── 9f86d081...webp    # Только full_1080.webp (thumb перегенерируется локально)
         └── a4b2c910...webp
     ```
   - Экспортируется в 1 тап через системный Share Sheet (в Telegram, AirDrop, Dropbox, OneDrive, «Файлы», флешку). При импорте на Android/iOS поддерживается как новый `.chefbook`, так и старый `chefbook_backup.json` из v1.x (полная обратная совместимость).

---

### 2.3. Протокол дельта-синхронизации записей и фото (килобайты вместо мегабайт)

```mermaid
sequenceDiagram
    participant App as ChefBook (SQLite + WebP)
    participant Coord as CloudSyncCoordinator
    participant Cloud as Google Drive / iCloud

    App->>Coord: sync() (по изменению с debounce 5с / по открытию)
    Coord->>Cloud: 1. Скачать manifest.json (~2 КБ)
    alt Облако пустое (первая синхронизация)
        Coord->>Cloud: Загрузить новые фото photos/{sha256}.webp (параллельно по 3)
        Coord->>Cloud: Загрузить db_v2.json.gz + manifest.json
    else В облаке есть данные
        Coord->>Coord: 2. Сравнить localRevision vs remote.revision
        opt remote.revision > lastSyncedRevision
            Coord->>Cloud: Скачать db_v2.json.gz (~15–80 КБ даже для 500 рецептов!)
            Coord->>Coord: 3. Запись-уровневый LWW Merge по updatedAt + Tombstones
            Coord->>App: Применить изменения в SQLite транзакции
        end
        Coord->>Coord: 4. Вычислить diff хэшей фото (missingLocal / missingRemote)
        par Загрузка новых фото в облако
            Coord->>Cloud: Upload только missingRemote WebP-файлы
        and Докачка недостающих фото с облака
            Coord->>Cloud: Download только missingLocal WebP-файлы -> сгенерировать thumb_360
        end
        opt Были локальные изменения
            Coord->>Cloud: 5. Загрузить обновлённый db_v2.json.gz + manifest.json (revision + 1)
        end
    end
    Coord-->>App: Готово (передано: например, 14 КБ вместо 45 МБ)
```

**Ключевые гарантии протокола:**
- **Экономия трафика 99%:** `database.json` без фото для **500 рецептов** занимает ~400 КБ в чистом JSON и всего **~60–90 КБ в GZIP**. Изменение ингредиента или создание заметки пересылает ~70 КБ (без повторной отправки фотографий!).
- **Устойчивость к обрыву сети:** Фотографии загружаются как неизменяемые файлы по SHA-256 **до** обновления `manifest.json`. Если интернет пропал на середине, при следующей попытке уже загруженные фото пропускаются.
- **Очистка мусора (GC):** Удалённые рецепты попадают в `tombstones`; фото-блобы, на которые не ссылается ни один активный рецепт более 30 дней, безопасно удаляются сборщиком мусора.

---

### 2.4. Безопасное переключение хранилища (Zero Data Loss)

В настройках («Хранилище и облако») пользователь видит понятный переключатель с тремя карточками: **«На устройстве»**, **«Google Диск»**, **«Apple iCloud»** (на iOS). Переключение проходит через защищённый мастер миграции:

| Сценарий перехода | Поведение системы |
|---|---|
| **Local → Cloud (облако пустое)** | Показывает прогресс: «Выгружаем 42 рецепта и 28 фото (~4.2 МБ)…». Локальная база остаётся основной (Local-First), включается автосинхронизация. |
| **Local → Cloud (в облаке уже есть база)** | **Обязательный экран предпросмотра конфликта:** «На устройстве: 12 рецептов. В облаке: 64 рецепта (изм. вчера)». 3 явные кнопки: **1) Объединить обе базы (рекомендуется, LWW merge)**, **2) Оставить только облачную**, **3) Перезаписать облако локальной**. |
| **Cloud → Local (отключение облака)** | 1) Проверяет, что все фото из облака полностью скачаны локально (гидратация); 2) Отвязывает провайдер и отзывает локальный статус синхронизации; 3) **Никогда не удаляет** копию в облаке молча (предлагает чекбокс «Оставить резервную копию в облаке» — включён по умолчанию). |
| **Google Диск ↔ Apple iCloud** | Локальная база SQLite выступает безопасным «мостом»: сначала завершается полная синхронизация и докачка всех фото из облака A → затем запускается мастер подключения облака B → только после успешной загрузки в B провайдер A отключается. |

---

## 3. Zero-Config импорт из интернета, перевод и движок БЖУ

Цель: чтобы повар мог добавить рецепт с любого популярного сайта, из Telegram или Instagram за **2 касания и без ввода API-ключей**.

### 3.1. Системное меню «Поделиться → ChefBook» (Android & iOS)

Вместо ручного копирования URL и переключения приложений:
- **Android:** регистрация `<intent-filter>` для `android.intent.action.SEND` (`text/plain`) в `AndroidManifest.xml` + пакет `share_handler` (или `receive_sharing_intent`). Пользователь в Chrome, Telegram, YouTube или Instagram жмёт **Поделиться → ChefBook** — приложение сразу открывает экран предпросмотра импорта.
- **iOS:** нативный **iOS Share Extension** (target в Xcode + общий `App Group: group.com.chefbook.shared`). Работает из Safari, Instagram, Pinterest, TikTok, Заметок.

### 3.2. Многоуровневый Zero-Config пайплайн импорта

```mermaid
flowchart LR
    IN["Ссылка / Текст\n(Share Sheet или вставка)"] --> T1["Tier 1: JSON-LD Schema.org\n+ Microdata + CP1251"]
    T1 -->|Неполно| T15["Tier 1.5: Адаптеры топ-сайтов\nEda.ru • Povarenok • RussianFood\nGastronom • Allrecipes • BBC • SeriousEats"]
    T1 -->|Готово| LANG{"Язык не совпадает\nс языком приложения?"}
    T15 -->|Готово| LANG
    T15 -->|Соцсеть / сложный сайт| T2["Tier 2: Thin AI Proxy\n(Бесплатная квота / Pro / BYOK)"]
    LANG -->|Да, офлайн| ML["Google ML Kit Translate\n+ Кулинарный глоссарий\n(0 ₽ • 0 API-ключей)"]
    LANG -->|Нет| DRAFT["Готовая техкарта +\nАвто-КБЖУ + WebP фото"]
    ML --> DRAFT
    T2 --> DRAFT
```

#### Конкретные улучшения парсера (Tier 1 + Tier 1.5 — 100% бесплатно и на устройстве)
1. **Поддержка кодировки `windows-1251`:** критично для рунета — такие гиганты, как `russianfood.com` и часть страниц `povarenok.ru`, отдают HTML в CP1251, из-за чего стандартный `utf8.decode` превращает текст в нечитаемые символы. Добавляем лёгкую таблицу декодирования CP1251 по заголовку `Content-Type` / `<meta charset>`.
2. **Выделенные site-адаптеры (`SiteRecipeAdapter`):** модульные адаптеры с юнит-тестами на сохранённых HTML-фикстурах для 8 топовых кулинарных порталов:
   - **RU:** `eda.ru`, `povarenok.ru`, `russianfood.com`, `gastronom.ru`, `gotovim-doma.ru`.
   - **EN:** `allrecipes.com`, `bbcgoodfood.com`, `seriouseats.com`.
3. **Изоляция парсинга:** весь HTML-парсинг и очистка DOM выполняются внутри `Isolate.run(...)` — интерфейс остаётся на 60/120 FPS даже при разборе 2-мегабайтных страниц WordPress.

### 3.3. Бесплатный офлайн-перевод без API-ключа (`google_mlkit_translation`)

Для массового пользователя перевод английского/итальянского/французского рецепта на русский (и обратно) **не должен требовать API-ключ**:
- **Движок:** `google_mlkit_translation` (Android + iOS). Языковая модель (~30 МБ) скачивается по требованию один раз при первом импорте иностранного рецепта, после чего перевод работает **мгновенно, бесплатно и офлайн**.
- **Кулинарный постпроцессинг (`CulinaryTranslationGlossary`):** перед/после ML Kit применяется словарь из 300+ профессиональных терминов, который исправляет машинные огрехи (`heavy cream` → «сливки 33%», `all-purpose flour` → «мука пшеничная в/с», `kosher salt` → «крупная соль», `shallot` → «лук-шалот», `simmer` → «томить на слабом огне», `tbsp` → «ст.л.»).
- **Web-фолбэк:** на Web (где ML Kit недоступен) используется бесплатный лимит AI Proxy или BYOK.

### 3.4. Тонкий Serverless AI Proxy (Tier 2 — для Instagram, YouTube и сложных сайтов)

Чтобы импорт ссылок из Instagram/YouTube/TikTok, сырого текста и фото бумажных техкарт (OCR) работал **без создания ключей пользователем**:
- **Архитектура:** минимальный безсерверный прокси (~150 строк TypeScript) на **Cloudflare Workers** (бесплатно до 100 000 запросов/день) или **Supabase Edge Functions**.
- **Эндпоинты:**
  - `POST /v1/extract-recipe` — принимает очищенный текст/субтитры/описание поста и возвращает строгий JSON `Recipe` через `gemini-2.5-flash` (~`$0.0003` за рецепт!).
  - `POST /v1/estimate-nutrition` — батч-оценка КБЖУ для неизвестных ингредиентов.
- **Защита от злоупотреблений (без регистрации!):**
  - **Firebase App Check** (Play Integrity на Android + App Attest на iOS) отсекает неавторизованных ботов и скрипты.
  - Бесплатная стартовая квота на устройство: например, **10 AI-импортов в месяц бесплатно** (при стоимости `$0.0003` за запрос, 10 000 активных пользователей обойдутся издателю менее чем в `$30/мес`!).
  - Для активных пользователей: опциональная подписка **ChefBook Pro** (безлимитный AI + PDF-ТТК + фудкост) **И** сохранение режима **BYOK (свой API-ключ)** в расширенных настройках.

### 3.5. Эволюция офлайн-движка БЖУ

- Расширение встроенной базы `NutritionDatabase` со **182 до 500+ продуктов** (RU/EN, включая региональные крупы, виды сыров, растительное молоко, азиатские пасты, специи, полуфабрикаты).
- **Локальное кэширование AI-оценок в SQLite (`custom_nutrition_items`):** если AI один раз определил КБЖУ для «пасты юдзу кошо», оно сохраняется в локальной базе и впредь считается мгновенно офлайн.
- **Пресеты термических потерь (ужарка / уварка / привар):** подсказка `targetYieldGrams` в редакторе техкарты (например: жарка говядины `-28%`, варка пасты `+120%`, запекание овощей `-20%`).

---

## 4. Производительность и размер сборки: доведение до уровня нативного приложения

### 4.1. Целевые метрики качества (KPI)

| Метрика | Текущая `v1.1.0+2` | Цель `v2.0` | За счёт чего достигается |
|---|---|---|---|
| **Размер загрузки Android** | `61.9 МБ` (universal APK) | **`18–22 МБ`** | `--split-per-abi` / `.aab` (Google Play) + R8 + `shrinkResources` |
| **Холодный старт (mid-range Android)** | ~1.8–2.5 с (растёт с базой) | **`< 1.2 с`** | Drift SQLite lazy-load + отсутствие парсинга монолитного JSON при старте |
| **Плавность скролла (1 000+ рецептов)** | Просадки при декодировании Base64 | **`60–120 FPS`** (0 jank) | Файловые `thumb_360.webp` + `SliverGrid` + `Selector` + `RepaintBoundary` |
| **Поиск по каталогу (1 000 рецептов)** | Линейный обход Dart-списка | **`< 5 мс`** | Виртуальная таблица **SQLite FTS5** |
| **Потребление RAM (500 фото-рецептов)** | Риск OOM (`> 300 МБ` Base64 + RAM) | **`< 120 МБ`** | Фото не хранятся в Dart heap; читаются с диска по `cacheWidth` |
| **Время сохранения правки рецепта** | Блокирующий `jsonEncode` всей базы | **`< 3 мс`** (async) | Точечный `UPSERT` 1 строки в SQLite в фоновом изоляте |

### 4.2. Конкретные инженерные меры по уменьшению APK с 62 МБ до ~20 МБ

1. **Отказ от universal APK в пользу Split-ABI и Android App Bundle (`.aab`):**
   - Для Google Play: `flutter build appbundle --release` — Google Play сам доставляет пользователю только его архитектуру (`arm64-v8a` для 98% современных устройств) и нужную плотность ресурсов. Сразу **минус ~35–38 МБ**.
   - Для прямых скачиваний (GitHub Releases): `flutter build apk --release --split-per-abi` (отдельный `arm64-v8a` ~19–22 МБ и `armeabi-v7a` ~18 МБ).
2. **Включение R8 и удаления неиспользуемых ресурсов в [`android/app/build.gradle.kts`](file:///home/antigravity/chef_recipe_box/android/app/build.gradle.kts):**
   ```kotlin
   buildTypes {
       release {
           signingConfig = signingConfigs.getByName("release")
           isMinifyEnabled = true
           isShrinkResources = true
           proguardFiles(
               getDefaultProguardFile("proguard-android-optimize.txt"),
               "proguard-rules.pro"
           )
       }
   }
   ```
   Дополнительно: вынести пароли keystore из `build.gradle.kts` в gitignored-файл `android/key.properties` и GitHub Actions Secrets!
3. **Аудит зависимостей и ассетов:**
   - Оптимизация `assets/images/chefbook_logo.png` (перевод в сжатый PNG/WebP или SVG), сохранение `--tree-shake-icons` (уже даёт экономию 98.7% на иконках).
   - Проверка целесообразности пакета `material_ui: ^1.1.0` относительно встроенного `package:flutter/material.dart` (если это тонкая обёртка Flutter 3.50 — оставить, но не дублировать шрифты/ресурсы).
   - Языковые модели ML Kit **не вшиваются** в APK, а загружаются по требованию (on-demand).

### 4.3. Устранение лагов UI на Android и iOS

- **Вынос тяжёлой работы в `Isolate.run`:** HTML-парсинг (`RecipeImporterService`), генерация `thumb_360.webp` / `full_1080.webp`, упаковка/распаковка `.chefbook` ZIP, GZIP-сжатие при облачной синхронизации.
- **Тонкая реактивность в UI:** замена корневого `context.watch<AppProvider>()` на `context.select<AppProvider, ...>(...)` в [`RecipesScreen`](file:///home/antigravity/chef_recipe_box/lib/screens/recipes_screen.dart), [`RecipeDetailScreen`](file:///home/antigravity/chef_recipe_box/lib/screens/recipe_detail_screen.dart) и [`HomeShell`](file:///home/antigravity/chef_recipe_box/lib/screens/home_shell.dart), чтобы изменения в корзине или заметках не перестраивали сетку рецептов.
- **Оптимизация списков и карточек:** `RepaintBoundary` вокруг каждой карточки, `Image.file(thumbFile, cacheWidth: 360, gaplessPlayback: true)`, предзагрузка `cacheExtent: 600` в `CustomScrollView` / `SliverGrid`.
- **Кухонный комфорт (Cook Mode):** добавление `wakelock_plus` (экран не гаснет во время готовки) + нативные локальные уведомления для таймеров (`flutter_local_notifications`), чтобы таймер сработал со звуком, даже если повар свернул приложение.

---

## 5. Стратегия релизов, автообновлений и публикации в сторах

Персональная ссылка на Google Drive (`version.json` в `UpdateService`) полностью заменяется профессиональной мультиканальной дистрибуцией с разделением сборок через `--dart-define=DIST_CHANNEL=play|appstore|direct`.

### 5.1. Каналы распространения и политика обновлений

| Канал | Формат сборки | Механизм обновлений | Назначение |
|---|---|---|---|
| **Google Play (Android)** | `.aab` (App Bundle) + Play App Signing | Официальный **Google Play In-App Updates** (`in_app_update`, Flexible mode). Самостоятельный загрузчик APK **отключён на этапе компиляции** (требование правил Google Play). | Основной массовый Android-канал (Internal → Closed Testing → Production). |
| **Apple App Store (iOS)** | `.ipa` (Xcode / Codemagic / GitHub Actions `macos-15`) | Автообновления App Store + мягкий баннер «Доступна новая версия» со ссылкой на страницу App Store (без sideloading). | Основной канал для iPhone/iPad (TestFlight → Production). |
| **GitHub Releases (Direct Android)** | Split APKs (`arm64-v8a`, `armeabi-v7a`) | [`UpdateService`](file:///home/antigravity/chef_recipe_box/lib/services/update_service.dart) читает статический `latest.json` с **GitHub Releases / GitHub Pages** (CDN без лимитов и антивирус-заглушек Google Drive) и скачивает нужную ABI-сборку. | Для пользователей без Google Play (Huawei, кастомные прошивки, прямые установки). |
| **Web (PWA)** | `flutter build web --release` | Автообновление через Service Worker при деплое на Cloudflare Pages / GitHub Pages. | Быстрое демо, доступ с ноутбука/планшета. |

### 5.2. Чек-лист издателя (аккаунты, бюджет, верификация, юридика)

| Пункт | Стоимость / Сроки | Что нужно подготовить |
|---|---|---|
| **1. Google Play Developer Account** | **\$25 разово** | Регистрация аккаунта, верификация личности. **Важно:** для новых личных аккаунтов Google Play требуется **закрытое тестирование (Closed Testing): минимум 12 тестировщиков в течение 14 дней подряд** перед выходом в Production (учитывать в графике релиза!). |
| **2. Apple Developer Program** | **\$99 / год** | Регистрация, настройка App ID `com.chefbook.chefRecipeBox`, включение Capabilities (`iCloud Documents`, `App Groups` для Share Extension), сертификаты дистрибуции, загрузка через TestFlight. |
| **3. Google Cloud OAuth Verification (`drive.appdata`)** | **\$0** (3–7 раб. дней) | Создать production-проект `ChefBook`, добавить Android (Play App Signing SHA-1 + Direct SHA-1), iOS и Web OAuth Client ID. Пройти бренд-верификацию OAuth Consent Screen: указать домен, Privacy Policy и короткое видео (60 сек) с демонстрацией кнопки «Подключить Google Диск». **Аудит CASA не требуется**, т.к. `drive.appdata` — non-sensitive scope. |
| **4. Политика конфиденциальности и Terms** | **\$0** (GitHub Pages / Cloudflare Pages) | Опубликовать двуязычные (RU/EN) `Privacy Policy` и `Terms of Use` на публичном URL (`https://chefbook.app/privacy`). Чётко описать: рецепты хранятся локально или в личном Google Drive / iCloud пользователя; удаление данных полностью под контролем пользователя (упрощает прохождение Google Play Data Safety и Apple Privacy Nutrition Labels). |
| **5. CI/CD автоматизация** | **\$0** (GitHub Actions) | Workflow на push тега `v*`: прогон `flutter analyze` + `flutter test` → сборка `.aab`, split APKs + генерация `latest.json` в GitHub Release → (опционально) сборка iOS `.ipa` на `macos-15` и заливка в TestFlight через `fastlane` / `xcrun altool`. |

---

## 6. Поэтапная дорожная карта (v1.2 → v2.0 → v2.5): приоритеты, стек и оценка трудоёмкости

### 6.1. Рекомендуемые пакеты (совместимые с Flutter `3.50.0` / Dart `3.14.0`)

| Задача | Пакет (pub.dev) | Целевая версия | Платформы |
|---|---|---|---|
| Локальная БД + FTS5 | `drift`, `drift_flutter`, `sqlite3_flutter_libs`, `drift_dev` | `^2.24.0` | Android, iOS, Web |
| Файловые пути и кэш | `path_provider`, `path` | `^2.1.5`, `^1.9.1` | Android, iOS |
| Сжатие фото в WebP | `flutter_image_compress` (+ `image` fallback на Web) | `^2.4.0` | Android, iOS, Web |
| Хэширование фото SHA-256 | `crypto` | `^3.0.6` | Все |
| Архив `.chefbook` (ZIP) | `archive` | `^4.0.4` | Все |
| Apple iCloud контейнер | `icloud_storage` (или нативный Swift MethodChannel) | `^2.2.0` | iOS |
| Системный Share Sheet | `share_handler` | `^0.0.22` | Android, iOS |
| Бесплатный офлайн-перевод | `google_mlkit_translation` | `^0.13.0` | Android, iOS |
| Экран не гаснет в Cook Mode | `wakelock_plus` | `^1.2.10` | Android, iOS, Web |
| Фоновые уведомления таймеров | `flutter_local_notifications` | `^18.0.1` | Android, iOS |
| Обновления Google Play | `in_app_update` | `^4.2.3` | Android (Play) |
| Экспорт ТТК в PDF (v2.5) | `pdf`, `printing` | `^3.11.3`, `^5.14.0` | Все |

---

### 6.2. График релизов и декомпозиция работ

```mermaid
flowchart LR
    V11["v1.1.0 (Текущая)\nЛичный MVP\n62 МБ APK • SharedPrefs"] --> V12["v1.2 (2–3 нед.)\nZero-Config Quick Wins\n~20 МБ APK • OAuth 1 тап\nShare Sheet • GitHub Releases"]
    V12 --> V20["v2.0 (4–6 нед.)\nМассовый релиз (Play + App Store)\nDrift SQLite + WebP • Delta Sync\nGoogle Drive + iCloud • ML Kit"]
    V20 --> V25["v2.5 (4–6 нед.)\nChef Pro & AI Ecosystem\nAI Proxy • ТТК PDF • Фудкост\nДиет-цели и фокус на белке"]
```

#### Этап 1 — `v1.2` «Быстрые победы и фундамент Zero-Config» (`2–3 недели`)

| Приоритет | Задача | Результат для пользователя / продукта | Оценка |
| :---: |---|---|---|
| **P0** | Split-ABI (`--split-per-abi`), `.aab`, R8 (`isMinifyEnabled` + `isShrinkResources`), вынос паролей в `key.properties` | Размер Android-сборки падает с **61.9 МБ до ~20 МБ**, готова база под Google Play. | 2 дня |
| **P0** | Publisher-owned Google Cloud OAuth (`drive.appdata`), удаление SHA-1 / Developer-подсказок из основного UI `SyncScreen` | Кнопка «Войти через Google» работает в **1 касание без `ApiException: 10`**. | 3 дня |
| **P0** | Перевод `UpdateService` на GitHub Releases (`latest.json`) + флаги `DIST_CHANNEL=play\|appstore\|direct` | Надёжные автообновления без лимитов личного Google Drive; соответствие правилам сторов. | 2 дня |
| **P0** | Системный «Поделиться → ChefBook» (Android Intent + базовая интеграция) + поддержка кодировки `windows-1251` и адаптеры RU/EN сайтов (`eda.ru`, `povarenok.ru`, `russianfood.com`, `gastronom.ru`, `allrecipes.com`, `bbcgoodfood.com`, `seriouseats.com`) | Импорт рецепта прямо из браузера в 2 тапа, корректная кириллица на топ-сайтах рунета. | 4 дня |
| **P1** | `wakelock_plus` в Cook Mode + `Selector` оптимизации в `RecipesScreen` + `Isolate.run` для HTML-парсинга | Экран не гаснет при готовке, исчезают лишние перерисовки и фризы при парсинге. | 2–3 дня |

#### Этап 2 — `v2.0` «Масштабируемое хранилище, Apple iCloud и выход в Google Play + App Store» (`4–6 недель`)

| Приоритет | Задача | Результат для пользователя / продукта | Оценка |
| :---: |---|---|---|
| **P0** | Переход на **Drift (SQLite + FTS5)** + `MediaFileStore` (`thumb_360.webp` + `full_1080.webp`) + автомиграция `v1.1 → v2.0` | Снятие потолка в 50–100 рецептов; 60–120 FPS на 1 000+ рецептах; поиск `< 5 мс`; офлайн-кэш всех фото. | 8–10 дней |
| **P0** | Слой `CloudSyncProvider` + **Delta Sync Protocol** (SHA-256 фото + GZIP JSON + LWW/Tombstones) для `LocalOnly` и `GoogleDriveCloudProvider` | Синхронизация правки тратит килобайты вместо десятков мегабайт; работает на Android + iOS. | 6–7 дней |
| **P0** | **`AppleICloudProvider`** (iCloud Drive Ubiquity Container `iCloud.com.chefbook.chefRecipeBox`) + iOS Share Extension | Нативная синхронизация на iPhone/iPad без экранов логина + импорт из Safari. | 5–6 дней |
| **P0** | Мастер безопасного переключения хранилища (Conflict Preview Dialog) + универсальный `.chefbook` ZIP экспорт/импорт | Переход Local ↔ Google ↔ iCloud без потери данных + переносимость в Dropbox/OneDrive/Telegram. | 4 дня |
| **P1** | Бесплатный офлайн-перевод (`google_mlkit_translation`) + кулинарный глоссарий (300+ терминов) | Автоперевод иностранных рецептов «из коробки» без API-ключей. | 3–4 дня |
| **P1** | Zero-Config онбординг (3 коротких экрана: «Сразу к делу» → опциональный выбор облака) + нативные уведомления таймеров (`flutter_local_notifications`) | Безупречное первое впечатление и надёжные фоновые таймеры. | 3–4 дня |
| **P0** | Подготовка к сторам: Privacy Policy, OAuth-верификация `drive.appdata`, Google Play Closed Testing (14 дней), Apple TestFlight → App Store Review | Официальный публичный релиз ChefBook v2.0 в Google Play и Apple App Store. | 4–5 дней (+ 14 дней окна Play) |

#### Этап 3 — `v2.5` «Chef Pro, ИИ без ключей и профессиональные инструменты» (`4–6 недель`)

| Приоритет | Задача | Результат для пользователя / продукта | Оценка |
| :---: |---|---|---|
| **P1** | **Thin Serverless AI Proxy** (Cloudflare Workers + Firebase App Check): 10 бесплатных AI-импортов/мес + ChefBook Pro / BYOK; импорт описаний из Instagram/YouTube/TikTok и фото бумажных рецептов (OCR) | Импорт из соцсетей и с фотографий книг без настройки ключей; база для устойчивой монетизации. | 6–7 дней |
| **P1** | **Экспорт ТТК (технологической карты) в PDF:** красивая печатная форма (брутто/нетто, выход, КБЖУ, технология, фото, логотип кухни/шефа) | Профессиональный инструмент для ресторанов, заготовочных цехов и кулинарных студий. | 4–5 дней |
| **P2** | **Калькулятор себестоимости и фудкоста (Food Cost):** справочник закупочных цен ингредиентов, автоматический расчёт себестоимости порции, наценки и маржи с учётом вложенных заготовок | Закрывает главную боль шеф-поваров и владельцев кафе/кондитерских. | 5–6 дней |
| **P2** | **Расширенный БЖУ 2.0 и диет-цели (фокус на белке):** расширение офлайн-базы до 500+ продуктов, пресеты ужарки/уварки, акцент на белке (белок на 100 ккал, фильтр «Высокобелковые», дневные целевые планки БЖУ/ккал в календаре питания) | Привлекает огромную смежную аудиторию ЗОЖ/фитнес-кулинаров без перегрузки интерфейса шефа (включаемый режим). | 4–5 дней |
| **P2** | **Совместная книга (опционально для команд/семьи):** импорт/подписка на общую папку техкарт по ссылке или экспорт пакета меню | Расширение сценария от личной книги к маленькой кухне/семье. | 4–5 дней |

---

### 6.3. Резюме ключевых решений, которые фиксируем перед стартом разработки

1. **Никаких собственных серверов для хранения рецептов пользователей:** данные живут локально (Drift SQLite + WebP) и синхронизируются напрямую в личный **Google Диск (`drive.appdata`)** или **Apple iCloud** пользователя, плюс универсальный **`.chefbook` ZIP** для всех остальных сервисов.
2. **Полный отказ от технической настройки со стороны пользователя:** OAuth-клиенты регистрирует издатель ChefBook один раз, перевод работает бесплатно офлайн через Google ML Kit, а сложный AI-импорт закрывается тонким Serverless Proxy с бесплатной квотой (при сохранении BYOK для профи).
3. **Разделение сборок на `direct` (GitHub Releases) и `store` (Google Play / App Store):** гарантирует соблюдение правил модерации сторов и уменьшает установочный вес приложения в 3 раза (`~20 МБ` вместо `61.9 МБ`).
4. **Плавная эволюция без переписывания с нуля:** проверенное доменное ядро `v1.1.0` (модели, рекурсивный движок КБЖУ, парсеры, UI-тема, тесты) полностью сохраняется и поэтапно пересаживается на масштабируемый фундамент `v1.2 → v2.0 → v2.5`.
