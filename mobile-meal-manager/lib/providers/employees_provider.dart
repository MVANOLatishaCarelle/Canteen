import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../models/employee.dart';

enum EmployeesFilter { all, active, inactive }

/// Recherche et liste des employés — un accès en lecture seule pour le Meal
/// Manager : la création, la modification et la suppression restent une
/// responsabilité de l'Admin.
class EmployeesProvider extends ChangeNotifier {
  EmployeesProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;
  List<Employee> employees = [];
  String query = '';
  EmployeesFilter filter = EmployeesFilter.all;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      employees = await _services.employees.list(
        search: query.trim().isEmpty ? null : query.trim(),
        isActive: switch (filter) {
          EmployeesFilter.all => null,
          EmployeesFilter.active => true,
          EmployeesFilter.inactive => false,
        },
        limit: 200,
      );
      loading = false;
    } on ApiException catch (e) {
      error = e.message;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger les employés.';
      loading = false;
    }

    notifyListeners();
  }

  Future<void> setQuery(String value) async {
    query = value;
    await load();
  }

  Future<void> setFilter(EmployeesFilter value) async {
    if (filter == value) return;
    filter = value;
    await load();
  }
}
