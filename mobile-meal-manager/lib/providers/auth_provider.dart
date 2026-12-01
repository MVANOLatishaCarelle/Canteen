import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/enums.dart';
import '../models/user.dart';

enum AuthStatus { unknown, authenticating, authenticated, unauthenticated }

enum LoginNoticeKind { error, info }

/// Message affiché sur l'écran de connexion : une erreur (identifiants
/// incorrects, serveur injoignable…) ou une information (session expirée,
/// compte administrateur).
class LoginNotice {
  const LoginNotice(this.message,
      {this.title, this.kind = LoginNoticeKind.error});

  final String? title;
  final String message;
  final LoginNoticeKind kind;

  bool get isError => kind == LoginNoticeKind.error;

  static const wrongCredentials = LoginNotice(
    "L'email ou le mot de passe est incorrect. Vérifiez-les et réessayez.",
    title: 'Identifiants incorrects',
  );

  /// L'application mobile sert les employés et les Meal Managers ; l'Admin
  /// travaille depuis la console web.
  static const adminAccount = LoginNotice(
    "Ce compte est un compte administrateur, et l'application mobile n'est pas "
    "l'espace de l'administrateur. Connectez-vous depuis la console "
    "d'administration, dans un navigateur web.",
    title: "Ce n'est pas l'espace administrateur",
    kind: LoginNoticeKind.info,
  );

  static const sessionExpired = LoginNotice(
    'Votre session a expiré. Reconnectez-vous.',
    kind: LoginNoticeKind.info,
  );
}

/// Session courante : jeton JWT, utilisateur connecté, et cycle de vie de
/// l'authentification (démarrage de l'app, connexion, déconnexion, ou
/// expiration détectée par l'API en cours d'usage).
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._services) {
    _services.client.onUnauthorized = () {
      if (status == AuthStatus.authenticated) {
        logout(expired: true);
      }
    };
  }

  static const _tokenKey = 'meal_manager_access_token';

  final ApiServices _services;

  AuthStatus status = AuthStatus.unknown;
  AppUser? user;
  LoginNotice? notice;

  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);

    if (token == null) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    _services.client.setToken(token);

    try {
      final storedUser = await _services.auth.me();

      if (storedUser.role == UserRole.admin) {
        // Session ouverte avant que l'app ne refuse les comptes administrateur.
        await _forgetToken(prefs);
        notice = LoginNotice.adminAccount;
        status = AuthStatus.unauthenticated;
      } else {
        user = storedUser;
        status = AuthStatus.authenticated;
      }
    } catch (_) {
      await _forgetToken(prefs);
      status = AuthStatus.unauthenticated;
    }

    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    status = AuthStatus.authenticating;
    notice = null;
    notifyListeners();

    try {
      final (token, loggedUser) =
          await _services.auth.login(email.trim(), password);

      // Identifiants valides, mais l'Admin n'a pas d'espace ici : on n'ouvre
      // pas de session et on le renvoie vers la console web.
      if (loggedUser.role == UserRole.admin) {
        return _fail(LoginNotice.adminAccount);
      }

      _services.client.setToken(token);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);

      user = loggedUser;
      status = AuthStatus.authenticated;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      return _fail(
        e.isUnauthorized
            ? LoginNotice.wrongCredentials
            : LoginNotice(e.message),
      );
    } catch (_) {
      return _fail(const LoginNotice('Une erreur est survenue. Réessayez.'));
    }
  }

  /// Efface le message dès que l'utilisateur corrige sa saisie.
  void clearNotice() {
    if (notice == null) return;
    notice = null;
    notifyListeners();
  }

  Future<void> logout({bool expired = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await _forgetToken(prefs);

    user = null;
    notice = expired ? LoginNotice.sessionExpired : null;
    status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  bool _fail(LoginNotice failure) {
    notice = failure;
    status = AuthStatus.unauthenticated;
    notifyListeners();
    return false;
  }

  Future<void> _forgetToken(SharedPreferences prefs) async {
    await prefs.remove(_tokenKey);
    _services.client.setToken(null);
  }
}
