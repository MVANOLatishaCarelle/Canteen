import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/models/enums.dart';
import 'package:meal_manager/screens/employee/employee_order_screen.dart';

String _today() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _order(String status, {String? receivedAt}) => {
      'id': 'o1',
      'user_id': 'u1',
      'user_email': 'employee@exemple.com',
      'user_name': 'Latisha Mvano',
      'order_type': 'BREAKFAST',
      'status': status,
      'service_date': _today(),
      'items': [
        {
          'id': 'i1',
          'product_id': 'p1',
          'product_name': 'Café',
          'quantity': 2,
          'unit_price': 500,
        }
      ],
      'total_amount': 1000,
      'note': null,
      'confirmed_at': '${_today()}T07:10:00',
      'completed_at': '${_today()}T07:30:00',
      'received_at': receivedAt,
      'cancelled_at': null,
      'created_at': '${_today()}T07:00:00',
      'updated_at': '${_today()}T07:30:00',
    };

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> _open(WidgetTester tester, MockClientHandler handler) async {
  await tester.pumpWidget(
    Provider<ApiServices>.value(
      value: ApiServices(ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient(handler))),
      child: const MaterialApp(
        home: Scaffold(
          body: EmployeeOrderTab(
            orderType: OrderType.breakfast,
            category: BudgetCategory.breakfast,
            formTitle: 'Commander',
            emptyProductsMessage: 'Aucun produit',
            emptyHistoryMessage: 'Aucune commande',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets("L'employé confirme avoir reçu sa commande distribuée",
      (tester) async {
    var receiveCalls = 0;

    await _open(tester, (request) async {
      if (request.url.path.endsWith('/products')) return _json(<dynamic>[]);
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/orders/o1/receive') {
        receiveCalls++;
        return _json(_order('RECEIVED', receivedAt: '${_today()}T08:05:00'));
      }
      if (request.url.path == '/api/v1/orders') {
        return _json([_order('COMPLETED')]);
      }
      return http.Response('{}', 404);
    });

    // Commande distribuée : l'employé est invité à confirmer.
    expect(find.text("J'ai bien reçu ma commande"), findsOneWidget);

    // Le bouton demande d'abord confirmation ; « Pas encore » n'envoie rien.
    await tester.tap(find.text("J'ai bien reçu ma commande"));
    await tester.pumpAndSettle();
    expect(find.text('Confirmer la réception ?'), findsOneWidget);
    await tester.tap(find.text('Pas encore'));
    await tester.pumpAndSettle();
    expect(receiveCalls, 0);

    // Confirmation : appel à l'API, message de succès, statut « Reçue ».
    await tester.tap(find.text("J'ai bien reçu ma commande"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Oui, je l'ai reçue"));
    await tester.pumpAndSettle();

    expect(receiveCalls, 1);
    expect(find.text('Réception confirmée. Merci !'), findsOneWidget);
    expect(find.text("J'ai bien reçu ma commande"), findsNothing);
    expect(find.textContaining('Réception confirmée à'), findsOneWidget);
    expect(find.text('Reçue'), findsWidgets);
  });

  testWidgets('Une commande seulement confirmée ne propose pas la réception',
      (tester) async {
    await _open(tester, (request) async {
      if (request.url.path.endsWith('/products')) return _json(<dynamic>[]);
      if (request.url.path == '/api/v1/orders') {
        return _json([_order('CONFIRMED')]);
      }
      return http.Response('{}', 404);
    });

    expect(find.text("J'ai bien reçu ma commande"), findsNothing);
    expect(
        find.text('Annulation impossible après confirmation.'), findsOneWidget);
  });

  testWidgets("Échec serveur : le message d'erreur s'affiche", (tester) async {
    await _open(tester, (request) async {
      if (request.url.path.endsWith('/products')) return _json(<dynamic>[]);
      if (request.method == 'POST') {
        return _json({'detail': 'Cette commande a déjà été confirmée.'}, 409);
      }
      return _json([_order('COMPLETED')]);
    });

    await tester.tap(find.text("J'ai bien reçu ma commande"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Oui, je l'ai reçue"));
    await tester.pumpAndSettle();

    expect(find.text('Cette commande a déjà été confirmée.'), findsOneWidget);
    expect(find.text("J'ai bien reçu ma commande"), findsOneWidget);
  });
}
