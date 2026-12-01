import '../core/api_client.dart';
import '../models/budget_status.dart';

class BudgetApi {
  BudgetApi(this._client);

  final ApiClient _client;

  /// `GET /me/budget-status` — résolu côté API à partir du compte connecté
  /// (par égalité d'email avec la fiche employé), pas d'`employee_id` à
  /// fournir ici. Lève une [ApiException] (404) si aucune fiche employé
  /// n'est associée à ce compte — message déjà prêt à afficher.
  Future<BudgetStatus> myStatus({int? year, int? month}) async {
    final json = await _client.get('/me/budget-status', query: {
      'year': year,
      'month': month,
    }) as Map<String, dynamic>;

    return BudgetStatus.fromJson(json);
  }

  /// `PUT /me/budgets/{year}/{month}` — l'employé fixe lui-même ses plafonds
  /// du mois (création ou remplacement). Refusé pour un mois écoulé, ou si
  /// un plafond descend sous ce qui est déjà consommé.
  Future<void> setMine({
    required int year,
    required int month,
    required double breakfastLimit,
    required double lunchLimit,
    required double avocadoLimit,
    double? globalLimit,
  }) async {
    await _client.put('/me/budgets/$year/$month', body: {
      'breakfast_limit': breakfastLimit,
      'lunch_limit': lunchLimit,
      'avocado_limit': avocadoLimit,
      'global_limit': globalLimit,
    });
  }
}
