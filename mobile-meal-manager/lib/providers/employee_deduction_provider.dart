import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/format.dart';
import '../models/debt.dart';

/// La dette de l'employé — ce qui sera retenu sur son salaire — pour un mois
/// navigable (précédent / suivant), plus sa consommation du jour même.
/// `GET /me/debt/monthly` ne donne que des totaux déjà arrêtés : pas
/// d'historique dédié côté API, mais naviguer mois par mois couvre le même
/// besoin sans endpoint supplémentaire.
class EmployeeDeductionProvider extends ChangeNotifier {
  EmployeeDeductionProvider(this._services);

  final ApiServices _services;

  late final DateTime _today = dateOnly(DateTime.now());
  late int year = _today.year;
  late int month = _today.month;

  bool loading = true;
  String? error;
  MonthlyDebt? monthly;
  double? todayAmount;

  bool get isCurrentMonth => year == _today.year && month == _today.month;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final monthlyFuture =
          _services.debts.myMonthlyDebt(year: year, month: month);
      final todayFuture = isCurrentMonth
          ? _services.debts.myDailyDebt(dateFrom: _today, dateTo: _today)
          : null;

      monthly = await monthlyFuture;
      todayAmount = todayFuture != null ? (await todayFuture).total : null;
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger vos déductions.';
      loading = false;
    }

    notifyListeners();
  }

  Future<void> setMonth(int newYear, int newMonth) async {
    year = newYear;
    month = newMonth;
    await load();
  }
}
