import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

/// Fine couche au-dessus de `http` : construit les requêtes vers l'API
/// FastAPI (préfixe `/api/v1`), attache le token JWT, et traduit chaque
/// réponse en JSON décodé ou en [ApiException] avec un message lisible.
class ApiClient {
  /// [httpClient] : à fournir dans les tests (ex. `MockClient`) pour simuler
  /// les réponses du serveur.
  ApiClient({required this.baseUrl, http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  /// Au-delà, on abandonne : un serveur injoignable ne doit pas laisser
  /// l'écran tourner indéfiniment.
  static const requestTimeout = Duration(seconds: 15);

  final String baseUrl;
  final http.Client _http;
  String? _token;

  /// Écouteur unique : le AuthProvider s'y abonne pour se déconnecter dès
  /// qu'un appel renvoie 401 (token expiré ou invalide).
  void Function()? onUnauthorized;

  void setToken(String? token) {
    _token = token;
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final params = <String, String>{};

    query?.forEach((key, value) {
      if (value == null) return;
      params[key] = value.toString();
    });

    return Uri.parse('$baseUrl$path').replace(
      queryParameters: params.isEmpty ? null : params,
    );
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) {
    return _send(() => _http.get(_uri(path, query), headers: _headers));
  }

  Future<dynamic> post(String path, {Object? body}) {
    return _send(
      () => _http.post(
        _uri(path),
        headers: _headers,
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> patch(String path, {Object? body}) {
    return _send(
      () => _http.patch(
        _uri(path),
        headers: _headers,
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> put(String path, {Object? body}) {
    return _send(
      () => _http.put(
        _uri(path),
        headers: _headers,
        body: body == null ? null : jsonEncode(body),
      ),
    );
  }

  Future<dynamic> delete(String path) {
    return _send(() => _http.delete(_uri(path), headers: _headers));
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    late final http.Response response;

    try {
      response = await request().timeout(requestTimeout);
    } on SocketException {
      throw ApiException(
        "Impossible de joindre le serveur ($baseUrl). Vérifiez votre connexion et l'adresse de l'API.",
      );
    } on TimeoutException {
      throw ApiException(
        "Le serveur ne répond pas ($baseUrl). Vérifiez qu'il est démarré et que l'adresse de l'API est la bonne.",
      );
    } on HttpException {
      throw ApiException('Le serveur a renvoyé une réponse invalide.');
    } on FormatException {
      throw ApiException("L'adresse de l'API est invalide.");
    } catch (_) {
      throw ApiException('Une erreur réseau est survenue.');
    }

    final status = response.statusCode;

    if (status == 204) {
      return null;
    }

    dynamic decoded;

    if (response.bodyBytes.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        decoded = null;
      }
    }

    if (status >= 200 && status < 300) {
      return decoded;
    }

    if (status == 401) {
      onUnauthorized?.call();
    }

    throw ApiException(_extractMessage(decoded, status), statusCode: status);
  }

  String _extractMessage(dynamic decoded, int status) {
    if (decoded is Map && decoded['detail'] != null) {
      final detail = decoded['detail'];

      if (detail is String) {
        return detail;
      }

      if (detail is List && detail.isNotEmpty) {
        return detail
            .map((item) => item is Map && item['msg'] != null
                ? item['msg'].toString()
                : item.toString())
            .join(' · ');
      }
    }

    return _defaultMessage(status);
  }

  String _defaultMessage(int status) {
    switch (status) {
      case 401:
        return 'Session expirée : reconnectez-vous.';
      case 403:
        return "Vous n'avez pas les droits nécessaires pour cette action.";
      case 404:
        return 'Introuvable.';
      case 409:
        return "Cette action n'est pas possible dans l'état actuel.";
      case 422:
        return 'Certaines informations sont invalides.';
      default:
        return 'Une erreur est survenue (code $status).';
    }
  }
}
