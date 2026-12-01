import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/consumption.dart';
import '../models/enums.dart';
import '../widgets/period_filter.dart';

/// Les déjeuners servis sur une période, vus par le gestionnaire.
class ServedMealsProvider extends ChangeNotifier {
  ServedMealsProvider(this._services);

  final ApiServices _services;

  Period period = Period.today();
  bool loading = true;
  String? error;
  List<Consumption> meals = [];

  double get totalAmount => meals.fold(0, (sum, m) => sum + m.amount);

  /// Les repas regroupés par date, la plus récente d'abord.
  Map<DateTime, List<Consumption>> get byDate {
    final groups = <DateTime, List<Consumption>>{};
    for (final meal in meals) {
      groups.putIfAbsent(meal.consumedOn, () => []).add(meal);
    }
    final dates = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final date in dates) date: groups[date]!};
  }

  /// Seule la dernière demande compte : on peut changer vite de date.
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    loading = true;
    error = null;
    notifyListeners();

    try {
      final loaded = await _services.consumptions.list(
        dateFrom: period.from,
        dateTo: period.to,
        budgetCategory: BudgetCategory.lunch,
        limit: 1000,
      );
      if (request != _request) return;
      meals = loaded;
    } on ApiException catch (e) {
      if (request != _request) return;
      error = e.message;
    } catch (_) {
      if (request != _request) return;
      error = 'Impossible de charger les repas.';
    }

    loading = false;
    notifyListeners();
  }

  Future<void> setPeriod(Period value) async {
    period = value;
    await load();
  }
}
