import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/enums.dart';
import '../models/order.dart';

/// Une ligne « libellé ........ montant ».
class PriceRow extends StatelessWidget {
  const PriceRow(
      {super.key, required this.label, this.amount, this.strong = false});

  final String label;

  /// Vide quand rien n'est facturé.
  final String? amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: strong ? 13.5 : 13,
      fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
      color: strong ? AppColors.ink900 : AppColors.ink700,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          if (amount != null) ...[
            const SizedBox(width: 12),
            Text(amount!, style: style),
          ],
        ],
      ),
    );
  }
}

/// Le contenu d'une commande vu par l'employé : chaque produit avec son prix,
/// puis le total. Le total n'est qu'estimé tant que la commande n'est pas
/// distribuée ; une commande annulée ou refusée n'est pas facturée.
class OrderLines extends StatelessWidget {
  const OrderLines({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final billed = order.status == OrderStatus.completed ||
        order.status == OrderStatus.received;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in order.items)
          PriceRow(
            label: '${item.quantity} × ${item.productName}',
            amount: order.isActive ? formatAmount(item.amount) : null,
          ),
        const SizedBox(height: 4),
        if (order.isActive)
          PriceRow(
            label: billed ? 'Total' : 'Total estimé',
            amount: formatAmount(order.totalAmount),
            strong: true,
          )
        else
          const PriceRow(label: 'Non facturée', strong: true),
      ],
    );
  }
}
