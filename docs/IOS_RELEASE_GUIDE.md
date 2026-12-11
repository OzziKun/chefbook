# ChefBook — iOS / iPhone Build & Release Guide (RU / EN)

> **Bundle ID:** `com.chefbook.chefRecipeBox` (или настройте свой `com.chefbook.chef_recipe_box` в Xcode Signing & Capabilities)  
> **App Version:** `1.1.0 (build 2)`  
> **Supported iOS:** iOS 13.0+ (iPhone & iPad)

---

## 🇷🇺 Русская инструкция: сборка и установка на iPhone

Проект ChefBook уже полностью подготовлен для iOS:
- Создан нативный каркас `ios/` с иконками AppIcon (все разрешения включая `1024x1024` без альфа-канала).
- В `ios/Runner/Info.plist` добавлены `CFBundleDisplayName = ChefBook`, разрешения `NSCameraUsageDescription` и `NSPhotoLibraryUsageDescription`, `ITSAppUsesNonExemptEncryption = false`, а также `LSApplicationQueriesSchemes` (`https`, `http`, `googledrive`).
- В коде отсутствуют зависимости от `dart:io` и Android-специфичных вызовов. Файловая синхронизация через приложение «Файлы» (iCloud / Google Диск) работает на iOS сразу из коробки.

### Вариант 1: Сборка на macOS через Xcode (для личного iPhone или TestFlight)

1. **Требования:** Mac с установленными Xcode 15+, CocoaPods (`brew install cocoapods`) и Flutter SDK (`>= 3.50.0`).
2. **Подготовка зависимостей:**
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   ```
3. **Настройка подписи в Xcode:**
   - Откройте `ios/Runner.xcworkspace` в Xcode.
   - Выберите таргет **Runner → Signing & Capabilities**.
   - Включите **Automatically manage signing**, выберите свой **Team** (бесплатный Apple ID подходит для личной установки на 7 дней, платный Apple Developer Program — для TestFlight и App Store).
   - Убедитесь, что **Bundle Identifier** уникален (например, `com.chefbook.chefRecipeBox`).
4. **Запуск на подключённом iPhone:**
   ```bash
   flutter run --release -d <device_id>
   ```
5. **Публикация в TestFlight / App Store:**
   ```bash
   flutter build ipa --release
   ```
   Загрузите полученный `build/ios/ipa/chef_recipe_box.ipa` через **Apple Transporter** или Xcode **Product → Archive → Distribute App → TestFlight & App Store**.

### Вариант 2: Облачная сборка без Mac (Codemagic / GitHub Actions)

Если у вас нет Mac под рукой:
1. **Codemagic** (бесплатный тариф для Flutter iOS сборок):
   - Подключите ваш Git-репозиторий на [codemagic.io](https://codemagic.io).
   - Выберите **Flutter Workflow → iOS**, подключите Apple Developer API Key (App Store Connect) для автоматической подписи и загрузки в TestFlight.
   - Команда сборки: `flutter build ipa --release --export-options-plist=/Users/builder/export_options.plist`.
2. **GitHub Actions (`macos-latest`):**
   - Используйте `subosito/flutter-action@v2` + `xcodebuild` / `flutter build ipa` с сертификатом `.p12` и `.mobileprovision` из GitHub Secrets.

### Опционально: Прямой Google Sign-In OAuth на iOS
1. В Google Cloud Console создайте **OAuth 2.0 Client ID (iOS)** с вашим iOS Bundle ID.
2. Скачайте `GoogleService-Info.plist` и добавьте его в `ios/Runner/` через Xcode.
3. Раскомментируйте блок `CFBundleURLTypes` в `ios/Runner/Info.plist` и подставьте ваш `REVERSED_CLIENT_ID`.

> **Совет:** Даже без настройки OAuth вы можете синхронизировать базу между Android, iPhone и Web через вкладку **«Синхрон» → «Сохранить базу в Google Диск / Файлы»** (выбрав Google Drive или iCloud в стандартном окне iOS Files!).

---

## 🇬🇧 English Guide: Building & Deploying to iPhone

ChefBook is fully iOS-ready out of the box:
- Native `ios/` scaffold with complete `AppIcon.appiconset` (all sizes including 1024x1024 RGB PNG).
- `ios/Runner/Info.plist` configured with `CFBundleDisplayName = ChefBook`, camera & photo library permission strings, `ITSAppUsesNonExemptEncryption = false`, and `LSApplicationQueriesSchemes`.
- Zero `dart:io` or Android-only crashes. Native iOS Files / Google Drive JSON backup & LWW merge work immediately without OAuth setup.

### Option 1: Build Locally with Xcode (macOS)

1. Install Xcode 15+, CocoaPods, and Flutter (`>= 3.50.0`).
2. Fetch dependencies & pods:
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   ```
3. Open `ios/Runner.xcworkspace` in Xcode → **Runner → Signing & Capabilities** → enable **Automatically manage signing** and select your Apple Developer Team.
4. Build and install on iPhone or export for TestFlight:
   ```bash
   flutter run --release
   # or build IPA for TestFlight / App Store:
   flutter build ipa --release
   ```

### Option 2: Cloud Build Without a Mac (Codemagic / GitHub Actions)

- **Codemagic:** Connect the repository at [codemagic.io](https://codemagic.io), configure your App Store Connect API Key for automatic code signing, and deploy straight to TestFlight.
- **GitHub Actions:** Run `flutter build ipa --release` on `macos-latest` using your Apple signing certificate and provisioning profile stored in repository secrets.

### Optional: Native Google Drive OAuth on iOS
1. Create an **iOS OAuth 2.0 Client ID** in Google Cloud Console using your iOS Bundle ID.
2. Place `GoogleService-Info.plist` in `ios/Runner/` (via Xcode).
3. Uncomment `CFBundleURLTypes` in `ios/Runner/Info.plist` and replace `YOUR-IOS-CLIENT-ID` with your `REVERSED_CLIENT_ID`.
