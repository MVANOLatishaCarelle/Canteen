import 'package:flutter/material.dart';

import '../../widgets/lazy_indexed_stack.dart';
import 'employee_finances_screen.dart';
import 'employee_history_screen.dart';
import 'employee_home_screen.dart';
import 'employee_meal_screen.dart';
import 'employee_orders_home_screen.dart';

/// Coquille de l'espace Employé : accueil, menu du jour, commandes
/// (petit-déjeuner / avocat), finances (budget / déductions) et historique.
class EmployeeShell extends StatefulWidget {
  const EmployeeShell({super.key});

  @override
  State<EmployeeShell> createState() => _EmployeeShellState();
}

class _EmployeeShellState extends State<EmployeeShell> {
  int _index = 0;

  static const _screens = [
    EmployeeHomeScreen(),
    EmployeeMealScreen(),
    EmployeeOrdersHomeScreen(),
    EmployeeFinancesScreen(),
    EmployeeHistoryScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LazyIndexedStack(index: _index, children: _screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (value) => setState(() => _index = value),
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined), label: 'Accueil'),
          BottomNavigationBarItem(
              icon: Icon(Icons.lunch_dining_outlined), label: 'Repas'),
          BottomNavigationBarItem(
              icon: Icon(Icons.shopping_bag_outlined), label: 'Commandes'),
          BottomNavigationBarItem(
              icon: Icon(Icons.pie_chart_outline), label: 'Finances'),
          BottomNavigationBarItem(
              icon: Icon(Icons.history), label: 'Historique'),
        ],
      ),
    );
  }
}
