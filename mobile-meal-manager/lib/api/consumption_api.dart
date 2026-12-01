import '../core/api_client.dart';
import '../core/format.dart';
import '../models/consumption.dart';
import '../models/enums.dart';

class ConsumptionApi {
  ConsumptionApi(this._client);

  final ApiClient _client;

  Future<List<Consumption>> list({
    String? employeeId,
    String? productId,
    DateTime? dateFrom,
    DateTime? dateTo,
    BudgetCategory? budgetCategory,
    int limit = 200,
  }) async {
    final json = await _client.get('/consumptions', query: {
      'budget_category': budgetCategory?.apiValue,
      'employee_id': employeeId,
      'product_id': productId,
      'date_from': dateFrom != null ? toApiDate(dateFrom) : null,
      'date_to': dateTo != null ? toApiDate(dateTo) : null,
      'limit': limit,
    }) as List<dynamic>;

    return json
        .map((item) => Consumption.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Consumption> record({
    String? employeeId,
    String? fingerprintCode,
    required String productId,
    String? dailyMealId,
    DateTime? consumedOn,
    double? amount,
    String? note,
  }) async {
    final json = await _client.post('/consumptions', body: {
      'employee_id': employeeId,
      'fingerprint_code': fingerprintCode,
      'product_id': productId,
      'daily_meal_id': dailyMealId,
      'consumed_on': consumedOn != null ? toApiDate(consumedOn) : null,
      'amount': amount,
      'note': note,
    }) as Map<String, dynamic>;

    return Consumption.fromJson(json);
  }

  /// Un déjeuner : tout le menu du jour, au prix unique du déjeuner.
  Future<Consumption> recordLunch({
    String? employeeId,
    String? fingerprintCode,
    DateTime? consumedOn,
    String? note,
  }) async {
    final json = await _client.post('/consumptions/lunch', body: {
      'employee_id': employeeId,
      'fingerprint_code': fingerprintCode,
      'consumed_on': consumedOn != null ? toApiDate(consumedOn) : null,
      'note': note,
    }) as Map<String, dynamic>;

    return Consumption.fromJson(json);
  }
}
