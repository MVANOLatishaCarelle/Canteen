import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/enums.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.color});

  factory StatusPill.order(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return StatusPill(label: status.label, color: AppColors.ember500);
      case OrderStatus.confirmed:
        return StatusPill(label: status.label, color: AppColors.leaf600);
      case OrderStatus.completed:
        return const StatusPill(label: 'Distribuée', color: AppColors.ink600);
      case OrderStatus.received:
        return const StatusPill(label: 'Reçue', color: AppColors.leaf700);
      case OrderStatus.cancelled:
        return const StatusPill(label: 'Annulée', color: AppColors.danger);
      case OrderStatus.refused:
        return const StatusPill(
            label: 'Refusée · trop tard', color: AppColors.danger);
    }
  }

  factory StatusPill.meal(MealStatus status) {
    return StatusPill(
      label: status.label,
      color: status == MealStatus.published
          ? AppColors.leaf600
          : AppColors.ember500,
    );
  }

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}
