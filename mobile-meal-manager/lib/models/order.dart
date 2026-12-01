import 'enums.dart';

/// Miroir de `OrderItemResponse` : une ligne de commande (produit + quantité).
class OrderItem {
  OrderItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
    this.lineAmount,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] as String,
      productId: json['product_id'] as String,
      productName: json['product_name'] as String,
      quantity: json['quantity'] as int,
      unitPrice: (json['unit_price'] as num).toDouble(),
      lineAmount: (json['line_amount'] as num?)?.toDouble(),
    );
  }

  final String id;
  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;

  /// Montant facturé une fois la commande distribuée (estimé avant).
  final double? lineAmount;

  double get amount => lineAmount ?? unitPrice * quantity;
}

/// Miroir de `OrderResponse` (app.schemas.order).
class Order {
  Order({
    required this.id,
    required this.userId,
    required this.userEmail,
    this.userName,
    required this.orderType,
    required this.status,
    required this.serviceDate,
    required this.items,
    required this.totalAmount,
    required this.createdAt,
    required this.updatedAt,
    this.note,
    this.confirmedAt,
    this.completedAt,
    this.receivedAt,
    this.cancelledAt,
    this.refusedAt,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      userEmail: json['user_email'] as String,
      userName: json['user_name'] as String?,
      orderType: OrderType.fromApi(json['order_type'] as String),
      status: OrderStatus.fromApi(json['status'] as String),
      serviceDate: DateTime.parse(json['service_date'] as String),
      items: (json['items'] as List<dynamic>)
          .map((item) => OrderItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      totalAmount: (json['total_amount'] as num).toDouble(),
      note: json['note'] as String?,
      confirmedAt: json['confirmed_at'] != null
          ? DateTime.parse(json['confirmed_at'] as String)
          : null,
      completedAt: json['completed_at'] != null
          ? DateTime.parse(json['completed_at'] as String)
          : null,
      receivedAt: json['received_at'] != null
          ? DateTime.parse(json['received_at'] as String)
          : null,
      cancelledAt: json['cancelled_at'] != null
          ? DateTime.parse(json['cancelled_at'] as String)
          : null,
      refusedAt: json['refused_at'] != null
          ? DateTime.parse(json['refused_at'] as String)
          : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String id;
  final String userId;
  final String userEmail;
  final String? userName;

  /// Nom de l'employé, ou son email si son compte n'a pas de nom.
  String get displayName {
    final name = userName?.trim();
    return name == null || name.isEmpty ? userEmail : name;
  }

  final OrderType orderType;
  final OrderStatus status;
  final DateTime serviceDate;
  final List<OrderItem> items;
  final double totalAmount;
  final String? note;
  final DateTime? confirmedAt;
  final DateTime? completedAt;

  /// Quand l'employé a confirmé avoir reçu sa commande distribuée.
  final DateTime? receivedAt;
  final DateTime? cancelledAt;

  /// Quand le gestionnaire a refusé la commande (trop tard).
  final DateTime? refusedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Nombre total d'unités commandées (toutes lignes confondues).
  int get quantity => items.fold(0, (sum, item) => sum + item.quantity);

  bool get isActive =>
      status != OrderStatus.cancelled && status != OrderStatus.refused;
}
