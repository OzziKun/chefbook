# Отчёт по тестированию и сборке (QA Report) — ChefBook

**Проект:** `chef_recipe_box` (ChefBook — профессиональная книга рецептов и техкарт для повара)  
**Текущий релиз:** **`v1.2.0 (build 3)`** (`pubspec.yaml`: `1.2.0+3`)  
**Платформа и SDK:** Flutter `3.50.0` (channel stable), Dart `3.14.0`, Android `applicationId`: `com.chefbook.chef_recipe_box`, iOS `PRODUCT_BUNDLE_IDENTIFIER`: `com.chefbook.chefRecipeBox`  
**Статус релиза:** **ГОТОВО К ВЫПУСКУ** — `flutter analyze` (0 замечаний), **66 / 66** автотестов пройдено, подписанные R8-оптимизированные релизные Android APK (`arm64-v8a` + universal) и Web-сборка успешно собраны и верифицированы.

---

## Релиз v1.1.0 (build 2) — Итоги QA-верификации

### 1. Статический анализ и автоматизированные тесты (`v1.1.0+2`)

- **`flutter analyze`:** `No issues found!` (0 ошибок, 0 предупреждений, 0 lint-замечаний).
- **`flutter test`:** **50 / 50 тестов пройдено (100% PASS, 0 падений, 0 RenderFlex overflow)** на мобильном (`390×844`) и десктопном (`1280×800`) экранах в обеих локалях (`RU` и `EN`).

| Файл тестов | Кол-во тестов | Статус | Покрытые сценарии |
| --- | :---: | :---: | --- |
| `test/v1_1_features_test.dart` | 9 | PASS | `UpdateService` (новый `buildNumber` `3 > 2`, актуальная версия `2 == 2`, более высокий semver `1.2.0 > 1.1.0` при равном `buildNumber`, `compareSemver`, устойчивость к битому JSON / HTML / пустому ответу / HTTP 500 / сетевой ошибке); `UpdateDialog` (рендер на `390×844` в `RU` и `EN` без overflow, отображение размера APK и release notes, закрытие по «Позже» / «Later»); изоляция `TimerProvider` от `AppProvider`; мемоизация и инвалидация кэша `getRecipeNutrition` (при редактировании рецепта и вложенной заготовки) и `filteredRecipes`; сериализация `AppSettings` (`localeCode`, `googleDriveFolderName`, `autoCheckUpdates`). |
| `test/widget_flows_test.dart` | 9 | PASS | Стартовые рецепты (`8 рецептов`), плюрализация RU/EN, фильтры категорий/избранного/поиска с debounce, смена вида сетка/список; переключение темы `Dark <-> Light` и языка `RU <-> EN` в Drawer, NavigationRail и `SettingsScreen`; карточка `Баклажан мисо` (БЖУ, пересчёт `×2`, переход в ЗАГОТОВКУ `Соус Мисо-глазурь`, запуск/пауза таймера); создание рецепта в `RecipeEditorScreen`; обход всех 5 вкладок в **RU** и **EN** (`Recipes`, `Calendar`, `Shopping`, `Notes`, `Sync`) + открытие и прокрутка `RecipeDetailScreen` на **мобильном `390×844`** и **десктопе `1280×800`** без overflow; проверка `SyncScreen` (кнопки файловой синхронизации Google Диска, ссылка на папку `ChefBook`, раскрытие OAuth-блока с копируемыми `Android Package ID` и `Release Keystore SHA-1` в RU и EN). |
| `test/nutrition_service_test.dart` | 13 | PASS | Конвертация единиц (`г`, `кг`, `мл`, `л`, `ст.л.`, `ч.л.`, `стакан`, `шт`, `зубчик`, `oz`, `lb`, плотности и веса из БД, `subRecipeServingGrams`); встроенная база из **182 продуктов** (RU/EN, нормализация `ё -> е`, удаление шумовых слов, пользовательские записи и учёт нераспознанных); расчёт КБЖУ (общий, на 100 г, на порцию, `targetYieldGrams`, ручные переопределения); рекурсивный расчёт вложенных ЗАГОТОВОК и защита от циклических ссылок (`A -> B -> A`, `A -> A`). |
| `test/recipe_importer_test.dart` | 9 | PASS | Парсинг ISO-8601 (`PT15M`, `PT1H30M`, `PT45S`, `P0DT0H15M`, `P1DT2H10M`); парсинг RU/EN строк ингредиентов; автоизвлечение таймеров из шагов; Tier 1 Schema.org JSON-LD (`@graph`, `HowToSection`) через `MockClient`; Tier 1 HTML/OpenGraph эвристика; Tier 2 AI-фолбэк (Gemini и OpenAI) + автоперевод на русский; локальный парсинг текста `importFromRawText`. |
| `test/sync_and_domain_test.dart` | 9 | PASS | Полный JSON round-trip `ChefBookBackupPayload`; `GoogleDriveSyncService.mergePayloads` (LWW по `updatedAt` + tombstones); `TimerService` (мультитаймеры, старт/пауза, `+1 мин`, сброс, завершение, восстановление); `AppProvider` (масштабирование по порциям/весу, умное сложение покупок, перенос календаря в покупки, CRUD заметок, экспорт/импорт JSON). |
| `test/widget_test.dart` | 1 | PASS | Базовый smoke-тест запуска `ChefBookApp` со стартовой базой. |
| **Итого (v1.1.0 build 2)** | **50** | **100% PASS** | **0 падений, 0 предупреждений анализатора, 0 layout overflow** |

### 2. Проверка производительности (Performance Guarantees)

- **Изоляция таймеров (`TimerProvider` vs `AppProvider`):** подтверждено автотестом — ежесекундные тики `TimerProvider`, а также действия `toggleTimerPause`, `addTimerSeconds`, `removeTimer` генерируют уведомления только в `TimerProvider` (`>= 5` событий) и **0** вызовов `AppProvider.notifyListeners()`.
- **Мемоизация КБЖУ (`AppProvider.getRecipeNutrition`):** подтверждено автотестом — повторные вызовы возвращают идентичный кэшированный объект (`identical == true`); не затрагивающие состав операции (например, `toggleFavorite`) сохраняют кэш; редактирование самого рецепта или связанной с ним вложенной заготовки (`prep_miso_glaze`) корректно инвалидирует кэш и пересчитывает КБЖУ.
- **Мемоизация каталога (`AppProvider.filteredRecipes`):** повторные чтения возвращают кэшированный неизменяемый список до изменения фильтров или списка рецептов.

### 3. Проверка готовности iOS (iOS Readiness Check)

- **Xcode-проект:** `ios/Runner.xcodeproj/project.pbxproj` настроен (`PRODUCT_BUNDLE_IDENTIFIER = com.chefbook.chefRecipeBox`, `IPHONEOS_DEPLOYMENT_TARGET = 15.0`).
- **Иконки приложения:** `ios/Runner/Assets.xcassets/AppIcon.appiconset/` содержит полный комплект из **15 PNG-файлов** (включая `Icon-App-1024x1024@1x.png`).
- **`ios/Runner/Info.plist`:** настроены `CFBundleDisplayName = ChefBook`, `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `ITSAppUsesNonExemptEncryption = false`, `LSApplicationQueriesSchemes` (`https`, `http`, `googledrive`).
- **Кроссплатформенная чистота кода:** `grep -rn "dart:io" lib/` — **0 совпадений** (отсутствуют Android/VM-зависимые импорты `dart:io`).
- **Документация релиза:** подготовлено двуязычное руководство `docs/IOS_RELEASE_GUIDE.md` (Xcode + Codemagic / GitHub Actions).

### 4. Подписанные релизные артефакты (v1.1.0 build 2)

| Платформа | Команда сборки | Статус | Путь к артефакту | Точный размер |
| --- | --- | :---: | --- | --- |
| **Android Signed APK** | `flutter build apk --release` | **SUCCESS** | `/home/antigravity/chef_recipe_box/build/app/outputs/flutter-apk/app-release.apk` | **`61,886,653` байт** (`61.9 MB` / `59.0 MiB`) |
| **Web (PWA)** | `flutter build web --release` | **SUCCESS** | `/home/antigravity/chef_recipe_box/build/web/` | **`44 MB`** (Wasm dry run: OK, tree-shake иконок: Material `-98.7%`, Cupertino `-99.7%`) |

**Верификация цифровой подписи APK (`apksigner verify --print-certs -v` & `keytool -list -v`):**
- **Keystore:** `android/app/chefbook-release.jks` (alias: `chefbook`, `CN=ChefBook, OU=Kitchen, O=ChefBook, L=World, ST=NA, C=US`, RSA 2048-bit)
- **Схема подписи:** `APK Signature Scheme v2: true` (`Verifies` — валидная релизная подпись; примечание: `keytool -printcert -jarfile` проверяет только устаревшую JAR v1-подпись, поэтому верификация v2-APK выполнена через официальный Android SDK `apksigner verify --print-certs -v` и сверена с `keytool -list -v` на keystore)
- **SHA-1 (совпадает 1-в-1):** `02:02:A4:44:75:9A:08:F2:F5:44:BB:FC:FD:BC:B8:EB:17:7A:5D:A3`
- **SHA-256:** `D8:6A:3D:9F:CD:D3:81:A5:D8:10:43:87:64:47:BD:86:79:EC:27:4C:C6:BE:9D:8E:67:34:D8:FA:16:06:23:07`

---

## История исправлений (v1.0.0 → v1.1.0)

## 3. Найденные и исправленные дефекты

В ходе QA-тестирования были выявлены и исправлены **8 реальных дефектов** (критический сбой первого запуска, 3 логических бага парсеров/AI/БЖУ, 4 переполнения мобильной вёрстки и сбой сети Maven Central при сборке Android):

1. **Критический сбой при работе со списком покупок на первом запуске** (`lib/providers/app_provider.dart:239`)
   - *Причина:* стартовый список `_shoppingItems` был объявлен как `const [...]` (неизменяемый список). Любое добавление, сложение, отметка или удаление позиции на свежей установке вызывало `UnsupportedError: Cannot modify an unmodifiable list`.
   - *Исправление:* список сделан изменяемым (`_shoppingItems = [const ShoppingItem(...), ...]`).

2. **Потеря однозначного количества в парсере ингредиентов** (`lib/services/ingredient_parser.dart:198`)
   - *Причина:* регулярное выражение `^[\-\•\*\–\—\·\d+\.\)]\s+` ошибочно включало `\d` внутрь символьного класса, из-за чего строки вида `"2 шт яйца"` или `"1 ст.л. масла"` обрезались до `"шт яйца"` (`amount = 0`).
   - *Исправление:* заменено на `^(?:[\-\•\*\–\—\·]|\d+[\.\)])\s+`, которое убирает только маркеры списка и нумерацию (`1. `, `2) `), не затрагивая количество продуктов.

3. **Искажение кириллицы (mojibake) в ответах Gemini и OpenAI** (`lib/services/ai_service.dart:278,316`)
   - *Причина:* использовался `response.body`, который в `package:http` декодируется как Latin-1 при отсутствии явного `charset=utf-8` в заголовке `Content-Type` (`'Лимонный тарт'` → `'Ð›Ð¸Ð¼Ð¾Ð½Ð½Ñ‹Ð¹ Ñ‚Ð°Ñ€Ñ‚'`).
   - *Исправление:* переход на `utf8.decode(response.bodyBytes, allowMalformed: true)` в `_callGemini` и `_callOpenAi`.

4. **Нерабочее удаление русских шумовых слов и ложные совпадения в `NutritionService`** (`lib/services/nutrition_service.dart:142,339`)
   - *Причина 1:* граница слова `\b` в Dart `RegExp` работает только для ASCII, поэтому русские шумовые слова (`свежий`, `тертый`, `очищенный`) не удалялись в `normalizeName`.
   - *Причина 2:* при нечётком поиске по токенам (`overlap > 0`) совпадение одного родового слова (`корень`, `экстракт`) давало ложное совпадение неизвестного продукта с `корень имбиря` / `ванильный экстракт`.
   - *Исправление:* использованы Unicode-совместимые границы `(?:^|(?<=[\s\-]))...(?=$|\s|\-)` и уточнено условие токенного совпадения (`overlap >= 2 || overlap == candTokens.length`).

5. **Вертикальный overflow нижнего меню «Добавить в ChefBook» на мобильном `390×844`** (`lib/screens/home_shell.dart:338-344`)
   - *Причина:* `showModalBottomSheet` без `isScrollControlled: true` ограничивал высоту до ~406 px, вызывая overflow на 143 px.
   - *Исправление:* добавлено `isScrollControlled: true` и обёртка `SingleChildScrollView`.

6. **Горизонтальный overflow палитры заглушек в редакторе рецепта на `390×844`** (`lib/screens/recipe_editor_screen.dart:261`)
   - *Причина:* `Row` с подписью и 6 кружками цветов выходил за ширину карточки на 49 px.
   - *Исправление:* `Row` заменён на адаптивный `Wrap`.

7. **Горизонтальный overflow заголовка карточки «ПЕРЕСЧЁТ ТЕХКАРТЫ» и футера Drawer на узком экране** (`lib/screens/recipe_detail_screen.dart:455`, `lib/widgets/chef_drawer.dart:250`)
   - *Причина:* при активном масштабе (`×2` + кнопка `Сбросить`) строка заголовка переполнялась на 69–92 px; аналогично в футере Drawer при крупном шрифте.
   - *Исправление:* текстовые элементы обёрнуты в `Flexible` с `TextOverflow.ellipsis` и компактными отступами.

8. **Защита Android Gradle-сборки от лимита Maven Central (`HTTP 429`)** (`android/settings.gradle.kts`, `android/build.gradle.kts`)
   - *Причина:* прямой запрос `repo.maven.apache.org` для плагина `:google_sign_in_android` возвращал `429 Too Many Requests`.
   - *Исправление:* добавлено официальное GCS-зеркало Maven Central (`https://maven-central.storage-download.googleapis.com/maven2`) в `pluginManagement`, `gradle.beforeProject` и `allprojects`.

---

## 5. Настройка Google Drive OAuth Client ID (Android и Web)

Основная файловая синхронизация (сохранение/слияние LWW `chefbook_backup.json` через Google Диск / Файлы / iOS Files) работает **сразу без настройки OAuth**. Для опциональной прямой синхронизации через Google Drive API выполните шаги в [Google Cloud Console](https://console.cloud.google.com/):

1. Создайте проект (или выберите существующий) → **APIs & Services → Library** → включите **Google Drive API**.
2. В разделе **OAuth consent screen** настройте экран согласия (External/Internal), добавьте scope:
   - `https://www.googleapis.com/auth/drive.file` (для видимой папки `ChefBook`), и/или
   - `https://www.googleapis.com/auth/drive.appdata` (для скрытой папки приложения).
3. **Для Android (значения доступны для копирования в 1 тап на вкладке «Синхрон»):**
   - **Credentials → Create Credentials → OAuth client ID → Android**.
   - **Package name:** `com.chefbook.chef_recipe_box`
   - **SHA-1 certificate fingerprint (Release Keystore `chefbook-release.jks`):** `02:02:A4:44:75:9A:08:F2:F5:44:BB:FC:FD:BC:B8:EB:17:7A:5D:A3`
   - (Опционально) при использовании Firebase положите `google-services.json` в `android/app/`.
4. **Для Web:**
   - **Credentials → Create Credentials → OAuth client ID → Web application**.
   - Добавьте свой домен/локальный origin в **Authorized JavaScript origins** (например, `http://localhost:8080`, `https://chefbook.example.com`).
   - Скопируйте полученный `CLIENT_ID.apps.googleusercontent.com` и укажите его **либо** прямо в приложении (**Вкладка «Синхрон» → Google Web OAuth Client ID**), **либо** раскомментируйте мета-тег в `web/index.html`:
     ```html
     <meta name="google-signin-client_id" content="YOUR_CLIENT_ID.apps.googleusercontent.com">
     ```

---

## Релиз v1.2.0 (build 3) — Итоги QA-верификации

### 1. Статический анализ и автоматизированные тесты (`v1.2.0+3`)

- **`flutter analyze`:** `No issues found!` (0 ошибок, 0 предупреждений, 0 lint-замечаний).
- **`flutter test`:** **66 / 66 тестов пройдено (100% PASS, 0 падений, 0 RenderFlex overflow)** на мобильном (`390×844`) и десктопном (`1280×800`) экранах в обеих локалях (`RU` и `EN`).

| Файл тестов | Кол-во тестов | Статус | Покрытые сценарии (`v1.2.0+3`) |
| --- | :---: | :---: | --- |
| `test/v1_2_features_test.dart` | 16 | PASS | Константы `1.2.0 (build 3)`, автоопределение локали (`ru`/`uk`/`be`/`kk` → `ru`, прочие → `en`), свежая установка (онбординг) vs обновление с `v1.1.0` (пропуск онбординга), JSON round-trip `AppSettings`; **Chef OS Pro math**: `coldLossPercent` (Брутто → Нетто, 20% чистка овощей, 10% зачистка мяса) + `hotLossPercent` (положительная ужарка `+28%` с концентрацией КБЖУ на 100 г и отрицательный привар крупы/пасты `-150%` → выход 250 г), `Recipe.isImported` и форматированный шаринг рецепта; **Free Web Importer**: `Cp1251Decoder` (байты Windows-1251, спецсимволы `Ёё№«»`, `Content-Type` header, `<meta charset>`, эвристика), сквозной `importFromUrl` с `MockClient` на реальных CP1251-байтах `russianfood.com` (`isImported == true`), целевые HTML-парсеры (`RussianFood.com`, `Allrecipes.com`, `Eda.ru`, `BBC Good Food`), `ShareIntentService.extractFirstUrl`; **Widget Flows**: `OnboardingScreen` (все 3 шага: переключение языка/темы, выбор Google Диска, стиль готовки + отдельная проверка кнопки «Пропустить / Skip» на `390×844` без overflow), `DiscoverScreen` (18+ курируемых техкарт, фильтрация чипами коллекций, 1-тап «В мою книгу / Save to My Recipes» → бейдж «В вашей книге / Saved» в RU и EN), `SettingsScreen` (3-слойный интерфейс `ОСНОВНЫЕ` / `РАСШИРЕННЫЕ` / `О ПРИЛОЖЕНИИ` + разблокировка скрытого раздела `ДЛЯ РАЗРАБОТЧИКОВ` за 7 тапов с раскрытием `com.chefbook.chef_recipe_box` и точного SHA-1), `ShoppingListScreen` (`Dismissible` свайп-удаление + кнопка «Отменить / Undo» с полным восстановлением позиции), `RecipeDetailScreen` (режим готовки с пилюлей «Экран не гаснет»). |
| `test/widget_flows_test.dart` | 9 | PASS | Новый 5-вкладочный интерфейс (`Рецепты \| Обзор \| Покупки \| Заметки \| Календарь` / `Recipes \| Discover \| Shopping \| Notes \| Calendar`) в **RU** и **EN** на **мобильном `390×844`** и **десктопе `1280×800`** с **0 overflow**; обновлённый экран **`SyncScreen` («Облако и бэкап / Cloud & Backup»)**: 0 технического жаргона (`SHA-1`, `OAuth`, `LWW`) на основном экране в RU и EN, чистые радио-карточки выбора хранилища с переключением `На этом устройстве ↔ Google Диск`, кнопки `.chefbook`-бэкапа и карточка проверки обновлений (`ChefBook v1.2.0`); стартовые рецепты, плюрализация, поиск, смена темы/языка, пересчёт техкарты, переход в ЗАГОТОВКУ, таймер и создание рецепта. |
| `test/v1_1_features_test.dart` | 9 | PASS | `UpdateService`, `UpdateDialog` (RU/EN `390×844`), изоляция `TimerProvider` от `AppProvider`, мемоизация и инвалидация кэшей КБЖУ и каталога. |
| `test/nutrition_service_test.dart` | 13 | PASS | Конвертация единиц, база 182+ продуктов, расчёт КБЖУ, рекурсивные заготовки и защита от циклов (`A → B → A`, `A → A`). |
| `test/recipe_importer_test.dart` | 9 | PASS | ISO-8601, парсинг строк, таймеры, Tier 1 JSON-LD / HTML, Tier 2 Gemini/OpenAI фолбэк и перевод, локальный импорт текста. |
| `test/sync_and_domain_test.dart` | 9 | PASS | JSON round-trip `ChefBookBackupPayload`, LWW-слияние + tombstones, `TimerService`, `AppProvider` (масштабирование, покупки, календарь, заметки). |
| `test/widget_test.dart` | 1 | PASS | Базовый smoke-тест запуска `ChefBookApp`. |
| **Итого (`v1.2.0+3`)** | **66** | **100% PASS** | **0 падений, 0 предупреждений анализатора, 0 layout overflow** |

### 2. R8-оптимизированные подписанные релизные артефакты (`v1.2.0 build 3`)

В `android/app/build.gradle.kts` включены `isMinifyEnabled = true`, `isShrinkResources = true` и правила ProGuard/R8 (`android/app/proguard-rules.pro`).

| Артефакт | Команда сборки | Статус | Путь к файлу | Точный размер | Сравнение с `v1.1.0` (`61,886,653` байт / `61.9 MB`) |
| --- | --- | :---: | --- | --- | --- |
| **Android Signed APK (`arm64-v8a`, рекомендуемый)** | `flutter build apk --release --split-per-abi` | **SUCCESS** | `/home/antigravity/chef_recipe_box/build/app/outputs/flutter-apk/ChefBook-v1.2.0-arm64.apk` | **`22,560,925` байт** (`22.6 MB` / `21.5 MiB`) | **−39.3 MB (−63.5%)** благодаря R8 + split-per-abi |
| **Android Signed APK (`armeabi-v7a`)** | `flutter build apk --release --split-per-abi` | **SUCCESS** | `/home/antigravity/chef_recipe_box/build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk` | **`20,639,641` байт** (`20.6 MB` / `19.7 MiB`) | **−41.2 MB (−66.6%)** |
| **Android Signed APK (Universal, 3 ABI)** | `flutter build apk --release` | **SUCCESS** | `/home/antigravity/chef_recipe_box/build/app/outputs/flutter-apk/ChefBook-v1.2.0-universal.apk` | **`62,840,027` байт** (`62.8 MB` / `59.9 MiB`) | `+0.95 MB` (включает все 3 ABI `arm64-v8a` + `armeabi-v7a` + `x86_64` и новые функции v1.2.0 с R8) |
| **Web Release (PWA)** | `flutter build web --release` | **SUCCESS** | `/home/antigravity/chef_recipe_box/build/web/` | **`44 MB`** (`main.dart.js`: `4,748,723` байт) | Wasm dry run: **OK**, tree-shake иконок: Material **−98.6%**, Cupertino **−99.7%** |

### 3. Верификация цифровой подписи обоих релизных APK (`apksigner verify --print-certs -v`)

Оба файла (`ChefBook-v1.2.0-arm64.apk` и `ChefBook-v1.2.0-universal.apk`) успешно прошли проверку через `/opt/android-sdk/build-tools/36.0.0/apksigner verify --print-certs -v`:

- **Результат проверки:** `Verifies` (для обоих APK)
- **Схема подписи:** `Verified using v2 scheme (APK Signature Scheme v2): true`
- **Подписант:** `CN=ChefBook, OU=Kitchen, O=ChefBook, L=World, ST=NA, C=US` (`RSA 2048-bit`)
- **SHA-1 (точное совпадение 1-в-1):** `02:02:A4:44:75:9A:08:F2:F5:44:BB:FC:FD:BC:B8:EB:17:7A:5D:A3`
- **SHA-256:** `D8:6A:3D:9F:CD:D3:81:A5:D8:10:43:87:64:47:BD:86:79:EC:27:4C:C6:BE:9D:8E:67:34:D8:FA:16:06:23:07`

