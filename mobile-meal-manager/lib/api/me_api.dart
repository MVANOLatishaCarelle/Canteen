import '../core/api_client.dart';
import '../models/employee.dart';

/// Routes self-service `/me/*` (voir backend/app/api/v1/me.py) : elles
/// résolvent la fiche employé du compte connecté par égalité d'email.
class MeApi {
  MeApi(this._client);

  final ApiClient _client;

  Future<Employee> myEmployee() async {
    final json = await _client.get('/me/employee') as Map<String, dynamic>;
    return Employee.fromJson(json);
  }
}
