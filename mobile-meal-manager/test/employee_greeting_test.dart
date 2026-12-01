import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/screens/employee/employee_home_screen.dart';

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets("L'accueil salue l'employé par son prénom", (tester) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/me/employee') {
        return _json({
          'id': 'u1',
          'first_name': 'Latisha',
          'last_name': 'Mvano',
          'employee_code': 'EMP-001',
          'department': null,
          'phone': null,
          'email': 'employee@example.com',
          'is_active': true,
        });
      }
      if (request.url.path == '/api/v1/orders') return _json(<dynamic>[]);
      return http.Response('{"detail": "Introuvable"}', 404);
    });

    await tester.pumpWidget(
      Provider<ApiServices>.value(
        value: ApiServices(
          ApiClient(baseUrl: 'http://test.local/api/v1', httpClient: client),
        ),
        child: const MaterialApp(home: EmployeeHomeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Bonjour Latisha'), findsOneWidget);
    expect(find.textContaining('Employee'), findsNothing);
  });
}
