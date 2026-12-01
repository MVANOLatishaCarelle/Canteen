import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/consumption.dart';
import '../models/daily_meal.dart';
import '../models/debt.dart';
import '../models/enums.dart';
import '../models/order.dart';
import '../widgets/period_filter.dart';

/// L'historique de l'employé — repas pris, commandes et montants consommés —
/// sur un jour, une semaine ou un mois au choix. `/orders` n'a pas de
/// filtre par plage de dates : on récupère un lot généreux et on filtre
/// côté client par `serviceDate` ; `/daily-meals` et `/me/debt/daily`
/// acceptent directement `date_from`/`date_to`.
class EmployeeHistoryProvider extends ChangeNotifier {
  EmployeeHistoryProvider(this._services);

  final ApiServices _services;

  Period period = Period.today();
  bool loading = true;
  String? error;

  List<Order> orders = [];
  List<DailyMeal> meals = [];
  DailyDebt? amounts;

  /// Le détail des montants : ce qui a réellement été servi sur la période.
  List<Consumption> consumptions = [];

  /// Les déjeuners réellement pris sur la période.
  List<Consumption> get lunches => [
        for (final item in consumptions)
          if (item.budgetCategory == BudgetCategory.lunch) item,
      ];

  /// Composition du menu servi pour ce déjeuner, quand elle est connue.
  String? menuOf(Consumption lunch) {
    for (final meal in meals) {
      if (isSameDay(meal.serviceDate, lunch.consumedOn) &&
          meal.products.isNotEmpty) {
        return meal.products.map((p) => p.name).join(' + ');
      }
    }
    return null;
  }

  /// Seule la dernière demande compte : on peut changer vite de date.
  int _request = 0;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    final request = ++_request;
    final from = period.from;
    final to = period.to;

    try {
      final ordersFuture = _services.orders.list(limit: 200);
      final mealsFuture =
          _services.dailyMeals.list(dateFrom: from, dateTo: to, limit: 100);
      final amountsFuture =
          _services.debts.myDailyDebt(dateFrom: from, dateTo: to);

      final consumptionsFuture =
          _services.debts.myConsumptions(dateFrom: from, dateTo: to);

      final allOrders = await ordersFuture;
      final loadedMeals = await mealsFuture;
      final loadedAmounts = await amountsFuture;
      final loadedConsumptions = await consumptionsFuture;
      if (request != _request) return;

      orders = allOrders
          .where((o) =>
              !o.serviceDate.isBefore(from) && !o.serviceDate.isAfter(to))
          .toList();
      meals = loadedMeals;
      amounts = loadedAmounts;
      consumptions = loadedConsumptions;
      loading = false;
    } on ApiException catch (e) {
      if (request != _request) return;
      error = e.message;
      loading = false;
    } catch (_) {
      if (request != _request) return;
      error = "Impossible de charger l'historique.";
      loading = false;
    }

    notifyListeners();
  }

  Future<void> setPeriod(Period value) async {
    period = value;
    await load();
  }
}
