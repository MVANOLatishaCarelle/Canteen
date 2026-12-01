// Teste le vrai flux de connexion, sur un appareil réel, contre un backend
// réellement démarré (voir backend/README ou `uvicorn app.main:app`).
// Lancer avec, par exemple :
//   flutter test integration_test/app_test.dart -d <device-id> \
//     --dart-define=API_BASE_URL=http://localhost:8000/api/v1
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/app.dart';
import 'package:meal_manager/core/api_client.dart';

const _baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000/api/v1',
);

/// Pumps bornés plutôt que `pumpAndSettle` : un splash ou un spinner de
/// chargement indéterminé ne « se stabilise » jamais tout seul.
Future<void> _settle(WidgetTester tester, {int times = 30}) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _login(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  await tester.tap(find.text('Se connecter'));
  await _settle(tester);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  });

  testWidgets(
      "Connexion Employee ouvre l'accueil Employé, navigue dans tous les onglets",
      (tester) async {
    await initializeDateFormatting('fr_FR');
    final services = ApiServices(ApiClient(baseUrl: _baseUrl));

    await tester.pumpWidget(MealManagerApp(services: services));
    await tester.pump();

    await _login(tester, 'employee@example.com', 'Employee123!');

    expect(find.text('Se connecter'), findsNothing,
        reason: 'toujours sur l\'écran de connexion');
    expect(find.textContaining('Bonjour'), findsOneWidget);
    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Commandes'), findsOneWidget);

    // Les onglets ne construisent leur écran (et ne lancent leurs appels
    // réseau) qu'une fois visités — voir `LazyIndexedStack`. On vérifie ici
    // qu'ils se rendent sans erreur, avec de vraies données : le compte de
    // test `employee@example.com` est aligné par email sur la fiche EMP-001
    // (voir backend/README) pour que `/me/*` (self-service) ait quelque
    // chose à renvoyer.

    // Commandes : sous-onglets Petit-déjeuner (par défaut) / Avocat.
    // 'Avocat' existe aussi comme titre de la tuile d'accueil (déjà
    // montée) : on cible précisément le `Tab` plutôt que n'importe quel
    // texte, sans quoi le tap serait ambigu.
    await tester.tap(find.text('Commandes'));
    await _settle(tester, times: 15);
    expect(find.text('Commander mon petit-déjeuner'), findsOneWidget);
    await tester.tap(find.widgetWithText(Tab, 'Avocat'));
    await _settle(tester, times: 15);
    expect(find.text('Commander mon avocat'), findsOneWidget);

    // Finances : sous-onglets Budget (par défaut) / Déductions.
    await tester.tap(find.text('Finances'));
    await _settle(tester, times: 15);
    expect(find.text('Budget petit-déjeuner'), findsOneWidget);
    expect(find.text('Budget déjeuner'), findsOneWidget);
    expect(find.text('Budget avocat'), findsOneWidget);
    await tester.tap(find.widgetWithText(Tab, 'Déductions'));
    await _settle(tester, times: 15);
    expect(find.text('Déduction prévue'), findsOneWidget);

    // Historique.
    await tester.tap(find.text('Historique'));
    await _settle(tester, times: 15);
    expect(find.text('Montants par jour'), findsOneWidget);

    // Profil (depuis l'icône de l'accueil) : fiche employé EMP-001 via /me/employee.
    await tester.tap(find.byTooltip('Mon profil'));
    await _settle(tester, times: 15);
    expect(find.text('Informations personnelles'), findsOneWidget);
    expect(find.text('EMP-001'), findsWidgets);
    await tester.pageBack();
    await _settle(tester, times: 5);

    // Notifications (activité dérivée, voir EmployeeNotificationsProvider).
    await tester.tap(find.byTooltip('Notifications'));
    await _settle(tester, times: 15);
    expect(find.text('Notifications'), findsOneWidget);
    await tester.pageBack();
    await _settle(tester, times: 5);
  });

  testWidgets('Connexion Meal Manager ouvre le dashboard', (tester) async {
    await initializeDateFormatting('fr_FR');
    final services = ApiServices(ApiClient(baseUrl: _baseUrl));

    await tester.pumpWidget(MealManagerApp(services: services));
    await tester.pump();

    await _login(tester, 'manager@example.com', 'Manager123!');

    expect(find.text('Se connecter'), findsNothing,
        reason: 'toujours sur l\'écran de connexion');
    // 'Employés' apparaît deux fois à l'écran (onglet de la barre de
    // navigation + tuile du dashboard) : on vérifie plutôt des libellés
    // propres à la barre de navigation du Meal Manager.
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Repas'), findsOneWidget);
    expect(find.text('Petit-déj.'), findsOneWidget);
    expect(find.textContaining("Aujourd'hui"), findsWidgets);
  });

  testWidgets('Un compte Employé avec identifiants invalides voit une erreur',
      (tester) async {
    await initializeDateFormatting('fr_FR');
    final services = ApiServices(ApiClient(baseUrl: _baseUrl));

    await tester.pumpWidget(MealManagerApp(services: services));
    await tester.pump();

    await _login(tester, 'employee@example.com', 'wrong-password');

    expect(find.text('Se connecter'), findsOneWidget,
        reason: 'reste sur l\'écran de connexion');
    expect(find.textContaining('incorrect'), findsOneWidget);
  });
}
