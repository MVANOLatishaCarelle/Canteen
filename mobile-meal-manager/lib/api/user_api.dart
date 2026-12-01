import '../core/api_client.dart';
import '../models/user.dart';

class UserApi {
  UserApi(this._client);

  final ApiClient _client;

  /// `GET /users?search=` cherche sur l'email. Utilisé pour retrouver un
  /// éventuel compte de connexion associé à une fiche employé — les deux
  /// entités ne sont pas liées par une clé étrangère côté API, seul l'email
  /// permet de les rapprocher, quand il est renseigné et identique.
  Future<List<AppUser>> search(String email) async {
    final json = await _client
        .get('/users', query: {'search': email, 'limit': 10}) as List<dynamic>;
    return json
        .map((item) => AppUser.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
