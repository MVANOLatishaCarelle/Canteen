import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../providers/served_meals_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/day_orders_widgets.dart';
import '../../widgets/period_filter.dart';

/// Sous-onglet « Repas pris » : qui a déjeuné, un jour, une semaine ou un
/// mois donné.
class ServedMealsTab extends StatefulWidget {
  const ServedMealsTab({super.key});

  @override
  State<ServedMealsTab> createState() => _ServedMealsTabState();
}

class _ServedMealsTabState extends State<ServedMealsTab> {
  @override
  void initState() {
    super.initState();
    // Rechargé à chaque ouverture : un repas a pu être servi entre-temps.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ServedMealsProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServedMealsProvider>();
    final count = provider.meals.length;

    return RefreshIndicator(
      onRefresh: provider.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          PeriodFilter(period: provider.period, onChanged: provider.setPeriod),
          const SizedBox(height: 14),
          if (provider.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (provider.error != null)
            InlineErrorCard(message: provider.error!, onRetry: provider.load)
          else if (provider.meals.isEmpty)
            const InlineEmptyCard(
                message: 'Aucun repas pris sur cette période.')
          else ...[
            Row(
              children: [
                Expanded(
                    child: MiniStatCard(label: 'Repas pris', value: '$count')),
                const SizedBox(width: 8),
                Expanded(
                    child: MiniStatCard(
                        label: 'Montant',
                        value: formatAmount(provider.totalAmount))),
              ],
            ),
            for (final group in provider.byDate.entries) ...[
              const SizedBox(height: 16),
              Text('${formatFullDate(group.key)} (${group.value.length})',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 8),
              CardContainer(
                child: Column(
                  children: [
                    for (var i = 0; i < group.value.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        title: Text(group.value[i].employee.fullName,
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            '${group.value[i].employee.employeeCode} · '
                            'enregistré à ${formatTime(group.value[i].createdAt)}',
                            style: const TextStyle(
                                fontSize: 12.5, color: AppColors.ink500)),
                        trailing: Text(formatAmount(group.value[i].amount),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
