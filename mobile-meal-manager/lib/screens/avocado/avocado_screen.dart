import 'package:flutter/material.dart';

import '../../models/enums.dart';
import '../orders/orders_management_screen.dart';

/// Onglet « Avocats » du Meal Manager.
class AvocadoScreen extends StatelessWidget {
  const AvocadoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const OrdersManagementScreen(
      title: "Commandes d'avocat",
      orderType: OrderType.avocado,
      category: BudgetCategory.avocado,
      emptyOrdersMessage: "Aucune commande d'avocat ce jour-là.",
    );
  }
}
