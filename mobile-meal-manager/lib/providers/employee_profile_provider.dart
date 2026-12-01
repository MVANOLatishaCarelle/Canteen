import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/employee.dart';

/// La fiche employé du compte connecté (matricule, département, coordonnées).
/// Sans fiche correspondante, l'API renvoie un message explicite (404) qu'on
/// affiche tel quel.
class EmployeeProfileProvider extends ChangeNotifier {
  EmployeeProfileProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;
  Employee? employee;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      employee = await _services.me.myEmployee();
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger votre profil.';
      loading = false;
    }

    notifyListeners();
  }
}
