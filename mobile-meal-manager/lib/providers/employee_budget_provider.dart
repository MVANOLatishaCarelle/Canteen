import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/budget_status.dart';

/// Le budget mensuel de l'employé — résolu côté API à partir du compte
/// connecté (`GET /me/budget-status`). Si aucune fiche employé n'y est
/// associée, l'API renvoie un message explicite que l'on affiche tel quel.
///
/// C'est l'employé qui fixe ses plafonds : pour le mois en cours et les mois
/// à venir ; un mois écoulé reste consultable mais n'est plus modifiable.
class EmployeeBudgetProvider extends ChangeNotifier {
  EmployeeBudgetProvider(this._services);

  final ApiServices _services;
  final DateTime _today = DateTime.now();

  late int year = _today.year;
  late int month = _today.month;

  bool loading = true;
  String? error;
  BudgetStatus? status;

  /// Mois en cours ou à venir : les plafonds peuvent encore être fixés.
  bool get isEditable => year * 12 + month >= _today.year * 12 + _today.month;

  bool get isCurrentMonth => year == _today.year && month == _today.month;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    final requestedYear = year;
    final requestedMonth = month;

    try {
      final result = await _services.budgets
          .myStatus(year: requestedYear, month: requestedMonth);
      // Un changement de mois pendant le chargement : la réponse est périmée.
      if (requestedYear != year || requestedMonth != month) return;
      status = result;
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger votre budget.';
      loading = false;
    }

    notifyListeners();
  }

  Future<void> setMonth(int newYear, int newMonth) async {
    year = newYear;
    month = newMonth;
    status = null;
    await load();
  }

  /// Enregistre les plafonds du mois affiché puis recharge le budget. Lève
  /// une [ApiException] avec le message de l'API en cas de refus.
  Future<void> saveLimits({
    required double breakfastLimit,
    required double lunchLimit,
    required double avocadoLimit,
    double? globalLimit,
  }) async {
    await _services.budgets.setMine(
      year: year,
      month: month,
      breakfastLimit: breakfastLimit,
      lunchLimit: lunchLimit,
      avocadoLimit: avocadoLimit,
      globalLimit: globalLimit,
    );
    await load();
  }
}
