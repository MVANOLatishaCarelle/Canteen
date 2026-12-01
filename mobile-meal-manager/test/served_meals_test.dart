import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/screens/meals/meals_home_screen.dart';

String _two(int n) => n.toString().padLeft(2, '0');
String _day(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('Le gestionnaire consulte les repas pris, par jour ou par mois',
      (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final today = DateTime.now();
    final asked = <Map<String, String>>[];

    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/consumptions') {
        asked.add(request.url.queryParameters);
        return _json([
          {
            'id': 'c1',
            'employee': {
              'id': 'u2',
              'first_name': 'Jean',
              'last_name': 'Kamga',
              'employee_code': 'EMP-002',
              'department': null,
              'phone': null,
              'email': null,
              'is_active': true,
            },
            'product': null,
            'label': 'Déjeuner',
            'daily_meal_id': 'm1',
            'consumed_on': _day(today),
            'budget_category': 'LUNCH',
            'quantity': 1,
            'amount': 3000,
            'note': null,
            'identified_by_fingerprint': false,
            'recorded_by_email': 'manager@exemple.com',
            'created_at': '${_day(today)}T12:15:00',
          }
        ]);
      }
      return _json(<dynamic>[]);
    });

    await tester.pumpWidget(
      Provider<ApiServices>.value(
        value: ApiServices(
          ApiClient(baseUrl: 'http://test.local/api/v1', httpClient: client),
        ),
        child: const MaterialApp(home: MealsHomeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('Repas pris').first);
    await tester.pumpAndSettle();

    expect(find.text('Jean Kamga'), findsOneWidget);
    expect(find.textContaining('EMP-002'), findsOneWidget);
    expect(asked.last['budget_category'], 'LUNCH');
    expect(asked.last['date_from'], _day(today));
    expect(asked.last['date_to'], _day(today));

    // Jour précédent.
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    expect(asked.last['date_from'], _day(yesterday));

    // Mois, puis mois précédent.
    await tester.tap(find.text('Mois'));
    await tester.pumpAndSettle();
    expect(asked.last['date_from'], _day(DateTime(today.year, today.month)));
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(
        asked.last['date_from'], _day(DateTime(today.year, today.month - 1)));
    expect(asked.last['date_to'], _day(DateTime(today.year, today.month, 0)));
  });
}
