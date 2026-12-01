import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/app.dart';
import 'package:meal_manager/core/api_client.dart';

void main() {
  testWidgets(
      "Démarre sur l'écran de connexion quand aucune session n'est stockée",
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final services =
        ApiServices(ApiClient(baseUrl: 'http://localhost:8000/api/v1'));

    await tester.pumpWidget(MealManagerApp(services: services));

    // Laisse `AuthProvider.bootstrap()` se résoudre (pas de token stocké :
    // il n'y a aucun appel réseau à attendre) sans dépendre de pumpAndSettle,
    // qui échouerait sur l'indicateur de chargement indéterminé du splash.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Cantine'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
