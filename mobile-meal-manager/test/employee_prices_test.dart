import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/screens/employee/employee_history_screen.dart';

String _today() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}

Map<String, dynamic> _order(String id, String status, num total) => {
      'id': id,
      'user_id': 'u1',
      'user_email': 'employee@exemple.com',
      'user_name': 'Latisha Mvano',
      'order_type': 'BREAKFAST',
      'status': status,
      'service_date': _today(),
      'items': [
        {
          'id': 'i$id',
          'product_id': 'p1',
          'product_name': 'Café',
          'quantity': 2,
          // Prix actuel différent du montant facturé : c'est ce dernier
          // qui doit s'afficher.
          'unit_price': 999,
          'line_amount': total,
        }
      ],
      'total_amount': total,
      'note': null,
      'confirmed_at': null,
      'completed_at': null,
      'received_at': null,
      'cancelled_at': null,
      'created_at': '${_today()}T07:00:00',
      'updated_at': '${_today()}T07:00:00',
    };

const _employee = {
  'id': 'u1',
  'first_name': 'Latisha',
  'last_name': 'Mvano',
  'employee_code': 'EMP-001',
  'department': null,
  'phone': null,
  'email': null,
  'is_active': true,
};

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Finder _amount(String thousands, String rest) =>
    find.textContaining(RegExp('^$thousands\\s$rest\\sBIF\$', unicode: true));

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets("L'historique montre le prix des commandes et des consommations",
      (tester) async {
    // Largeur d'un petit téléphone : un débordement ferait échouer le test.
    tester.view.physicalSize = const Size(360, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final asked = <Map<String, String>>[];

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/me/consumptions') {
        asked.add(request.url.queryParameters);
      }
      switch (request.url.path) {
        case '/api/v1/orders':
          return _json([
            _order('1', 'COMPLETED', 1200),
            _order('2', 'REFUSED', 7000),
          ]);
        case '/api/v1/daily-meals':
          return _json(<dynamic>[]);
        case '/api/v1/me/debt/daily':
          return _json({
            'employee': _employee,
            'date_from': _today(),
            'date_to': _today(),
            'currency': 'BIF',
            'days': [
              {'consumed_on': _today(), 'amount': 3700, 'count': 3}
            ],
            'total': 3700,
            'count': 3,
          });
        case '/api/v1/me/consumptions':
          return _json([
            {
              'id': 'c1',
              'employee': _employee,
              'product': null,
              'label': 'Déjeuner',
              'daily_meal_id': null,
              'consumed_on': _today(),
              'budget_category': 'LUNCH',
              'quantity': 1,
              'amount': 2500,
              'note': null,
              'identified_by_fingerprint': false,
              'recorded_by_email': 'manager@exemple.com',
              'created_at': '${_today()}T12:00:00',
            }
          ]);
      }
      return http.Response('{}', 404);
    });

    await tester.pumpWidget(
      Provider<ApiServices>.value(
        value: ApiServices(
          ApiClient(baseUrl: 'http://test.local/api/v1', httpClient: client),
        ),
        child: const MaterialApp(home: EmployeeHistoryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> open(String tab) async {
      await tester.tap(find.widgetWithText(Tab, tab));
      await tester.pumpAndSettle();
    }

    // Premier sous-onglet : le déjeuner pris (chiffre clé et ligne).
    expect(find.text('Déjeuner'), findsOneWidget);
    expect(_amount('2', '500'), findsNWidgets(2));

    // Commande distribuée : ligne, total et chiffre clé au montant facturé.
    await open('Commandes');
    expect(find.text('2 × Café'), findsNWidgets(2));
    expect(find.text('Total'), findsOneWidget);
    expect(_amount('1', '200'), findsNWidgets(3));

    // Commande refusée : rien n'est facturé.
    expect(find.text('Non facturée'), findsOneWidget);
    expect(_amount('7', '000'), findsNothing);

    // Détail du jour : le déjeuner servi au comptoir et son prix.
    await open('Consommations');
    expect(find.text('1 × Déjeuner'), findsOneWidget);
    expect(_amount('2', '500'), findsNWidgets(2));
    expect(_amount('3', '700'), findsOneWidget);

    // Filtre au mois : la période demandée couvre tout le mois.
    await tester.tap(find.text('Mois'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(asked.last['date_from'], '${now.year}-${two(now.month)}-01');
    expect(asked.last['date_to'],
        '${now.year}-${two(now.month)}-${two(DateTime(now.year, now.month + 1, 0).day)}');
  });
}
