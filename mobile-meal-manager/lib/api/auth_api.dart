import '../core/api_client.dart';
import '../models/user.dart';

class AuthApi {
  AuthApi(this._client);

  final ApiClient _client;

  Future<(String, AppUser)> login(String email, String password) async {
    final json = await _client.post('/auth/login', body: {
      'email': email,
      'password': password,
    }) as Map<String, dynamic>;

    final token = json['access_token'] as String;
    final user = AppUser.fromJson(json['user'] as Map<String, dynamic>);

    return (token, user);
  }

  Future<AppUser> me() async {
    final json = await _client.get('/auth/me') as Map<String, dynamic>;
    return AppUser.fromJson(json);
  }
}
