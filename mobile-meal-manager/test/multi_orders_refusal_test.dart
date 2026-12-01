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
import 'package:meal_manager/screens/avocado/avocado_screen.dart';
import 'package:meal_manager/screens/employee/employee_order_screen.dart';

String _today() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _order(String id, String status,
        {String type = 'BREAKFAST', String time = '07:00:00'}) =>
    {
      'id': id,
      'user_id': 'u1',
      'user_email': 'employee@exemple.com',
      'user_name': 'Latisha Mvano',
      'order_type': type,
      'status': status,
      'service_date': _today(),
      'items': [
        {
          'id': 'i$id',
          'product_id': 'p1',
          'product_name': 'Café',
          'quantity': 1,
          'unit_price': 500,
        }
      ],
      'total_amount': 500,
      'note': null,
      'confirmed_at': null,
      'completed_at': null,
      'received_at': null,
      'cancelled_at': null,
      'refused_at': status == 'REFUSED' ? '${_today()}T09:00:00' : null,
      'created_at': '${_today()}T$time',
      'updated_at': '${_today()}T$time',
    };

const _product = {
  'id': 'p1',
  'name': 'Café',
  'description': null,
  'price': 500,
  'budget_category': 'BREAKFAST',
  'is_available': true,
  'category': {'id': 'cat1', 'name': 'Boisson'},
};

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> _pump(
    WidgetTester tester, MockClientHandler handler, Widget home) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    Provider<ApiServices>.value(
      value: ApiServices(ApiClient(
          baseUrl: 'http://test.local/api/v1',
          httpClient: MockClient(handler))),
      child: MaterialApp(home: home),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets("L'employé passe une deuxième commande le même jour",
      (tester) async {
    var created = 0;

    await _pump(tester, (request) async {
      if (request.url.path.endsWith('/products')) return _json([_product]);
      if (request.method == 'POST' && request.url.path == '/api/v1/orders') {
        created++;
        return _json(_order('o2', 'PENDING', time: '10:30:00'), 201);
      }
      if (request.url.path == '/api/v1/orders') {
        return _json([_order('o1', 'CONFIRMED')]);
      }
      return http.Response('{}', 404);
    },
        const Scaffold(
          body: EmployeeOrderTab(
            orderType: OrderType.breakfast,
            category: BudgetCategory.breakfast,
            formTitle: 'Commander mon petit-déjeuner',
            emptyProductsMessage: 'Aucun produit',
            emptyHistoryMessage: 'Aucune commande',
          ),
        ));

    expect(find.text('Votre commande du jour'), findsOneWidget);

    await tester.tap(find.text('Nouvelle commande'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.text('Commander'));
    await tester.pumpAndSettle();

    expect(created, 1);
    expect(find.text('Commande de 07:00'), findsOneWidget);
    expect(find.text('Commande de 10:30'), findsOneWidget);
    expect(find.text('Nouvelle commande'), findsOneWidget);
  });

  testWidgets(
      'Chaque produit choisi a sa quantité, et un refus de plafond est bien visible',
      (tester) async {
    Object? sentItems;

    await _pump(tester, (request) async {
      if (request.url.path.endsWith('/products')) {
        return _json([
          _product,
          {..._product, 'id': 'p2', 'name': 'Pain', 'price': 300},
        ]);
      }
      if (request.method == 'POST' && request.url.path == '/api/v1/orders') {
        sentItems = (jsonDecode(request.body) as Map)['items'];
        return _json({
          'detail':
              'Plafond petit-déjeuner dépassé pour EMP-001 (décembre 2026).\n'
                  'Plafond : 1 000 BIF\n'
                  'Demandé : 1 300 BIF'
        }, 409);
      }
      if (request.url.path == '/api/v1/orders') return _json(<dynamic>[]);
      return http.Response('{}', 404);
    },
        const Scaffold(
          body: EmployeeOrderTab(
            orderType: OrderType.breakfast,
            category: BudgetCategory.breakfast,
            formTitle: 'Commander mon petit-déjeuner',
            emptyProductsMessage: 'Aucun produit',
            emptyHistoryMessage: 'Aucune commande',
          ),
        ));

    // Aucun compteur tant qu'aucun produit n'est coché.
    expect(find.byIcon(Icons.add), findsNothing);

    await tester.tap(find.text('Café'));
    await tester.pump();
    await tester.tap(find.text('Pain'));
    await tester.pump();
    expect(find.byIcon(Icons.add), findsNWidgets(2));

    // On augmente seulement le premier : 2 cafés, 1 pain.
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pump();
    expect(find.textContaining(RegExp(r'1\s300\sBIF', unicode: true)),
        findsOneWidget);

    await tester.tap(find.text('Commander'));
    await tester.pumpAndSettle();

    expect(sentItems, [
      {'product_id': 'p1', 'quantity': 2},
      {'product_id': 'p2', 'quantity': 1},
    ]);
    expect(find.text('Plafond dépassé'), findsOneWidget);
    expect(find.text('1 000 BIF'), findsOneWidget);

    await tester.tap(find.text('Compris'));
    await tester.pumpAndSettle();

    // Le motif reste affiché sous le formulaire, et le choix est conservé.
    expect(find.text('Plafond dépassé'), findsNothing);
    expect(
        find.textContaining('Plafond petit-déjeuner dépassé'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNWidgets(2));
  });

  testWidgets('Le gestionnaire refuse une commande arrivée trop tard',
      (tester) async {
    var refused = 0;

    await _pump(tester, (request) async {
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/orders/o1/refuse') {
        refused++;
        return _json(_order('o1', 'REFUSED', type: 'AVOCADO'));
      }
      if (request.url.path == '/api/v1/orders') {
        return _json([_order('o1', 'PENDING', type: 'AVOCADO')]);
      }
      if (request.url.path == '/api/v1/consumptions') return _json(<dynamic>[]);
      return http.Response('{}', 404);
    }, const AvocadoScreen());

    // « Non » n'envoie rien.
    await tester.tap(find.text('Refuser : trop tard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Non'));
    await tester.pumpAndSettle();
    expect(refused, 0);

    await tester.tap(find.text('Refuser : trop tard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oui, refuser'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(refused, 1);
    expect(find.text('Commande refusée : trop tard.'), findsOneWidget);
    expect(find.text('Refusées (1)'), findsOneWidget);
    expect(find.text('Refuser : trop tard'), findsNothing);
  });
}
