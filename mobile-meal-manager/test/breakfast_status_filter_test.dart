import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/models/order.dart';
import 'package:meal_manager/screens/breakfast/breakfast_screen.dart';
import 'package:meal_manager/widgets/day_orders_widgets.dart';

// Horodatages sans fuseau : lus en heure locale, quel que soit le fuseau de
// la machine qui lance les tests.
Map<String, dynamic> _order(
  String id,
  String email,
  String status, {
  String? name,
  String createdAt = '2026-11-23T07:00:00',
  String? confirmedAt,
  String? completedAt,
  String? cancelledAt,
  List<Map<String, dynamic>> items = const [],
}) =>
    {
      'id': id,
      'user_id': 'user-$id',
      'user_email': email,
      'user_name': name,
      'order_type': 'BREAKFAST',
      'status': status,
      'service_date': '2026-11-23',
      'items': items,
      'total_amount': 0,
      'note': null,
      'confirmed_at': confirmedAt,
      'completed_at': completedAt,
      'cancelled_at': cancelledAt,
      'created_at': createdAt,
      'updated_at': createdAt,
    };

Map<String, dynamic> _item(String name, int quantity) => {
      'id': 'i-$name',
      'product_id': 'p-$name',
      'product_name': name,
      'quantity': quantity,
      'unit_price': 500,
    };

Order _parsed(
  String status, {
  required String createdAt,
  String? confirmedAt,
  String? completedAt,
  String? cancelledAt,
}) =>
    Order.fromJson(_order('x', 'x@exemple.com', status,
        createdAt: createdAt,
        confirmedAt: confirmedAt,
        completedAt: completedAt,
        cancelledAt: cancelledAt));

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('Les commandes du petit-déjeuner se filtrent par statut',
      (tester) async {
    // Écran assez haut pour que toute la liste soit construite.
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/api/v1/orders':
          // Comme l'API : de la plus récente à la plus ancienne.
          return _json([
            _order('4', 'tardive@exemple.com', 'PENDING',
                createdAt: '2026-11-23T08:10:00'),
            _order('1', 'attente@exemple.com', 'PENDING',
                name: 'Alice Attente',
                createdAt: '2026-11-23T07:42:00',
                items: [
                  _item('Café', 2),
                  _item('Pain', 1),
                  _item('Jus de mangue', 3),
                  _item('Omelette', 1),
                ]),
            _order('2', 'confirmee@exemple.com', 'CONFIRMED',
                createdAt: '2026-11-23T07:05:00',
                confirmedAt: '2026-11-23T07:20:00'),
            _order('5', 'recue@exemple.com', 'RECEIVED',
                createdAt: '2026-11-23T06:40:00'),
            _order('3', 'annulee@exemple.com', 'CANCELLED',
                createdAt: '2026-11-23T06:58:00',
                cancelledAt: '2026-11-23T07:01:00'),
          ]);
        case '/api/v1/consumptions':
          return _json(<dynamic>[]);
      }
      return http.Response('{}', 404);
    });

    await tester.pumpWidget(
      Provider<ApiServices>.value(
        value: ApiServices(
          ApiClient(baseUrl: 'http://test.local/api/v1', httpClient: client),
        ),
        child: const MaterialApp(home: BreakfastScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // « Toutes » par défaut : toutes les commandes sont visibles, avec leur heure.
    expect(find.text('Alice Attente'), findsOneWidget);
    expect(find.text('confirmee@exemple.com'), findsOneWidget);
    expect(find.text('annulee@exemple.com'), findsOneWidget);
    expect(find.text('Commandée à 07:42'), findsOneWidget);
    expect(find.text('Commandée à 07:05'), findsOneWidget);
    expect(find.text('Commandée à 06:58'), findsOneWidget);

    // Produits et quantités ; au-delà de 2, le reste est replié.
    expect(find.text('2 × Café'), findsOneWidget);
    expect(find.text('1 × Pain'), findsOneWidget);
    expect(find.text('3 × Jus de mangue'), findsNothing);
    expect(find.text('Voir 2 autres produits'), findsOneWidget);

    await tester.tap(find.text('Voir 2 autres produits'));
    await tester.pump();
    expect(find.text('3 × Jus de mangue'), findsOneWidget);
    expect(find.text('1 × Omelette'), findsOneWidget);

    await tester.tap(find.text('Réduire la liste'));
    await tester.pump();
    expect(find.text('3 × Jus de mangue'), findsNothing);

    // Le nom est affiché à la place de l'email.
    expect(find.text('Alice Attente'), findsOneWidget);
    expect(find.text('attente@exemple.com'), findsNothing);

    // Dans un groupe, par ordre d'arrivée : 07:42 avant 08:10.
    expect(
      tester.getTopLeft(find.text('Alice Attente')).dy,
      lessThan(tester.getTopLeft(find.text('tardive@exemple.com')).dy),
    );

    // Les commandes reçues ont leur propre groupe et leur propre filtre.
    expect(find.text('Reçues (1)'), findsOneWidget);
    expect(find.text('recue@exemple.com'), findsOneWidget);

    // Un seul statut.
    await tester.tap(find.text('Confirmées'));
    await tester.pump();

    expect(find.text('confirmee@exemple.com'), findsOneWidget);
    expect(find.text('Alice Attente'), findsNothing);
    expect(find.text('annulee@exemple.com'), findsNothing);

    // Un statut sans commande ce jour-là.
    await tester.tap(find.text('Distribuées'));
    await tester.pump();

    expect(find.text('Aucune commande distribuée ce jour-là.'), findsOneWidget);
    expect(find.text('confirmee@exemple.com'), findsNothing);

    // Retour à toutes les commandes.
    await tester.tap(find.text('Toutes'));
    await tester.pump();

    expect(find.text('Alice Attente'), findsOneWidget);
    expect(find.text('confirmee@exemple.com'), findsOneWidget);
    expect(find.text('annulee@exemple.com'), findsOneWidget);

    // Second sous-onglet : les produits consommés, sur leur propre écran.
    await tester.tap(find.text('Produits consommés').first);
    await tester.pumpAndSettle();

    expect(find.text('Aucune consommation enregistrée pour ce jour.'),
        findsOneWidget);
    expect(find.text('Alice Attente'), findsNothing);
  });

  group("Ligne horaire d'une commande", () {
    test('En attente : seulement l\'heure de commande', () {
      expect(
        orderTimeline(_parsed('PENDING', createdAt: '2026-11-23T07:42:00')),
        'Commandée à 07:42',
      );
    });

    test("Distribuée : seulement l'heure de commande", () {
      expect(
        orderTimeline(_parsed('COMPLETED',
            createdAt: '2026-11-23T07:42:00',
            completedAt: '2026-11-23T08:30:00')),
        'Commandée à 07:42',
      );
    });

    test('Passée la veille : la date est précisée', () {
      expect(
        orderTimeline(_parsed('CONFIRMED',
            createdAt: '2026-11-22T19:30:00',
            confirmedAt: '2026-11-23T07:05:00')),
        'Commandée le 22/11 à 19:30',
      );
    });

    test("Horodatage de l'API avec décalage : affiché en heure locale", () {
      final order = _parsed('PENDING', createdAt: '2026-11-23T05:42:00Z');
      final local = DateTime.utc(2026, 11, 23, 5, 42).toLocal();
      final expected =
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';

      expect(orderTimeline(order), contains(expected));
    });
  });
}
