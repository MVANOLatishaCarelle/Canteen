import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/enums.dart';

class DashboardData {
  DashboardData({
    required this.employeesCount,
    required this.breakfastOrdersToday,
    required this.avocadoOrdersToday,
    required this.pendingToConfirm,
    required this.lunchServedToday,
    required this.consumptionsToday,
    required this.consumptionsAmountToday,
    required this.currency,
  });

  final int employeesCount;
  final int breakfastOrdersToday;
  final int avocadoOrdersToday;
  final int pendingToConfirm;
  final int lunchServedToday;
  final int consumptionsToday;
  final double consumptionsAmountToday;
  final String currency;
}

/// Agrège plusieurs endpoints (employés, commandes du jour, rapport
/// journalier) pour peupler le dashboard Meal Manager — il n'existe pas
/// d'endpoint dédié côté API : `/reports/dashboard` est réservé à l'ADMIN.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;
  DashboardData? data;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    final today = dateOnly(DateTime.now());

    try {
      final employeesFuture = _services.employees.list(limit: 200);
      final breakfastFuture = _services.orders.list(
        orderType: OrderType.breakfast,
        serviceDate: today,
        limit: 200,
      );
      final avocadoFuture = _services.orders.list(
        orderType: OrderType.avocado,
        serviceDate: today,
        limit: 200,
      );
      final dailyReportFuture = _services.reports.daily(on: today);

      final employees = await employeesFuture;
      final breakfastOrders = await breakfastFuture;
      final avocadoOrders = await avocadoFuture;
      final dailyReport = await dailyReportFuture;

      final pending = breakfastOrders
              .where((o) => o.status == OrderStatus.pending)
              .length +
          avocadoOrders.where((o) => o.status == OrderStatus.pending).length;

      data = DashboardData(
        employeesCount: employees.length,
        breakfastOrdersToday: breakfastOrders.where((o) => o.isActive).length,
        avocadoOrdersToday: avocadoOrders.where((o) => o.isActive).length,
        pendingToConfirm: pending,
        lunchServedToday: dailyReport.countFor(BudgetCategory.lunch),
        consumptionsToday: dailyReport.count,
        consumptionsAmountToday: dailyReport.total,
        currency: dailyReport.currency,
      );
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger le tableau de bord.';
      loading = false;
    }

    notifyListeners();
  }
}
