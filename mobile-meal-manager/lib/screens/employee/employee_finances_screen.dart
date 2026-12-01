import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'employee_budget_screen.dart';
import 'employee_deduction_tab.dart';
import '../../widgets/live_clock.dart';

/// Onglet « Finances » : budget du mois et déduction salariale prévue, en
/// deux sous-onglets — même principe que « Repas » côté Meal Manager
/// (Menus / Produits).
class EmployeeFinancesScreen extends StatelessWidget {
  const EmployeeFinancesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Finances'),
          actions: const [LiveClock()],
          bottom: const TabBar(
            labelColor: AppColors.ember600,
            unselectedLabelColor: AppColors.ink500,
            indicatorColor: AppColors.ember500,
            tabs: [
              Tab(text: 'Budget'),
              Tab(text: 'Déductions'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            EmployeeBudgetTab(),
            EmployeeDeductionTab(),
          ],
        ),
      ),
    );
  }
}
