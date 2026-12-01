import '../core/api_client.dart';

class SettingsApi {
  SettingsApi(this._client);

  final ApiClient _client;

  /// Prix unique du déjeuner (tout le menu du jour), ou `null` tant que
  /// l'Admin ne l'a pas défini.
  Future<double?> lunchPrice() async {
    final json =
        await _client.get('/settings/lunch-price') as Map<String, dynamic>;

    return (json['lunch_price'] as num?)?.toDouble();
  }
}
