import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// Adresse imposée au lancement, qui prime sur tout le reste :
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000/api/v1`
/// (indispensable sur un téléphone physique, qui ne voit pas le Mac sous
/// `localhost` ; lancer alors l'API avec `uvicorn ... --host 0.0.0.0`).
const String _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');

/// URL de base de l'API en développement, selon la plateforme :
/// - émulateur Android : `10.0.2.2`, l'alias qu'Android fournit pour joindre
///   la machine hôte (`localhost` y désigne l'émulateur lui-même) ;
/// - simulateur iOS, macOS : `127.0.0.1`, le simulateur partageant le réseau
///   du Mac. (`10.0.2.2` n'y mène nulle part : la connexion reste pendue
///   jusqu'à expiration.) L'IP plutôt que `localhost`, qui peut se résoudre
///   en IPv6 (::1) alors qu'uvicorn n'écoute qu'en IPv4.
String resolveApiBaseUrl() {
  if (_apiBaseUrlOverride.isNotEmpty) return _apiBaseUrlOverride;

  if (!kIsWeb && Platform.isAndroid) return 'http://10.0.2.2:8000/api/v1';

  return 'http://127.0.0.1:8000/api/v1';
}

const String kCurrency = 'BIF';
