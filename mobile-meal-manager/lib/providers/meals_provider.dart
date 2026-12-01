import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/daily_meal.dart';
import '../models/enums.dart';

enum MealsFilter { upcoming, drafts, published, all }

/// Liste des repas (menus du midi) et actions de gestion — créer, modifier,
/// publier, supprimer — pour l'onglet « Gestion des repas ».
class MealsProvider extends ChangeNotifier {
  MealsProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;
  List<DailyMeal> meals = [];
  MealsFilter filter = MealsFilter.upcoming;

  /// Le repas du jour — brouillon ou publié, un Meal Manager voit les deux
  /// (`GET /daily-meals/today`) : c'est la mise en avant de « voir le repas
  /// publié » demandée pour cet écran.
  DailyMeal? todayMeal;
  bool todayLoading = true;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    final todayFuture = _loadToday();

    try {
      MealStatus? status;
      DateTime? dateFrom;

      switch (filter) {
        case MealsFilter.upcoming:
          dateFrom = DateTime.now().subtract(const Duration(days: 1));
          break;
        case MealsFilter.drafts:
          status = MealStatus.draft;
          break;
        case MealsFilter.published:
          status = MealStatus.published;
          break;
        case MealsFilter.all:
          break;
      }

      meals = await _services.dailyMeals
          .list(status: status, dateFrom: dateFrom, limit: 100);
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger les repas.';
      loading = false;
    }

    await todayFuture;
    notifyListeners();
  }

  Future<void> _loadToday() async {
    todayLoading = true;

    try {
      todayMeal = await _services.dailyMeals.today();
    } catch (_) {
      todayMeal = null;
    }

    todayLoading = false;
  }

  Future<void> setFilter(MealsFilter value) async {
    if (filter == value) return;
    filter = value;
    await load();
  }

  Future<DailyMeal> create({
    required DateTime serviceDate,
    String? description,
    required List<String> productIds,
  }) async {
    final meal = await _services.dailyMeals.create(
      serviceDate: serviceDate,
      description: description,
      productIds: productIds,
    );
    await load();
    return meal;
  }

  Future<DailyMeal> update(
    String id, {
    DateTime? serviceDate,
    String? description,
    List<String>? productIds,
  }) async {
    final meal = await _services.dailyMeals.update(
      id,
      serviceDate: serviceDate,
      description: description,
      productIds: productIds,
    );
    await load();
    return meal;
  }

  Future<DailyMeal> publish(String id) async {
    final meal = await _services.dailyMeals.publish(id);
    await load();
    return meal;
  }

  Future<void> delete(String id) async {
    await _services.dailyMeals.delete(id);
    await load();
  }
}
