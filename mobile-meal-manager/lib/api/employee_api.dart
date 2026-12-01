import '../core/api_client.dart';
import '../models/employee.dart';

class EmployeeApi {
  EmployeeApi(this._client);

  final ApiClient _client;

  Future<List<Employee>> list(
      {String? search, bool? isActive, int limit = 200}) async {
    final json = await _client.get('/employees', query: {
      'search': search,
      'is_active': isActive,
      'limit': limit,
    }) as List<dynamic>;

    return json
        .map((item) => Employee.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Employee> get(String id) async {
    final json = await _client.get('/employees/$id') as Map<String, dynamic>;
    return Employee.fromJson(json);
  }
}
