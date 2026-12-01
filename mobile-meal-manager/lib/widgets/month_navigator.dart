import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';

/// Sélecteur de mois (précédent / suivant), sur le même principe que
/// [DateNavigator] mais à la granularité du mois — pour parcourir un
/// historique mensuel (déductions, par exemple).
class MonthNavigator extends StatelessWidget {
  const MonthNavigator(
      {super.key,
      required this.year,
      required this.month,
      required this.onChanged});

  final int year;
  final int month;
  final void Function(int year, int month) onChanged;

  void _shift(int delta) {
    final total = year * 12 + (month - 1) + delta;
    onChanged(total ~/ 12, total % 12 + 1);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Row(
        children: [
          IconButton(
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _shift(-1)),
          Expanded(
            child: Center(
              child: Text(monthLabel(year, month),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton(
              icon: const Icon(Icons.chevron_right),
              onPressed: () => _shift(1)),
        ],
      ),
    );
  }
}
