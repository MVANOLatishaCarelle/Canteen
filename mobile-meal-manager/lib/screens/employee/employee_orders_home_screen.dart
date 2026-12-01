import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/enums.dart';
import 'employee_order_screen.dart';
import '../../widgets/live_clock.dart';

/// Onglet « Commandes » : petit-déjeuner et avocat, en deux sous-onglets —
/// même principe que « Repas » côté Meal Manager (Menus / Produits).
class EmployeeOrdersHomeScreen extends StatelessWidget {
  const EmployeeOrdersHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Commandes'),
          actions: const [LiveClock()],
          bottom: const TabBar(
            labelColor: AppColors.ember600,
            unselectedLabelColor: AppColors.ink500,
            indicatorColor: AppColors.ember500,
            tabs: [
              Tab(text: 'Petit-déjeuner'),
              Tab(text: 'Avocat'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            EmployeeOrderTab(
              orderType: OrderType.breakfast,
              category: BudgetCategory.breakfast,
              formTitle: 'Commander mon petit-déjeuner',
              emptyProductsMessage:
                  'Aucun produit de petit-déjeuner disponible pour le moment.',
              emptyHistoryMessage:
                  'Aucune commande de petit-déjeuner pour le moment.',
            ),
            EmployeeOrderTab(
              orderType: OrderType.avocado,
              category: BudgetCategory.avocado,
              formTitle: 'Commander mon avocat',
              emptyProductsMessage: 'Aucun avocat disponible pour le moment.',
              emptyHistoryMessage: "Aucune commande d'avocat pour le moment.",
            ),
          ],
        ),
      ),
    );
  }
}
