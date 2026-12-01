import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/screens/avocado/avocado_screen.dart';

Map<String, dynamic> _order(String id, String name, String status,
        {String createdAt = '2026-11-23T08:00:00'}) =>
    {
      'id': id,
      'user_id': 'u$id',
      'user_email': '$id@exemple.com',
      'user_name': name,
      'order_type': 'AVOCADO',
      'status': status,
      'service_date': '2026-11-23',
      'items': [
        {
          'id': 'i$id',
          'product_id': 'p1',
          'product_name': 'Avocat',
          'quantity': 2,
          'unit_price': 800,
        }
      ],
      'total_amount': 1600,
      'note': null,
      'confirmed_at': null,
      'completed_at': null,
      'received_at': null,
      'cancelled_at': null,
      'created_at': createdAt,
      'updated_at': createdAt,
    };

Map<String, dynamic> _consumption(String productName, String category) => {
      'id': 'c-$productName',
      'employee': {
        'id': 'e1',
        'first_name': 'Alice',
        'last_name': 'Attente',
        'employee_code': 'EMP-9',
        'department': null,
        'phone': null,
        'email': null,
        'is_active': true,
      },
      'product': {
        'id': 'p-$productName',
        'name': productName,
        'description': null,
        'price': 800,
        'budget_category': category,
        'is_available': true,
        'category': {'id': 'cat1', 'name': 'Fruits'},
      },
      'label': productName,
      'budget_category': category,
      'amount': 800,
      'consumed_on': '2026-11-23',
      'identified_by_fingerprint': false,
      'recorded_by_email': 'manager@exemple.com',
      'created_at': '2026-11-23T08:00:00',
    };

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets(
      'Écran des avocats : onglets, filtre par statut, groupe « Reçues », produits consommés',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/orders') {
        // Le type demandé doit être « avocat ».
        expect(request.url.queryParameters['order_type'], 'AVOCADO');
        return _json([
          _order('1', 'Alice Attente', 'PENDING'),
          _order('2', 'Bruno Reçu', 'RECEIVED'),
          _order('3', 'Chloé Annulée', 'CANCELLED'),
        ]);
      }
      if (request.url.path == '/api/v1/consumptions') {
        return _json([
          _consumption('Avocat', 'AVOCADO'),
          _consumption('Café', 'BREAKFAST'), // d'une autre ligne : ignoré
        ]);
      }
      return http.Response('{}', 404);
    });

    await tester.pumpWidget(
      Provider<ApiServices>.value(
        value: ApiServices(
          ApiClient(baseUrl: 'http://test.local/api/v1', httpClient: client),
        ),
        child: const MaterialApp(home: AvocadoScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Deux sous-onglets, plus de cartes de statistiques.
    expect(find.text('Commandes'), findsOneWidget);
    expect(find.text('Produits consommés'), findsOneWidget);
    expect(find.text('Quantité nécessaire'), findsNothing);

    // Toutes les commandes, avec nom, produit × quantité et groupe « Reçues ».
    expect(find.text('Alice Attente'), findsOneWidget);
    expect(find.text('Bruno Reçu'), findsOneWidget);
    expect(find.text('2 × Avocat'), findsNWidgets(3));
    expect(find.text('Reçues (1)'), findsOneWidget);

    // Filtre par statut.
    // La rangée de filtres défile : amener « Reçues » à l'écran avant de toucher.
    await tester.ensureVisible(find.text('Reçues').first);
    await tester.pump();
    await tester.tap(find.text('Reçues').first);
    await tester.pump();
    expect(find.text('Bruno Reçu'), findsOneWidget);
    expect(find.text('Alice Attente'), findsNothing);

    // Produits consommés : seulement la ligne « avocat ».
    await tester.tap(find.text('Produits consommés'));
    await tester.pumpAndSettle();
    expect(find.text('Avocat'), findsOneWidget);
    expect(find.text('Café'), findsNothing);
  });
}
