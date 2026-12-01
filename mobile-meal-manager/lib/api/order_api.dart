import '../core/api_client.dart';
import '../core/format.dart';
import '../models/enums.dart';
import '../models/order.dart';

class OrderApi {
  OrderApi(this._client);

  final ApiClient _client;

  Future<List<Order>> list({
    OrderType? orderType,
    OrderStatus? status,
    DateTime? serviceDate,
    String? userId,
    int limit = 200,
  }) async {
    final json = await _client.get('/orders', query: {
      'order_type': orderType?.apiValue,
      'status': status?.apiValue,
      'service_date': serviceDate != null ? toApiDate(serviceDate) : null,
      'user_id': userId,
      'limit': limit,
    }) as List<dynamic>;

    return json
        .map((item) => Order.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// Crée une commande au nom de l'utilisateur connecté (statut `PENDING`).
  Future<Order> create({
    required OrderType orderType,
    required DateTime serviceDate,
    required List<({String productId, int quantity})> items,
    String? note,
  }) async {
    final json = await _client.post('/orders', body: {
      'order_type': orderType.apiValue,
      'service_date': toApiDate(serviceDate),
      'items': [
        for (final item in items)
          {'product_id': item.productId, 'quantity': item.quantity},
      ],
      'note': note,
    }) as Map<String, dynamic>;

    return Order.fromJson(json);
  }

  /// Modifie sa propre commande (uniquement tant qu'elle est `PENDING`).
  Future<Order> update(
    String id, {
    List<({String productId, int quantity})>? items,
    String? note,
  }) async {
    final body = <String, dynamic>{};
    if (items != null) {
      body['items'] = [
        for (final item in items)
          {'product_id': item.productId, 'quantity': item.quantity},
      ];
    }
    if (note != null) body['note'] = note;

    final json =
        await _client.patch('/orders/$id', body: body) as Map<String, dynamic>;
    return Order.fromJson(json);
  }

  Future<Order> confirm(String id) async {
    final json =
        await _client.post('/orders/$id/confirm') as Map<String, dynamic>;
    return Order.fromJson(json);
  }

  /// Le gestionnaire refuse une commande arrivée trop tard
  /// (`PENDING` → `REFUSED`).
  Future<Order> refuse(String id) async {
    final json =
        await _client.post('/orders/$id/refuse') as Map<String, dynamic>;
    return Order.fromJson(json);
  }

  Future<Order> complete(String id) async {
    final json =
        await _client.post('/orders/$id/complete') as Map<String, dynamic>;
    return Order.fromJson(json);
  }

  /// L'employé confirme avoir bien reçu sa commande distribuée
  /// (`COMPLETED` → `RECEIVED`).
  Future<Order> receive(String id) async {
    final json =
        await _client.post('/orders/$id/receive') as Map<String, dynamic>;
    return Order.fromJson(json);
  }

  /// Annule sa propre commande (uniquement tant qu'elle est `PENDING`).
  Future<Order> cancel(String id) async {
    final json =
        await _client.post('/orders/$id/cancel') as Map<String, dynamic>;
    return Order.fromJson(json);
  }
}
