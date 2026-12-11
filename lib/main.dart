import 'dart:ui' as ui;

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'providers/app_provider.dart';
import 'providers/timer_provider.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'theme/chef_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeDateFormatting('ru_RU');
    await initializeDateFormatting('en_US');
  } catch (_) {}

  final systemLang = ui.PlatformDispatcher.instance.locale.languageCode;
  final queryLang = Uri.base.queryParameters['lang']?.trim().toLowerCase();
  final appProvider = AppProvider();
  final timerProvider = TimerProvider(
    timerService: appProvider.timerService,
    storage: appProvider.storage,
  );
  await Future.wait([
    appProvider.initialize(
      systemLanguageCode: systemLang,
      explicitLocaleOverride:
          (queryLang == 'en' || queryLang == 'ru') ? queryLang : null,
    ),
    timerProvider.initialize(),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppProvider>.value(value: appProvider),
        ChangeNotifierProvider<TimerProvider>.value(value: timerProvider),
      ],
      child: const ChefBookApp(),
    ),
  );
}

class ChefBookApp extends StatelessWidget {
  const ChefBookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Selector<
        AppProvider,
        ({ThemeMode theme, String locale, bool ready, bool onboarded})>(
      selector: (_, p) => (
        theme: p.settings.themeMode.toFlutterThemeMode(),
        locale: p.settings.localeCode,
        ready: p.isReady,
        onboarded: p.settings.hasCompletedOnboarding,
      ),
      builder: (context, state, _) {
        final isEn = state.locale == 'en';
        return MaterialApp(
          title: isEn ? 'ChefBook — Chef Recipe Box' : 'ChefBook — Шеф-книга',
          debugShowCheckedModeBanner: false,
          theme: ChefTheme.light(),
          darkTheme: ChefTheme.dark(),
          themeMode: state.theme,
          locale: isEn ? const Locale('en', 'US') : const Locale('ru', 'RU'),
          supportedLocales: const [
            Locale('ru', 'RU'),
            Locale('en', 'US'),
          ],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: state.onboarded ? const HomeShell() : const OnboardingScreen(),
        );
      },
    );
  }
}
