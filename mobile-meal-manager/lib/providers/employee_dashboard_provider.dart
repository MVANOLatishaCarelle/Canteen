import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/budget_status.dart';
import '../models/daily_meal.dart';
import '../models/employee.dart';
import '../models/enums.dart';
import '../models/order.dart';

Order? _firstActive(List<Order> orders) {
  for (final order in orders) {
    if (order.isActive) return order;
  }
  return null;
}

/// Le tableau de bord de l'employé : le repas du midi du jour, ses propres
/// commandes de petit-déjeuner / avocat, et un aperçu de son budget du
/// mois — en lecture seule, les actions (commander, annuler, modifier) se
/// font depuis les onglets dédiés. L'API scope déjà automatiquement
/// `/orders` sur l'utilisateur connecté quand il n'est pas Meal Manager,
/// donc aucun filtre `user_id` n'est nécessaire ici.
class EmployeeDashboardProvider extends ChangeNotifier {
  EmployeeDashboardProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;

  DailyMeal? todayMeal;
  Order? breakfastOrder;
  Order? avocadoOrder;

  /// Nombre de commandes valables du jour, par type.
  int breakfastCount = 0;
  int avocadoCount = 0;

  /// `null` quand le budget n'a pas pu être chargé (ex. aucune fiche employé
  /// associée au compte) — l'accueil se contente alors de ne pas afficher
  /// la tuile, sans faire échouer le reste du tableau de bord.
  BudgetStatus? budget;

  /// La fiche de la personne connectée, pour la saluer par son prénom.
  Employee? profile;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    final today = dateOnly(DateTime.now());

    try {
      final mealFuture = _services.dailyMeals.today();
      final breakfastFuture = _services.orders
          .list(orderType: OrderType.breakfast, serviceDate: today, limit: 10);
      final avocadoFuture = _services.orders
          .list(orderType: OrderType.avocado, serviceDate: today, limit: 10);
      final budgetFuture = _loadBudgetSafely();
      final profileFuture = _loadProfileSafely();

      todayMeal = await mealFuture;
      final breakfasts = await breakfastFuture;
      final avocados = await avocadoFuture;
      breakfastOrder = _firstActive(breakfasts);
      avocadoOrder = _firstActive(avocados);
      breakfastCount = breakfasts.where((o) => o.isActive).length;
      avocadoCount = avocados.where((o) => o.isActive).length;
      budget = await budgetFuture;
      profile = await profileFuture;
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger votre tableau de bord.';
      loading = false;
    }

    notifyListeners();
  }

  Future<Employee?> _loadProfileSafely() async {
    try {
      return await _services.me.myEmployee();
    } catch (_) {
      return null;
    }
  }

  Future<BudgetStatus?> _loadBudgetSafely() async {
    try {
      return await _services.budgets.myStatus();
    } catch (_) {
      return null;
    }
  }
}
