import 'package:flutter/material.dart';

import '../widgets/lazy_indexed_stack.dart';
import 'avocado/avocado_screen.dart';
import 'breakfast/breakfast_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'employees/employees_list_screen.dart';
import 'meals/meals_home_screen.dart';

/// Coquille de l'application Meal Manager : navigation par onglets entre le
/// dashboard, la gestion des repas, du petit-déjeuner, des avocats et des
/// employés.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

  static const _screens = [
    DashboardScreen(),
    MealsHomeScreen(),
    BreakfastScreen(),
    AvocadoScreen(),
    EmployeesListScreen(),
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
              icon: Icon(Icons.space_dashboard_outlined), label: 'Dashboard'),
          BottomNavigationBarItem(
              icon: Icon(Icons.restaurant_menu_outlined), label: 'Repas'),
          BottomNavigationBarItem(
              icon: Icon(Icons.free_breakfast_outlined), label: 'Petit-déj.'),
          BottomNavigationBarItem(
              icon: Icon(Icons.eco_outlined), label: 'Avocats'),
          BottomNavigationBarItem(
              icon: Icon(Icons.people_outline), label: 'Employés'),
        ],
      ),
    );
  }
}
