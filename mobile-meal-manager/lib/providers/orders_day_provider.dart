import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/enums.dart';
import '../models/order.dart';

/// Commandes d'un type donné (petit-déjeuner ou avocat) pour une date : la
/// base commune aux deux écrans de gestion des commandes. Le Meal Manager y
/// confirme et clôture (« distribue ») les commandes des employés.
class OrdersDayProvider extends ChangeNotifier {
  OrdersDayProvider(this.services, this.orderType);

  @protected
  final ApiServices services;
  final OrderType orderType;

  DateTime date = dateOnly(DateTime.now());
  bool loading = true;
  String? error;
  List<Order> orders = [];
  final Set<String> _busyIds = {};

  bool isBusy(String orderId) => _busyIds.contains(orderId);

  /// Commandes d'un statut, par ordre d'arrivée (la plus ancienne d'abord) :
  /// premier commandé, premier servi.
  List<Order> _withStatus(OrderStatus status) =>
      orders.where((o) => o.status == status).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  List<Order> get pending => _withStatus(OrderStatus.pending);
  List<Order> get confirmed => _withStatus(OrderStatus.confirmed);
  List<Order> get completed => _withStatus(OrderStatus.completed);
  List<Order> get received => _withStatus(OrderStatus.received);
  List<Order> get cancelled => _withStatus(OrderStatus.cancelled);
  List<Order> get refused => _withStatus(OrderStatus.refused);
  List<Order> get active => orders.where((o) => o.isActive).toList();

  /// Filtre d'affichage par statut ; `null` = toutes les commandes. Il reste
  /// en place quand on change de jour (ex. ne suivre que « En attente »).
  OrderStatus? statusFilter;

  void setStatusFilter(OrderStatus? status) {
    if (status == statusFilter) return;
    statusFilter = status;
    notifyListeners();
  }

  int countFor(OrderStatus status) =>
      orders.where((o) => o.status == status).length;

  /// Le groupe de ce statut est-il visible avec le filtre courant ?
  bool showsStatus(OrderStatus status) =>
      statusFilter == null || statusFilter == status;

  int get totalQuantityNeeded => active.fold(0, (sum, o) => sum + o.quantity);
  int get distinctEmployees => active.map((o) => o.userId).toSet().length;

  Future<void> setDate(DateTime value) async {
    date = dateOnly(value);
    await load();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      orders = await services.orders
          .list(orderType: orderType, serviceDate: date, limit: 200);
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

  Future<String?> confirm(Order order) =>
      _mutate(order, (id) => services.orders.confirm(id));

  Future<String?> refuse(Order order) =>
      _mutate(order, (id) => services.orders.refuse(id));

  Future<String?> complete(Order order) =>
      _mutate(order, (id) => services.orders.complete(id));

  Future<String?> _mutate(
      Order order, Future<Order> Function(String id) action) async {
    _busyIds.add(order.id);
    notifyListeners();

    String? errorMessage;

    try {
      final updated = await action(order.id);
      final index = orders.indexWhere((o) => o.id == order.id);
      if (index != -1) orders[index] = updated;
    } on ApiException catch (e) {
      errorMessage = e.message;
    } catch (_) {
      errorMessage = "Cette action n'a pas pu être effectuée.";
    }

    _busyIds.remove(order.id);
    notifyListeners();
    return errorMessage;
  }
}
