import '../core/api_client.dart';
import '../core/format.dart';
import '../models/consumption.dart';
import '../models/debt.dart';

class DebtApi {
  DebtApi(this._client);

  final ApiClient _client;

  /// `GET /me/debt/monthly` — résolu côté API à partir du compte connecté.
  Future<MonthlyDebt> myMonthlyDebt({int? year, int? month}) async {
    final json = await _client.get('/me/debt/monthly', query: {
      'year': year,
      'month': month,
    }) as Map<String, dynamic>;

    return MonthlyDebt.fromJson(json);
  }

  /// `GET /me/debt/daily` — sert aussi bien pour un seul jour
  /// (`dateFrom == dateTo`) que pour une période.
  Future<DailyDebt> myDailyDebt({DateTime? dateFrom, DateTime? dateTo}) async {
    final json = await _client.get('/me/debt/daily', query: {
      'date_from': dateFrom != null ? toApiDate(dateFrom) : null,
      'date_to': dateTo != null ? toApiDate(dateTo) : null,
    }) as Map<String, dynamic>;

    return DailyDebt.fromJson(json);
  }

  /// `GET /me/consumptions` — ce que le compte connecté a consommé, produit
  /// par produit, avec les montants facturés.
  Future<List<Consumption>> myConsumptions(
      {DateTime? dateFrom, DateTime? dateTo}) async {
    final json = await _client.get('/me/consumptions', query: {
      'date_from': dateFrom != null ? toApiDate(dateFrom) : null,
      'date_to': dateTo != null ? toApiDate(dateTo) : null,
    }) as List<dynamic>;

    return json
        .map((item) => Consumption.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
