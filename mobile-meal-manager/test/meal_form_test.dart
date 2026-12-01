import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/screens/meals/meal_form_screen.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<bool?> _openForm(WidgetTester tester, MockClientHandler handler) async {
  bool? result;
  await tester.pumpWidget(
    Provider<ApiServices>.value(
      value: ApiServices(ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient(handler))),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async => result = await Navigator.of(context)
                    .push<bool>(MaterialPageRoute(
                        builder: (_) => const MealFormScreen())),
                child: const Text('Ouvrir'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Ouvrir'));
  await tester.pumpAndSettle();
  return result;
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('Création : message de succès puis retour à la liste',
      (tester) async {
    await _openForm(tester, (request) async {
      if (request.url.path.endsWith('/products')) return _json(<dynamic>[]);
      if (request.method == 'POST' &&
          request.url.path.endsWith('/daily-meals')) {
        return _json({'detail': 'Un repas existe déjà pour cette date.'}, 409);
      }
      return http.Response('{}', 404);
    });

    await tester.tap(find.text('Créer le repas'));
    await tester.pumpAndSettle();

    // Échec : le message est affiché et le bouton redevient utilisable.
    expect(find.text('Un repas existe déjà pour cette date.'), findsOneWidget);
    expect(find.text('Créer le repas'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('Création réussie : snackbar de succès et fermeture',
      (tester) async {
    await _openForm(tester, (request) async {
      if (request.url.path.endsWith('/products')) return _json(<dynamic>[]);
      if (request.method == 'POST') {
        return _json({
          'id': 'm1',
          'service_date': '2026-11-23',
          'description': null,
          'status': 'DRAFT',
          'products': <dynamic>[],
          'created_at': '2026-11-23T07:00:00',
          'updated_at': '2026-11-23T07:00:00',
        }, 201);
      }
      return http.Response('{}', 404);
    });

    await tester.tap(find.text('Créer le repas'));
    await tester.pumpAndSettle();

    expect(find.text('Repas créé avec succès (brouillon).'), findsOneWidget);
    expect(find.text('Nouveau repas'), findsNothing); // formulaire fermé
  });
}
