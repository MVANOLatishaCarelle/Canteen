import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/providers/dashboard_provider.dart';
import 'package:meal_manager/screens/dashboard/dashboard_tab.dart';
import 'package:meal_manager/widgets/live_clock.dart';
import 'package:meal_manager/widgets/stat_card.dart';

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  for (final scale in [1.0, 1.3]) {
    testWidgets(
        'Accueil du gestionnaire : grande horloge et cartes basses (texte x$scale)',
        (tester) async {
      // Petit téléphone : un débordement de carte ferait échouer le test.
      tester.view.physicalSize = const Size(360, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final client = MockClient((request) async {
        if (request.url.path == '/api/v1/reports/daily') {
          return _json({
            'consumed_on': '2026-12-01',
            'currency': 'BIF',
            'by_product': <dynamic>[],
            'by_category': <dynamic>[],
            'total': 1234500,
            'count': 3,
            'employee_count': 1,
          });
        }
        return _json(<dynamic>[]);
      });
      final provider = DashboardProvider(ApiServices(
          ApiClient(baseUrl: 'http://test.local/api/v1', httpClient: client)));

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: ChangeNotifierProvider.value(
            value: provider,
            child: const Scaffold(body: DashboardTab()),
          ),
        ),
      );
      await tester.runAsync(provider.load);
      await tester.pump();

      expect(provider.error, isNull);
      expect(find.byType(ClockHero), findsOneWidget);
      expect(find.byType(StatCard), findsNWidgets(6));
      expect(tester.getSize(find.byType(StatCard).first).height,
          lessThan(scale == 1.0 ? 120 : 140));
    });
  }
}
