import 'package:chef_recipe_box/main.dart';
import 'package:chef_recipe_box/models/app_settings.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/screens/recipe_detail_screen.dart';
import 'package:chef_recipe_box/screens/recipe_editor_screen.dart';
import 'package:chef_recipe_box/services/update_service.dart';
import 'package:chef_recipe_box/utils/formatters.dart';
import 'package:chef_recipe_box/widgets/active_timer_bar.dart';
import 'package:chef_recipe_box/widgets/macro_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<({AppProvider app, TimerProvider timers})> _pumpChefBook(
  WidgetTester tester, {
  Size surfaceSize = const Size(390, 844),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  SharedPreferences.setMockInitialValues({});
  final mockUpdateClient = MockClient(
    (_) async => http.Response('{"version":"1.2.0","buildNumber":3}', 200),
  );
  final provider = AppProvider(
    updateService: UpdateService(client: mockUpdateClient),
  );
  final timerProvider = TimerProvider(
    timerService: provider.timerService,
    storage: provider.storage,
  );
  await provider.initialize(systemLanguageCode: 'ru');
  await provider.completeOnboarding(cookingMode: AppSettings.cookingModePro);
  await timerProvider.initialize();
  addTearDown(() {
    timerProvider.dispose();
    provider.dispose();
  });

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppProvider>.value(value: provider),
        ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
      ],
      child: const ChefBookApp(),
    ),
  );
  await tester.pumpAndSettle();
  return (app: provider, timers: timerProvider);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  });

  group('ChefBook Widget Flows', () {
    testWidgets(
      'renders seeded recipes, Russian pluralization, category, favorites & debounced search filters',
      (tester) async {
        final ctx = await _pumpChefBook(tester, surfaceSize: const Size(390, 844));
        await ctx.app.setHomeFeedMode(HomeFeedMode.allActive);
        await tester.pumpAndSettle();

        expect(ChefFormatters.recipesCount(1), '1 рецепт');
        expect(ChefFormatters.recipesCount(2), '2 рецепта');
        expect(ChefFormatters.recipesCount(5), '5 рецептов');
        expect(ChefFormatters.recipesCount(11), '11 рецептов');
        expect(ChefFormatters.recipesCount(21), '21 рецепт');
        expect(ChefFormatters.recipesCount(1, localeCode: 'en'), '1 recipe');
        expect(ChefFormatters.recipesCount(8, localeCode: 'en'), '8 recipes');

        expect(find.text('9 рецептов'), findsWidgets);
        expect(find.text('Баклажан мисо — карамелизированный'), findsOneWidget);

        // Filter by category chip ЗАГОТОВКИ -> 3 preps
        await tester.tap(find.widgetWithText(ChoiceChip, 'ЗАГОТОВКИ'));
        await tester.pumpAndSettle();
        expect(find.text('3 рецепта'), findsWidgets);
        expect(find.text('Соус Мисо-глазурь'), findsAtLeastNWidgets(1));

        // Reset category back to Все
        await tester.tap(find.widgetWithText(ChoiceChip, 'Все (9)'));
        await tester.pumpAndSettle();
        expect(find.text('9 рецептов'), findsWidgets);

        // Toggle favorites filter
        await tester.tap(find.byTooltip('Только избранное'));
        await tester.pumpAndSettle();
        expect(find.text('5 рецептов'), findsWidgets);

        // Turn off favorites filter
        await tester.tap(find.byTooltip('Только избранное'));
        await tester.pumpAndSettle();
        expect(find.text('9 рецептов'), findsWidgets);

        // Search filter (wait for 140ms debounce)
        await tester.enterText(find.byType(TextField).first, 'Том Ям');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('1 рецепт'), findsWidgets);
        expect(find.text('Том Ям с тигровыми креветками'), findsOneWidget);

        // Toggle list view & back to grid view
        await tester.tap(find.byTooltip('Вид списком'));
        await tester.pumpAndSettle();
        expect(find.text('Том Ям с тигровыми креветками'), findsOneWidget);
      },
    );

    testWidgets(
      'switches Dark <-> Light theme and RU <-> EN language cleanly via Drawer and NavigationRail',
      (tester) async {
        final ctx = await _pumpChefBook(tester, surfaceSize: const Size(390, 844));
        final provider = ctx.app;
        expect(provider.settings.themeMode, AppThemeMode.dark);
        expect(provider.settings.localeCode, 'ru');

        await tester.tap(find.byTooltip('Меню'));
        await tester.pumpAndSettle();
        expect(find.text('ChefBook'), findsOneWidget);

        await tester.tap(find.byTooltip('Светлая тема'));
        await tester.pumpAndSettle();
        expect(provider.settings.themeMode, AppThemeMode.light);

        // Toggle language RU -> EN inside Drawer
        await tester.tap(find.text('RU'));
        await tester.pumpAndSettle();
        expect(provider.settings.localeCode, 'en');
        expect(find.text('EN'), findsOneWidget);
        expect(find.text('Check for updates'), findsOneWidget);

        // Toggle language back EN -> RU
        await tester.tap(find.text('EN'));
        await tester.pumpAndSettle();
        expect(provider.settings.localeCode, 'ru');

        // Toggle back to Dark
        await tester.tap(find.byTooltip('Тёмная тема'));
        await tester.pumpAndSettle();
        expect(provider.settings.themeMode, AppThemeMode.dark);

        // Close drawer
        Navigator.of(tester.element(find.text('ChefBook'))).pop();
        await tester.pumpAndSettle();

        // Switch to desktop surface -> NavigationRail theme toggle works too
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Светлая тема'));
        await tester.pumpAndSettle();
        expect(provider.settings.themeMode, AppThemeMode.light);
      },
    );

    testWidgets(
      'opens Баклажан мисо, scales portions/weight, navigates to ЗАГОТОВКА, and starts/pauses step timer',
      (tester) async {
        final ctx = await _pumpChefBook(tester, surfaceSize: const Size(390, 844));
        final timers = ctx.timers;

        await tester.tap(find.text('Баклажан мисо — карамелизированный'));
        await tester.pumpAndSettle();
        // Wait for debounced view count save timer
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(RecipeDetailScreen), findsOneWidget);
        expect(find.byType(MacroSummaryCard), findsOneWidget);
        expect(find.text('БЖУ и калорийность'), findsOneWidget);

        await tester.ensureVisible(find.text('460 г'));
        await tester.pumpAndSettle();
        expect(find.text('460 г'), findsOneWidget);
        expect(find.text('110 г'), findsOneWidget);

        final x2Chip = find.widgetWithText(ChoiceChip, '×2');
        await tester.ensureVisible(x2Chip);
        await tester.pumpAndSettle();
        await tester.tap(x2Chip);
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('920 г'));
        await tester.pumpAndSettle();
        expect(find.text('920 г'), findsOneWidget);
        expect(find.text('220 г'), findsOneWidget);

        final prepBadge = find.text('ЗАГОТОВКА').last;
        await tester.ensureVisible(prepBadge);
        await tester.pumpAndSettle();
        await tester.tap(prepBadge);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Соус Мисо-глазурь'), findsAtLeastNWidgets(1));
        expect(find.textContaining('220 г'), findsWidgets);

        await tester.tap(find.byTooltip('Назад'));
        await tester.pumpAndSettle();
        expect(find.text('Баклажан мисо — карамелизированный'), findsOneWidget);

        final timerBtn = find.textContaining('Запустить таймер').first;
        await tester.ensureVisible(timerBtn);
        await tester.pumpAndSettle();
        await tester.tap(timerBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(timers.timers.length, 1);
        expect(timers.timers.first.isRunning, isTrue);
        expect(find.byType(ActiveTimerBar), findsOneWidget);
        expect(find.byTooltip('Пауза'), findsOneWidget);

        await tester.tap(find.byTooltip('Пауза'));
        await tester.pump();
        expect(timers.timers.first.isRunning, isFalse);
        expect(find.byTooltip('Старт'), findsOneWidget);

        timers.removeTimer(timers.timers.first.id);
        await tester.pumpAndSettle();
      },
    );

    testWidgets('creates and saves a new recipe via RecipeEditorScreen', (tester) async {
      final ctx = await _pumpChefBook(tester, surfaceSize: const Size(390, 844));
      final provider = ctx.app;
      expect(provider.recipes.length, 9);

      await tester.tap(find.text('Добавить'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Создать рецепт вручную'));
      await tester.pumpAndSettle();
      expect(find.byType(RecipeEditorScreen), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Название рецепта *'),
        'Ризотто с белыми грибами',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();

      expect(provider.recipes.length, 10);
      // v1.4.0: главный экран показывает только избранное — новый рецепт находим в базе
      expect(
        provider.recipes.any((r) => r.title == 'Ризотто с белыми грибами'),
        isTrue,
      );
    });

    testWidgets('navigates all 5 tabs on mobile 390x844 without overflow errors', (tester) async {
      await _pumpChefBook(tester, surfaceSize: const Size(390, 844));

      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);

      for (final label in ['Обзор', 'Покупки', 'Заметки', 'Календарь', 'Рецепты']) {
        await tester.tap(find.descendant(of: navBar, matching: find.text(label)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'No exception on mobile tab $label');
      }
    });

    testWidgets('navigates all 5 tabs on desktop 1280x800 without overflow errors', (tester) async {
      await _pumpChefBook(tester, surfaceSize: const Size(1280, 800));

      final navRail = find.byType(NavigationRail);
      expect(navRail, findsOneWidget);

      for (final label in ['Обзор', 'Покупки', 'Заметки', 'Календарь', 'Рецепты']) {
        await tester.tap(find.descendant(of: navRail, matching: find.text(label)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'No exception on desktop tab $label');
      }
    });

    testWidgets(
      'toggles RU <-> EN via Drawer & Settings, navigates all 5 EN tabs + RecipeDetailScreen on mobile 390x844 with zero overflow',
      (tester) async {
        final ctx = await _pumpChefBook(tester, surfaceSize: const Size(390, 844));
        final provider = ctx.app;
        expect(provider.settings.localeCode, 'ru');

        // 1. Open Drawer -> Settings -> toggle language RU -> EN via SegmentedButton
        await tester.tap(find.byTooltip('Меню'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Настройки'));
        await tester.pumpAndSettle();

        expect(find.text('English (EN)'), findsOneWidget);
        await tester.tap(find.text('English (EN)'));
        await tester.pumpAndSettle();
        expect(provider.settings.localeCode, 'en');
        expect(find.text('Settings'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Return to HomeShell
        await tester.pageBack();
        await tester.pumpAndSettle();

        // 2. Navigate all 5 tabs in EN on mobile 390x844
        final navBar = find.byType(NavigationBar);
        expect(navBar, findsOneWidget);
        for (final label in ['Discover', 'Shopping', 'Notes', 'Calendar', 'Recipes']) {
          await tester.tap(find.descendant(of: navBar, matching: find.text(label)));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Zero overflow/exceptions on mobile EN tab $label',
          );
        }

        expect(find.text('9 recipes'), findsOneWidget);

        // 3. Open RecipeDetailScreen in EN and verify localized sections + scroll cleanly
        await tester.tap(find.text('Caramelized Miso Eggplant'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(RecipeDetailScreen), findsOneWidget);
        expect(find.text('Macros & Calories'), findsOneWidget);
        expect(find.text('PREP'), findsWidgets);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 4. Navigate back and switch EN -> RU via Drawer
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Menu'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('EN'));
        await tester.pumpAndSettle();
        expect(provider.settings.localeCode, 'ru');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'toggles RU -> EN and navigates all 5 EN tabs + RecipeDetailScreen on desktop 1280x800 with zero overflow',
      (tester) async {
        final ctx = await _pumpChefBook(tester, surfaceSize: const Size(1280, 800));
        final provider = ctx.app;

        // Toggle RU -> EN directly via NavigationRail language pill on desktop
        final navRail = find.byType(NavigationRail);
        expect(navRail, findsOneWidget);
        await tester.tap(find.descendant(of: navRail, matching: find.text('RU')));
        await tester.pumpAndSettle();
        expect(provider.settings.localeCode, 'en');

        // Navigate all 5 EN tabs via NavigationRail
        for (final label in ['Discover', 'Shopping', 'Notes', 'Calendar', 'Recipes']) {
          await tester.tap(find.descendant(of: navRail, matching: find.text(label)));
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Zero overflow/exceptions on desktop EN tab $label',
          );
        }

        // Open RecipeDetailScreen on desktop in EN
        await tester.tap(find.text('Caramelized Miso Eggplant'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(RecipeDetailScreen), findsOneWidget);
        expect(find.text('Macros & Calories'), findsOneWidget);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Cloud & Backup screen opens cleanly from Drawer without technical jargon (SHA-1/OAuth/LWW), toggles storage radio cards, shows .chefbook backup & Update check card in RU & EN',
      (tester) async {
        final ctx = await _pumpChefBook(tester, surfaceSize: const Size(390, 844));
        final provider = ctx.app;

        // Open Cloud & Backup via Drawer storage tile
        await tester.tap(find.byTooltip('Меню'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('На этом устройстве'));
        await tester.pumpAndSettle();

        expect(find.text('Облако и бэкап'), findsOneWidget);
        expect(find.text('На этом устройстве'), findsWidgets);
        expect(find.text('Google Диск'), findsOneWidget);
        expect(find.text('Apple iCloud'), findsOneWidget);
        expect(find.text('Сохранить копию в Google Диск / Файлы'), findsWidgets);
        expect(find.text('Загрузить и объединить из файла'), findsOneWidget);
        expect(find.text('Отправить копию книги'), findsOneWidget);
        expect(find.textContaining('.chefbook'), findsWidgets);

        // Zero technical jargon on main Cloud & Backup screen (RU)
        expect(find.textContaining('SHA-1'), findsNothing);
        expect(find.textContaining('OAuth'), findsNothing);
        expect(find.textContaining('LWW'), findsNothing);

        // Toggle storage radio card: Local -> Google Drive -> Local
        expect(provider.settings.storagePreference, AppSettings.storageLocal);
        await tester.tap(find.text('Google Диск'));
        await tester.pumpAndSettle();
        expect(provider.settings.storagePreference, AppSettings.storageGoogleDrive);
        expect(find.text('Войти через Google'), findsOneWidget);

        await tester.tap(find.text('На этом устройстве').last);
        await tester.pumpAndSettle();
        expect(provider.settings.storagePreference, AppSettings.storageLocal);

        // Scroll to Update check card and verify it renders cleanly
        await tester.scrollUntilVisible(
          find.text('Проверить обновления'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Проверить обновления'), findsOneWidget);
        expect(find.text('ChefBook v2.0.0'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch locale to EN while on SyncScreen and verify zero jargon & zero overflow
        await provider.setLocaleCode('en');
        await tester.pumpAndSettle();

        expect(find.text('Cloud & Backup'), findsOneWidget);
        expect(find.text('Check for updates'), findsOneWidget);
        expect(find.textContaining('SHA-1'), findsNothing);
        expect(find.textContaining('OAuth'), findsNothing);
        expect(find.textContaining('LWW'), findsNothing);

        await tester.scrollUntilVisible(
          find.text('Save backup to Google Drive / Files').first,
          -250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Save backup to Google Drive / Files'), findsWidgets);
        expect(find.text('Load & merge from file'), findsOneWidget);
        expect(find.textContaining('.chefbook'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

