import 'dart:convert';

import 'package:chef_recipe_box/l10n/app_strings.dart';
import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/models/app_update_info.dart';
import 'package:chef_recipe_box/models/ingredient.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/services/update_service.dart';
import 'package:chef_recipe_box/theme/chef_theme.dart';
import 'package:chef_recipe_box/widgets/update_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('UpdateService — manifest check, semver & error handling', () {
    test(
      'detects newer buildNumber (3 > 2) and parses localized release notes & APK size',
      () async {
        final manifest = {
          'version': '1.1.0',
          'buildNumber': 3,
          'releaseNotes': {
            'ru': 'Ускорена работа на Android и добавлен английский язык.',
            'en': 'Faster Android performance and full English localization.',
          },
          'apkFileName': 'chefbook-v1.1.0-b3.apk',
          'apkFileId': 'abc123fileId',
          'apkSizeBytes': 26214400, // 25.0 MB
          'publishedAt': '2026-12-15T10:00:00Z',
        };

        final client = MockClient(
          (_) async => http.Response(
            jsonEncode(manifest),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        );
        final service = UpdateService(
          client: client,
          currentVersion: '1.1.0',
          currentBuildNumber: 2,
        );

        final result = await service.checkForUpdate(isWebOverride: false);
        expect(result.hasUpdate, isTrue);
        expect(result.isUpToDate, isFalse);
        expect(result.update!.version, '1.1.0');
        expect(result.update!.buildNumber, 3);
        expect(result.update!.formattedApkSize, '25.0 MB');
        expect(
          result.update!.downloadUrl,
          'https://drive.google.com/uc?export=download&id=abc123fileId',
        );
        expect(result.update!.releaseNotesFor('ru'), contains('Android'));
        expect(result.update!.releaseNotesFor('en'), contains('English'));
      },
    );

    test(
      'reports up-to-date when buildNumber (2 == 2) and semver match current version',
      () async {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({'version': '1.1.0', 'buildNumber': 2}),
            200,
          ),
        );
        final service = UpdateService(
          client: client,
          currentVersion: '1.1.0',
          currentBuildNumber: 2,
        );

        final result = await service.checkForUpdate(isWebOverride: false);
        expect(result.hasUpdate, isFalse);
        expect(result.isUpToDate, isTrue);
        expect(result.errorMessage, isNull);
      },
    );

    test(
      'detects higher semver (1.2.0 vs 1.1.0) even when buildNumber is equal (2 == 2)',
      () async {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'version': '1.2.0',
              'buildNumber': 2,
              'releaseNotes': {
                'ru': 'Новая версия 1.2.0',
                'en': 'New release 1.2.0',
              },
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        );
        final service = UpdateService(
          client: client,
          currentVersion: '1.1.0',
          currentBuildNumber: 2,
        );

        final result = await service.checkForUpdate(isWebOverride: false);
        expect(result.hasUpdate, isTrue);
        expect(result.isUpToDate, isFalse);
        expect(result.update!.version, '1.2.0');
        expect(result.update!.buildNumber, 2);

        // Direct semver comparison sanity checks
        expect(UpdateService.compareSemver('1.2.0', '1.1.0'), greaterThan(0));
        expect(UpdateService.compareSemver('1.1.1', '1.1.0'), greaterThan(0));
        expect(UpdateService.compareSemver('2.0.0', '1.9.9'), greaterThan(0));
        expect(UpdateService.compareSemver('1.1.0', '1.1.0'), 0);
        expect(UpdateService.compareSemver('1.0.9', '1.1.0'), lessThan(0));
        expect(UpdateService.compareSemver('1.1.0+2', '1.1.0'), 0);
      },
    );

    test(
      'handles malformed JSON, HTML, empty payloads, and HTTP errors gracefully',
      () async {
        final badPayloads = <Future<http.Response> Function(http.Request)>[
          (_) async => http.Response('<html>Drive scan error</html>', 200),
          (_) async => http.Response('{broken_json: true', 200),
          (_) async => http.Response('[1, 2, 3]', 200),
          (_) async => http.Response('{}', 200),
          (_) async => http.Response('', 200),
          (_) async => http.Response('Internal Server Error', 500),
          (_) async => throw Exception('No network connection'),
        ];

        for (final handler in badPayloads) {
          final service = UpdateService(client: MockClient(handler));
          final result = await service.checkForUpdate(isWebOverride: false);
          expect(result.hasUpdate, isFalse);
          expect(result.isUpToDate, isFalse);
          expect(result.errorMessage, isNotNull);
        }
      },
    );
  });

  group('UpdateDialog — RU & EN widget rendering', () {
    const sampleUpdate = AppUpdateInfo(
      version: '1.3.0',
      buildNumber: 4,
      releaseNotesRu: '• Быстрый импорт рецептов\n• Исправлен расчёт БЖУ',
      releaseNotesEn: '• Faster recipe import\n• Improved macro calculation',
      apkFileName: 'chefbook-v1.3.0.apk',
      apkFileId: 'testFile123',
      downloadUrl: 'https://drive.google.com/uc?export=download&id=testFile123',
      driveFolderUrl: UpdateService.defaultDriveFolderUrl,
      apkSizeBytes: 27262976, // 26.0 MB
    );

    Future<void> pumpDialogForLocale(
      WidgetTester tester,
      String localeCode,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      SharedPreferences.setMockInitialValues({});
      final app = AppProvider();
      await app.initialize(systemLanguageCode: 'ru');
      await app.setLocaleCode(localeCode);
      addTearDown(app.dispose);

      await tester.pumpWidget(
        ChangeNotifierProvider<AppProvider>.value(
          value: app,
          child: MaterialApp(
            theme: ChefTheme.dark(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => UpdateDialog.show(context, sampleUpdate),
                    child: const Text('OpenUpdate'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('OpenUpdate'));
      await tester.pumpAndSettle();
    }

    testWidgets('renders UpdateDialog cleanly in Russian (RU) without overflow', (
      tester,
    ) async {
      await pumpDialogForLocale(tester, 'ru');

      expect(find.byType(UpdateDialog), findsOneWidget);
      expect(find.text('Доступно обновление ChefBook'), findsOneWidget);
      expect(
        find.text('v${UpdateService.currentVersion} → v1.3.0 (build 4)'),
        findsOneWidget,
      );
      expect(find.text('chefbook-v1.3.0.apk · 26.0 MB'), findsOneWidget);
      expect(find.text('Что нового:'), findsOneWidget);
      expect(find.textContaining('Быстрый импорт рецептов'), findsOneWidget);
      expect(find.text('Скачать и установить'), findsOneWidget);
      expect(find.text('Открыть папку ChefBook на Диске'), findsOneWidget);
      expect(find.text('Позже'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Позже'));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateDialog), findsNothing);
    });

    testWidgets('renders UpdateDialog cleanly in English (EN) without overflow', (
      tester,
    ) async {
      await pumpDialogForLocale(tester, 'en');

      expect(find.byType(UpdateDialog), findsOneWidget);
      expect(find.text('ChefBook Update Available'), findsOneWidget);
      expect(
        find.text('v${UpdateService.currentVersion} → v1.3.0 (build 4)'),
        findsOneWidget,
      );
      expect(find.text('chefbook-v1.3.0.apk · 26.0 MB'), findsOneWidget);
      expect(find.text("What's new:"), findsOneWidget);
      expect(find.textContaining('Faster recipe import'), findsOneWidget);
      expect(find.text('Download & Install'), findsOneWidget);
      expect(find.text('Open ChefBook folder on Drive'), findsOneWidget);
      expect(find.text('Later'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(UpdateDialog), findsNothing);
    });
  });

  group('Performance & Bilingual Localization (v1.1.0)', () {
    test(
      'TimerProvider 1-second ticks & timer actions do NOT trigger AppProvider.notifyListeners()',
      () async {
        SharedPreferences.setMockInitialValues({});
        final app = AppProvider();
        final timers = TimerProvider(
          timerService: app.timerService,
          storage: app.storage,
        );
        await app.initialize(systemLanguageCode: 'ru');
        await timers.initialize();

        var appNotifications = 0;
        var timerNotifications = 0;
        app.addListener(() => appNotifications++);
        timers.addListener(() => timerNotifications++);

        final created = timers.startTimer(label: 'Sear', durationSeconds: 5);
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        timers.toggleTimerPause(created.id);
        timers.addTimerSeconds(created.id, 60);
        timers.toggleTimerPause(created.id);
        await Future<void>.delayed(Duration.zero);

        expect(timerNotifications, greaterThanOrEqualTo(5));
        expect(appNotifications, 0);

        timers.removeTimer(created.id);
        expect(appNotifications, 0);

        timers.dispose();
        app.dispose();
      },
    );

    test(
      'AppProvider.getRecipeNutrition returns cached instance until recipes mutate',
      () async {
        SharedPreferences.setMockInitialValues({});
        final app = AppProvider();
        await app.initialize(systemLanguageCode: 'ru');

        final eggplant = app.getRecipeById('recipe_miso_eggplant')!;
        final n1 = app.getRecipeNutrition(eggplant);
        final n2 = app.getRecipeNutrition(eggplant);
        expect(identical(n1, n2), isTrue);

        // Non-ingredient mutation (favorite) should keep nutrition cache intact
        await app.toggleFavorite(eggplant.id);
        final eggplantFav = app.getRecipeById('recipe_miso_eggplant')!;
        final nAfterFav = app.getRecipeNutrition(eggplantFav);
        expect(identical(n1, nAfterFav), isTrue);

        // Direct recipe mutation must invalidate nutrition cache and recalculate
        final heavierEggplant = eggplantFav.copyWith(
          ingredients: [
            ...eggplantFav.ingredients,
            const Ingredient(
              id: 'extra_olive_oil',
              name: 'Оливковое масло',
              amount: 50,
              unit: 'г',
            ),
          ],
        );
        await app.saveRecipe(heavierEggplant);
        final savedEggplant = app.getRecipeById('recipe_miso_eggplant')!;
        final nAfterEdit = app.getRecipeNutrition(savedEggplant);
        expect(identical(n1, nAfterEdit), isFalse);
        expect(
          nAfterEdit.total.calories,
          greaterThan(n1.total.calories + 350),
        );
        // Subsequent call on mutated recipe returns the newly cached instance
        expect(identical(nAfterEdit, app.getRecipeNutrition(savedEggplant)), isTrue);

        // Sub-recipe (prep) mutation must also invalidate parent recipe nutrition cache
        final misoGlaze = app.getRecipeById('prep_miso_glaze')!;
        await app.saveRecipe(
          misoGlaze.copyWith(
            ingredients: [
              ...misoGlaze.ingredients,
              const Ingredient(
                id: 'extra_sesame_oil',
                name: 'Кунжутное масло',
                amount: 100,
                unit: 'г',
              ),
            ],
          ),
        );
        final nAfterPrepEdit = app.getRecipeNutrition(savedEggplant);
        expect(identical(nAfterEdit, nAfterPrepEdit), isFalse);
        expect(
          nAfterPrepEdit.total.calories,
          greaterThan(nAfterEdit.total.calories),
        );

        app.dispose();
      },
    );

    test(
      'AppProvider memoizes filteredRecipes and persists localeCode & AppSettings',
      () async {
        SharedPreferences.setMockInitialValues({});
        final app = AppProvider();
        await app.initialize(systemLanguageCode: 'ru');

        final f1 = app.filteredRecipes;
        final f2 = app.filteredRecipes;
        expect(identical(f1, f2), isTrue);

        app.setSearchQuery('Том Ям');
        final f3 = app.filteredRecipes;
        expect(identical(f1, f3), isFalse);
        expect(f3.length, 1);

        await app.toggleLocaleQuick();
        expect(app.settings.localeCode, 'en');
        expect(AppStrings.forCode('en').categoryName('cat_prep', 'ЗАГОТОВКИ'), 'PREPS');
        expect(AppStrings.forCode('ru').categoryName('cat_prep', 'ЗАГОТОВКИ'), 'ЗАГОТОВКИ');

        // Verify AppSettings JSON round-trip preserves v1.1.0 fields
        final json = app.settings.toJson();
        final restored = AppSettings.fromJson(json);
        expect(restored.localeCode, 'en');
        expect(restored.googleDriveFolderName, 'ChefBook');
        expect(restored.autoCheckUpdates, isTrue);

        app.dispose();
      },
    );
  });
}
