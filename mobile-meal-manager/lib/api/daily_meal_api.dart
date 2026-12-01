import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/daily_meal.dart';
import '../models/enums.dart';

class DailyMealApi {
  DailyMealApi(this._client);

  final ApiClient _client;

  Future<List<DailyMeal>> list(
      {MealStatus? status,
      DateTime? dateFrom,
      DateTime? dateTo,
      int limit = 100}) async {
    final json = await _client.get('/daily-meals', query: {
      'status': status?.apiValue,
      'date_from': dateFrom != null ? toApiDate(dateFrom) : null,
      'date_to': dateTo != null ? toApiDate(dateTo) : null,
      'limit': limit,
    }) as List<dynamic>;

    return json
        .map((item) => DailyMeal.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// `null` quand aucun repas n'existe pour aujourd'hui (l'API renvoie 404
  /// dans ce cas, ce qui n'est pas une erreur à afficher ici).
  Future<DailyMeal?> today() async {
    try {
      final json =
          await _client.get('/daily-meals/today') as Map<String, dynamic>;
      return DailyMeal.fromJson(json);
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<DailyMeal> get(String id) async {
    final json = await _client.get('/daily-meals/$id') as Map<String, dynamic>;
    return DailyMeal.fromJson(json);
  }

  Future<DailyMeal> create({
    required DateTime serviceDate,
    String? description,
    required List<String> productIds,
  }) async {
    final json = await _client.post('/daily-meals', body: {
      'service_date': toApiDate(serviceDate),
      'description': description,
      'product_ids': productIds,
    }) as Map<String, dynamic>;

    return DailyMeal.fromJson(json);
  }

  Future<DailyMeal> update(
    String id, {
    DateTime? serviceDate,
    String? description,
    List<String>? productIds,
  }) async {
    final body = <String, dynamic>{};
    if (serviceDate != null) body['service_date'] = toApiDate(serviceDate);
    if (description != null) body['description'] = description;
    if (productIds != null) body['product_ids'] = productIds;

    final json = await _client.patch('/daily-meals/$id', body: body)
        as Map<String, dynamic>;
    return DailyMeal.fromJson(json);
  }

  Future<DailyMeal> publish(String id) async {
    final json =
        await _client.post('/daily-meals/$id/publish') as Map<String, dynamic>;
    return DailyMeal.fromJson(json);
  }

  Future<void> delete(String id) => _client.delete('/daily-meals/$id');
}
