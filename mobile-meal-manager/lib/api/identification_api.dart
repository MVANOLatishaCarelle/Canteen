import '../core/api_client.dart';
import '../models/employee.dart';

/// `POST /identifications` — l'étape intermédiaire du comptoir : le lecteur
/// d'empreintes envoie le code lu, l'API répond quel employé se présente.
class IdentificationApi {
  IdentificationApi(this._client);

  final ApiClient _client;

  Future<Employee> identify(String fingerprintCode) async {
    final json = await _client.post('/identifications', body: {
      'fingerprint_code': fingerprintCode,
    }) as Map<String, dynamic>;

    return Employee.fromJson(json['employee'] as Map<String, dynamic>);
  }
}
