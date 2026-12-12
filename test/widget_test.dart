import 'package:chef_recipe_box/main.dart';
import 'package:chef_recipe_box/providers/app_provider.dart';
import 'package:chef_recipe_box/providers/timer_provider.dart';
import 'package:chef_recipe_box/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ChefBook launches and renders seeded recipes', (tester) async {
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
    await provider.completeOnboarding();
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

    expect(find.text('Рецепты'), findsWidgets);
    expect(find.text('9 рецептов'), findsOneWidget);
  });
}
