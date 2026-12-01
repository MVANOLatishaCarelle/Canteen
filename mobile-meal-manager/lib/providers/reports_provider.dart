import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/enums.dart';
import '../models/report.dart';

/// Répartition des commandes (petit-déjeuner + avocat) d'une journée, tous
/// statuts confondus.
class OrdersSummary {
  OrdersSummary({
    required this.total,
    required this.pending,
    required this.confirmed,
    required this.completed,
    required this.cancelled,
  });

  final int total;
  final int pending;
  final int confirmed;
  final int completed;
  final int cancelled;
}

/// Le rapport journalier du Meal Manager : suivi quotidien (18) et rapports
/// opérationnels (19). Compose `/reports/daily` avec les effectifs actifs et
/// les commandes du jour — les rapports mensuels et de déduction restent une
/// vue Admin, volontairement absente ici.
class ReportsProvider extends ChangeNotifier {
  ReportsProvider(this._services);

  final ApiServices _services;

  DateTime date = dateOnly(DateTime.now());
  bool loading = true;
  String? error;

  DailyReport? report;
  int activeEmployeesCount = 0;
  int avocadoOrdersCount = 0;
  OrdersSummary ordersSummary = OrdersSummary(
      total: 0, pending: 0, confirmed: 0, completed: 0, cancelled: 0);

  /// Employés actifs n'ayant rien consommé ce jour-là — jamais négatif :
  /// un employé peut consommer plusieurs fois, `employeeCount` du rapport
  /// journalier compte déjà chaque employé une seule fois.
  int get employeesWithoutConsumption {
    if (report == null) return 0;
    final diff = activeEmployeesCount - report!.employeeCount;
    return diff < 0 ? 0 : diff;
  }

  Future<void> setDate(DateTime value) async {
    date = dateOnly(value);
    await load();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final reportFuture = _services.reports.daily(on: date);
      final employeesFuture =
          _services.employees.list(isActive: true, limit: 200);
      final breakfastFuture = _services.orders
          .list(orderType: OrderType.breakfast, serviceDate: date, limit: 200);
      final avocadoFuture = _services.orders
          .list(orderType: OrderType.avocado, serviceDate: date, limit: 200);

      final dailyReport = await reportFuture;
      final employees = await employeesFuture;
      final breakfastOrders = await breakfastFuture;
      final avocadoOrders = await avocadoFuture;
      final allOrders = [...breakfastOrders, ...avocadoOrders];

      report = dailyReport;
      activeEmployeesCount = employees.length;
      avocadoOrdersCount = avocadoOrders.where((o) => o.isActive).length;
      ordersSummary = OrdersSummary(
        total: allOrders.where((o) => o.isActive).length,
        pending: allOrders.where((o) => o.status == OrderStatus.pending).length,
        confirmed:
            allOrders.where((o) => o.status == OrderStatus.confirmed).length,
        // Une commande reçue a forcément été distribuée.
        completed: allOrders
            .where((o) =>
                o.status == OrderStatus.completed ||
                o.status == OrderStatus.received)
            .length,
        cancelled:
            allOrders.where((o) => o.status == OrderStatus.cancelled).length,
      );
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger le rapport.';
      loading = false;
    }

    notifyListeners();
  }
}
