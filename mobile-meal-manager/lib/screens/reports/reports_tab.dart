import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/report.dart';
import '../../providers/reports_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/day_orders_widgets.dart';
import '../../widgets/stat_card.dart';

/// Sous-onglet « Rapports » de l'écran Dashboard : le suivi quotidien et les
/// rapports opérationnels du Meal Manager (rapport journalier, par repas,
/// par produit, commandes) — les rapports mensuels et de déduction, plus
/// administratifs, restent réservés à l'app Admin. Le [ReportsProvider] est
/// fourni par l'écran parent.
class ReportsTab extends StatelessWidget {
  const ReportsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ReportsProvider>(
      builder: (context, provider, _) {
        return RefreshIndicator(
          onRefresh: provider.load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              DateNavigator(
                  date: provider.date, onDateChanged: provider.setDate),
              const SizedBox(height: 20),
              if (provider.loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (provider.error != null)
                _ErrorCard(message: provider.error!, onRetry: provider.load)
              else if (provider.report != null)
                _ReportBody(provider: provider, report: provider.report!),
            ],
          ),
        );
      },
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.provider, required this.report});

  final ReportsProvider provider;
  final DailyReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Suivi quotidien',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.05,
          children: [
            StatCard(
              label: 'Employés ayant consommé',
              value: formatNumber(report.employeeCount),
              icon: Icons.how_to_reg_outlined,
              accentColor: AppColors.leaf600,
            ),
            StatCard(
              label: "N'ont pas consommé",
              value: formatNumber(provider.employeesWithoutConsumption),
              icon: Icons.person_off_outlined,
              accentColor: AppColors.ember600,
              footnote: Text(
                  'sur ${formatNumber(provider.activeEmployeesCount)} employés actifs'),
            ),
            StatCard(
              label: 'Repas distribués',
              value: formatNumber(report.count),
              icon: Icons.restaurant_outlined,
              accentColor: AppColors.ink700,
            ),
            StatCard(
              label: 'Montant total',
              value: formatAmount(report.total, currency: report.currency),
              icon: Icons.payments_outlined,
              accentColor: AppColors.ember500,
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Text('Commandes',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child: MiniStatCard(
                    label: 'Total', value: '${provider.ordersSummary.total}')),
            const SizedBox(width: 8),
            Expanded(
                child: MiniStatCard(
                    label: 'Confirmées',
                    value: '${provider.ordersSummary.confirmed}')),
            const SizedBox(width: 8),
            Expanded(
                child: MiniStatCard(
                    label: 'Distribuées',
                    value: '${provider.ordersSummary.completed}')),
            const SizedBox(width: 8),
            Expanded(
                child: MiniStatCard(
                    label: 'Annulées',
                    value: '${provider.ordersSummary.cancelled}')),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.leaf50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.leaf200),
          ),
          child: Row(
            children: [
              const Icon(Icons.eco_outlined,
                  color: AppColors.leaf700, size: 20),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Avocats demandés',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              Text(
                '${provider.avocadoOrdersCount}',
                style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.leaf700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Text('Consommation par repas',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (report.byCategory.isEmpty)
          const _EmptyCard(message: 'Rien de consommé ce jour-là.')
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.ink200),
            ),
            child: Column(
              children: [
                for (final category in BudgetCategory.values)
                  _CategoryBarRow(
                    category: category,
                    total: report.total,
                    entry: report.categoryTotal(category),
                    currency: report.currency,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 24),
        const Text('Consommation par produit',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        if (report.byProduct.isEmpty)
          const _EmptyCard(message: 'Rien de consommé ce jour-là.')
        else
          CardContainer(
            child: Column(
              children: [
                for (var i = 0; i < report.byProduct.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    title: Text(report.byProduct[i].productName),
                    subtitle: Text(report.byProduct[i].budgetCategory.label),
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          formatAmount(report.byProduct[i].amount,
                              currency: report.currency),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${report.byProduct[i].count} vendu${report.byProduct[i].count > 1 ? 's' : ''}',
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.ink500),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _CategoryBarRow extends StatelessWidget {
  const _CategoryBarRow({
    required this.category,
    required this.total,
    required this.entry,
    required this.currency,
  });

  final BudgetCategory category;
  final double total;
  final CategoryTotal entry;
  final String currency;

  static const _colors = {
    BudgetCategory.breakfast: AppColors.ember500,
    BudgetCategory.lunch: AppColors.leaf600,
    BudgetCategory.avocado: AppColors.leaf500,
  };

  @override
  Widget build(BuildContext context) {
    final amount = entry.amount;
    final count = entry.count;
    final fraction =
        total <= 0 ? 0.0 : (amount / total).clamp(0.0, 1.0).toDouble();
    final color = _colors[category] ?? AppColors.ink500;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(category.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13.5)),
              ),
              Text(
                '${formatAmount(amount, currency: currency)} · $count',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: AppColors.ink100,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.ink500)),
    );
  }
}
