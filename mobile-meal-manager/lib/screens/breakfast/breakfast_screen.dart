import 'package:flutter/material.dart';

import '../../models/enums.dart';
import '../orders/orders_management_screen.dart';

/// Onglet « Petit-déj. » du Meal Manager.
class BreakfastScreen extends StatelessWidget {
  const BreakfastScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const OrdersManagementScreen(
      title: 'Petit-déjeuner',
      orderType: OrderType.breakfast,
      category: BudgetCategory.breakfast,
      emptyOrdersMessage: 'Aucune commande de petit-déjeuner ce jour-là.',
    );
  }
}
