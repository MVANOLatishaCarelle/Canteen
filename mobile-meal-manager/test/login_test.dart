import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:meal_manager/api/api_services.dart';
import 'package:meal_manager/app.dart';
import 'package:meal_manager/core/api_client.dart';
import 'package:meal_manager/providers/auth_provider.dart';

const _baseUrl = 'http://test.local/api/v1';
const _tokenKey = 'meal_manager_access_token';

http.Response _json(Object body, int status) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _user(String role) => {
      'id': 'u-1',
      'email': 'quelqu.un@exemple.com',
      'role': role,
      'is_active': true,
    };

http.Response _loginOk(String role) => _json(
    {'access_token': 'jeton', 'token_type': 'bearer', 'user': _user(role)},
    200);

ApiServices _services(MockClientHandler handler) =>
    ApiServices(ApiClient(baseUrl: _baseUrl, httpClient: MockClient(handler)));

/// Laisse les appels simulés et les écritures locales se terminer.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _openApp(WidgetTester tester, ApiServices services) async {
  await tester.pumpWidget(MealManagerApp(services: services));
  await _settle(tester);
}

Future<void> _submit(WidgetTester tester, String email, String password) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.enterText(find.byType(TextFormField).at(1), password);
  await tester.tap(find.text('Se connecter'));
  await _settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
      'Identifiants incorrects : message affiché, effacé dès la correction',
      (tester) async {
    await _openApp(
      tester,
      _services((request) async {
        expect(request.url.path, '/api/v1/auth/login');
        return _json({'detail': 'Email ou mot de passe incorrect.'}, 401);
      }),
    );

    await _submit(tester, 'quelqu.un@exemple.com', 'mauvais');

    expect(find.text('Identifiants incorrects'), findsOneWidget);
    expect(find.textContaining('mot de passe est incorrect'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), 'mauvais2');
    await tester.pump();

    expect(find.text('Identifiants incorrects'), findsNothing);
  });

  testWidgets(
      "Compte administrateur : informé que ce n'est pas son espace, pas de session",
      (tester) async {
    await _openApp(tester, _services((_) async => _loginOk('ADMIN')));

    await _submit(tester, 'admin@exemple.com', 'bon-mot-de-passe');

    expect(find.text("Ce n'est pas l'espace administrateur"), findsOneWidget);
    expect(find.textContaining("console d'administration"), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_tokenKey), isNull);
  });

  group('AuthProvider', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('Un employé se connecte et sa session est enregistrée', () async {
      final auth = AuthProvider(_services((_) async => _loginOk('EMPLOYEE')));

      expect(await auth.login('employe@exemple.com', 'secret'), isTrue);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.notice, isNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_tokenKey), 'jeton');
    });

    test('Un Meal Manager garde son accès', () async {
      final auth =
          AuthProvider(_services((_) async => _loginOk('MEAL_MANAGER')));

      expect(await auth.login('gestion@exemple.com', 'secret'), isTrue);
      expect(auth.user!.canManageMeals, isTrue);
    });

    test('Compte désactivé : le message du serveur est repris', () async {
      final auth = AuthProvider(
        _services(
            (_) async => _json({'detail': 'Ce compte est désactivé.'}, 403)),
      );

      expect(await auth.login('ancien@exemple.com', 'secret'), isFalse);
      expect(auth.notice!.message, 'Ce compte est désactivé.');
      expect(auth.notice!.isError, isTrue);
    });

    test("Session d'administrateur déjà enregistrée : effacée au démarrage",
        () async {
      SharedPreferences.setMockInitialValues({_tokenKey: 'ancien-jeton'});
      final auth = AuthProvider(_services((request) async {
        expect(request.url.path, '/api/v1/auth/me');
        return _json(_user('ADMIN'), 200);
      }));

      await auth.bootstrap();

      expect(auth.status, AuthStatus.unauthenticated);
      expect(auth.notice, same(LoginNotice.adminAccount));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(_tokenKey), isNull);
    });
  });
}
