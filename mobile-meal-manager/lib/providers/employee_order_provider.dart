import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/enums.dart';
import '../models/order.dart';
import '../models/product.dart';

/// Gestion d'une commande employé pour un type donné (petit-déjeuner ou
/// avocat) : menu disponible, commandes du jour (autant que voulu, chacune
/// modifiable et annulable tant qu'elle est `PENDING`), et historique. `/orders` est déjà
/// scopé par l'API sur l'utilisateur connecté pour un rôle EMPLOYEE, donc
/// aucun `user_id` n'est à préciser ici.
class EmployeeOrderProvider extends ChangeNotifier {
  EmployeeOrderProvider(this._services,
      {required this.orderType, required this.category});

  final ApiServices _services;
  final OrderType orderType;
  final BudgetCategory category;

  bool loading = true;
  String? error;
  bool submitting = false;

  List<Product> availableProducts = [];

  /// Commandes du jour encore valables, la plus récente d'abord.
  List<Order> todayOrders = [];
  List<Order> history = [];

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final productsFuture =
          _services.products.list(isAvailable: true, limit: 200);
      final ordersFuture =
          _services.orders.list(orderType: orderType, limit: 30);

      final products = await productsFuture;
      final orders = await ordersFuture;
      final today = dateOnly(DateTime.now());

      availableProducts =
          products.where((p) => p.budgetCategory == category).toList();
      history = orders;
      todayOrders = [
        for (final order in orders)
          if (order.isActive && isSameDay(order.serviceDate, today)) order,
      ];
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger les commandes.';
      loading = false;
    }

    notifyListeners();
  }

  /// [quantities] : la quantité voulue de chaque produit choisi.
  Future<String?> placeOrder({
    required Map<String, int> quantities,
    String? note,
  }) async {
    submitting = true;
    notifyListeners();

    String? errorMessage;

    try {
      final created = await _services.orders.create(
        orderType: orderType,
        serviceDate: dateOnly(DateTime.now()),
        items: [
          for (final entry in quantities.entries)
            (productId: entry.key, quantity: entry.value)
        ],
        note: note,
      );
      todayOrders = [created, ...todayOrders];
      history = [created, ...history];
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = "Impossible d'enregistrer la commande.";
    }

    submitting = false;
    notifyListeners();
    return errorMessage;
  }

  /// Répercute la nouvelle version d'une commande dans les deux listes.
  void _replace(Order updated) {
    todayOrders = [
      for (final order in todayOrders)
        if (order.id != updated.id) order else if (updated.isActive) updated,
    ];
    history = [
      for (final order in history)
        if (order.id == updated.id) updated else order,
    ];
  }

  Future<String?> updateOrder(Order order,
      {required Map<String, int> quantities, String? note}) async {
    submitting = true;
    notifyListeners();

    String? errorMessage;

    try {
      // Les lignes gardent leurs produits ; chacune a sa propre quantité.
      final updated = await _services.orders.update(
        order.id,
        items: [
          for (final item in order.items)
            (
              productId: item.productId,
              quantity: quantities[item.productId] ?? item.quantity,
            ),
        ],
        note: note,
      );
      _replace(updated);
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'Impossible de modifier la commande.';
    }

    submitting = false;
    notifyListeners();
    return errorMessage;
  }

  /// Identifiant de la commande dont la réception est en cours d'envoi.
  String? receivingId;

  /// L'employé confirme avoir bien reçu cette commande distribuée.
  Future<String?> receiveOrder(Order order) async {
    if (receivingId != null) return null;

    receivingId = order.id;
    notifyListeners();

    String? errorMessage;

    try {
      _replace(await _services.orders.receive(order.id));
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = 'Impossible de confirmer la réception.';
    }

    receivingId = null;
    notifyListeners();
    return errorMessage;
  }

  Future<String?> cancelOrder(Order order) async {
    submitting = true;
    notifyListeners();

    String? errorMessage;

    try {
      _replace(await _services.orders.cancel(order.id));
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = "Impossible d'annuler la commande.";
    }

    submitting = false;
    notifyListeners();
    return errorMessage;
  }
}
