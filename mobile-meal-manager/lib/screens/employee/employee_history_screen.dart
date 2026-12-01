import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import '../../providers/employee_history_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/day_orders_widgets.dart';
import '../../widgets/live_clock.dart';
import '../../widgets/order_lines.dart';
import '../../widgets/period_filter.dart';
import '../../widgets/status_pill.dart';

/// Historique de l'employé, en trois sous-onglets (repas pris, commandes,
/// consommations) filtrés sur un même jour, semaine ou mois — la même
/// présentation que « Repas » côté gestionnaire.
class EmployeeHistoryScreen extends StatefulWidget {
  const EmployeeHistoryScreen({super.key});

  @override
  State<EmployeeHistoryScreen> createState() => _EmployeeHistoryScreenState();
}

class _EmployeeHistoryScreenState extends State<EmployeeHistoryScreen> {
  late final EmployeeHistoryProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeHistoryProvider(context.read<ApiServices>());
    _provider.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Historique'),
            actions: const [LiveClock()],
            bottom: const TabBar(
              labelColor: AppColors.ember600,
              unselectedLabelColor: AppColors.ink500,
              indicatorColor: AppColors.ember500,
              labelPadding: EdgeInsets.symmetric(horizontal: 4),
              tabs: [
                Tab(text: 'Repas pris'),
                Tab(text: 'Commandes'),
                Tab(text: 'Consommations'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              _PeriodTab(
                content: _lunches,
                emptyMessage: 'Aucun repas pris sur cette période.',
              ),
              _PeriodTab(
                content: _orders,
                emptyMessage: 'Aucune commande sur cette période.',
              ),
              _PeriodTab(
                content: _consumptions,
                emptyMessage:
                    'Aucune consommation enregistrée sur cette période.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ce qu'un sous-onglet affiche : deux chiffres clés, puis des groupes par
/// date.
class _TabContent {
  const _TabContent({required this.stats, required this.groups});

  final List<({String label, String value})> stats;
  final List<_Group> groups;
}

class _Group {
  const _Group({required this.title, required this.rows, this.amount});

  final String title;
  final String? amount;
  final List<Widget> rows;
}

/// Regroupe par jour, le plus récent d'abord.
List<MapEntry<DateTime, List<T>>> _byDate<T>(
    Iterable<T> items, DateTime Function(T item) dateOf) {
  final groups = <DateTime, List<T>>{};
  for (final item in items) {
    groups.putIfAbsent(dateOnly(dateOf(item)), () => []).add(item);
  }
  return groups.entries.toList()..sort((a, b) => b.key.compareTo(a.key));
}

_TabContent _lunches(EmployeeHistoryProvider provider) {
  final lunches = provider.lunches;
  final total = lunches.fold(0.0, (sum, item) => sum + item.amount);

  return _TabContent(
    stats: [
      (label: 'Repas pris', value: '${lunches.length}'),
      (label: 'Montant', value: formatAmount(total)),
    ],
    groups: [
      for (final day in _byDate(lunches, (item) => item.consumedOn))
        _Group(
          title: '${formatFullDate(day.key)} (${day.value.length})',
          rows: [
            for (final lunch in day.value)
              ListTile(
                title: Text(provider.menuOf(lunch) ?? 'Déjeuner',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Enregistré à ${formatTime(lunch.createdAt)}',
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.ink500)),
                trailing: Text(formatAmount(lunch.amount),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ],
        ),
    ],
  );
}

_TabContent _orders(EmployeeHistoryProvider provider) {
  // Seules les commandes distribuées sont facturées.
  final billed = provider.orders
      .where((o) =>
          o.status == OrderStatus.completed || o.status == OrderStatus.received)
      .fold(0.0, (sum, o) => sum + o.totalAmount);

  return _TabContent(
    stats: [
      (label: 'Commandes', value: '${provider.orders.length}'),
      (label: 'Montant facturé', value: formatAmount(billed)),
    ],
    groups: [
      for (final day in _byDate(provider.orders, (o) => o.serviceDate))
        _Group(
          title: '${formatFullDate(day.key)} (${day.value.length})',
          rows: [for (final order in day.value) _OrderTile(order: order)],
        ),
    ],
  );
}

_TabContent _consumptions(EmployeeHistoryProvider provider) {
  final amounts = provider.amounts;
  final currency = amounts?.currency ?? 'BIF';

  return _TabContent(
    stats: [
      (label: 'Consommations', value: '${amounts?.count ?? 0}'),
      (
        label: 'Montant',
        value: formatAmount(amounts?.total ?? 0, currency: currency)
      ),
    ],
    groups: [
      for (final day
          in _byDate(provider.consumptions, (item) => item.consumedOn))
        _Group(
          title: '${formatFullDate(day.key)} (${day.value.length})',
          amount: formatAmount(
              day.value.fold(0.0, (sum, item) => sum + item.amount),
              currency: currency),
          rows: [
            for (final item in day.value)
              ListTile(
                title: Text('${item.quantity} × ${item.label}'),
                trailing: Text(formatAmount(item.amount, currency: currency),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ],
        ),
    ],
  );
}

/// Un sous-onglet : filtre de période, chiffres clés et liste par date.
class _PeriodTab extends StatelessWidget {
  const _PeriodTab({required this.content, required this.emptyMessage});

  final _TabContent Function(EmployeeHistoryProvider provider) content;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EmployeeHistoryProvider>();
    final ready = !provider.loading && provider.error == null;
    final data = ready ? content(provider) : null;

    return RefreshIndicator(
      onRefresh: provider.load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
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
          else if (data!.groups.isEmpty)
            InlineEmptyCard(message: emptyMessage)
          else ...[
            Row(
              children: [
                for (var i = 0; i < data.stats.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: MiniStatCard(
                        label: data.stats[i].label, value: data.stats[i].value),
                  ),
                ],
              ],
            ),
            for (final group in data.groups) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(group.title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  if (group.amount != null)
                    Text(group.amount!,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13)),
                ],
              ),
              const SizedBox(height: 8),
              CardContainer(
                child: Column(
                  children: [
                    for (var i = 0; i < group.rows.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      group.rows[i],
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

/// Une commande : type, heure, statut, produits et prix.
class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    '${order.orderType.label} · ${formatTime(order.createdAt)}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              StatusPill.order(order.status),
            ],
          ),
          const SizedBox(height: 6),
          OrderLines(order: order),
        ],
      ),
    );
  }
}
