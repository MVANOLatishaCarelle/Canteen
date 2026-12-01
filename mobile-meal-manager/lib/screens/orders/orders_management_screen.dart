import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../providers/orders_with_consumptions_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/day_orders_widgets.dart';
import '../../widgets/live_clock.dart';
import '../../widgets/record_consumption_sheet.dart';

/// Gestion des commandes d'un type (petit-déjeuner ou avocat) : deux
/// sous-onglets, les commandes du jour (filtrables par statut) et les produits
/// consommés — même principe que « Repas ».
class OrdersManagementScreen extends StatefulWidget {
  const OrdersManagementScreen({
    super.key,
    required this.title,
    required this.orderType,
    required this.category,
    required this.emptyOrdersMessage,
  });

  final String title;
  final OrderType orderType;
  final BudgetCategory category;

  /// Affiché quand aucune commande n'existe pour le jour choisi.
  final String emptyOrdersMessage;

  @override
  State<OrdersManagementScreen> createState() => _OrdersManagementScreenState();
}

class _OrdersManagementScreenState extends State<OrdersManagementScreen> {
  late final OrdersWithConsumptionsProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = OrdersWithConsumptionsProvider(
      context.read<ApiServices>(),
      widget.orderType,
      category: widget.category,
    );
    _provider.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.title),
            actions: const [LiveClock()],
            bottom: const TabBar(
              labelColor: AppColors.ember600,
              unselectedLabelColor: AppColors.ink500,
              indicatorColor: AppColors.ember500,
              tabs: [
                Tab(text: 'Commandes'),
                Tab(text: 'Produits consommés'),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _OrdersTab(emptyMessage: widget.emptyOrdersMessage),
              _ConsumptionsTab(category: widget.category),
            ],
          ),
        ),
      ),
    );
  }
}

/// Commandes du jour, avec le filtre par statut juste sous la date.
class _OrdersTab extends StatelessWidget {
  const _OrdersTab({required this.emptyMessage});

  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrdersWithConsumptionsProvider>();

    return RefreshIndicator(
      onRefresh: provider.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          DateNavigator(date: provider.date, onDateChanged: provider.setDate),
          const SizedBox(height: 14),
          // Toujours visible hors chargement/erreur : un filtre actif doit
          // pouvoir être retiré même un jour sans commande.
          if (!provider.loading && provider.error == null) ...[
            OrderStatusFilterBar(provider: provider),
            const SizedBox(height: 14),
          ],
          if (provider.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (provider.error != null)
            InlineErrorCard(message: provider.error!, onRetry: provider.load)
          else if (provider.orders.isEmpty)
            InlineEmptyCard(message: emptyMessage)
          else ...[
            if (provider.statusFilter != null &&
                provider.countFor(provider.statusFilter!) == 0)
              InlineEmptyCard(
                message:
                    'Aucune commande ${provider.statusFilter!.label.toLowerCase()} ce jour-là.',
              ),
            if (provider.showsStatus(OrderStatus.pending))
              OrderStatusGroup(
                title: OrderStatus.pending.groupTitle,
                color: OrderStatus.pending.color,
                orders: provider.pending,
                actionLabel: 'Confirmer',
                onAction: (order) => provider.confirm(order),
                onRefuse: (order) => provider.refuse(order),
                provider: provider,
              ),
            if (provider.showsStatus(OrderStatus.confirmed))
              OrderStatusGroup(
                title: OrderStatus.confirmed.groupTitle,
                color: OrderStatus.confirmed.color,
                orders: provider.confirmed,
                actionLabel: 'Marquer distribué',
                onAction: (order) => provider.complete(order),
                provider: provider,
              ),
            if (provider.showsStatus(OrderStatus.completed))
              OrderStatusGroup(
                title: OrderStatus.completed.groupTitle,
                color: OrderStatus.completed.color,
                orders: provider.completed,
                provider: provider,
              ),
            if (provider.showsStatus(OrderStatus.received))
              OrderStatusGroup(
                title: OrderStatus.received.groupTitle,
                color: OrderStatus.received.color,
                orders: provider.received,
                provider: provider,
              ),
            if (provider.showsStatus(OrderStatus.cancelled))
              OrderStatusGroup(
                title: OrderStatus.cancelled.groupTitle,
                color: OrderStatus.cancelled.color,
                orders: provider.cancelled,
                provider: provider,
              ),
            if (provider.showsStatus(OrderStatus.refused))
              OrderStatusGroup(
                title: OrderStatus.refused.groupTitle,
                color: OrderStatus.refused.color,
                orders: provider.refused,
                provider: provider,
              ),
          ],
        ],
      ),
    );
  }
}

/// Produits consommés le jour choisi, et enregistrement d'une consommation.
class _ConsumptionsTab extends StatelessWidget {
  const _ConsumptionsTab({required this.category});

  final BudgetCategory category;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrdersWithConsumptionsProvider>();

    return RefreshIndicator(
      onRefresh: provider.loadConsumptions,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          DateNavigator(
            date: provider.date,
            onDateChanged: provider.setDate,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Produits consommés',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              TextButton.icon(
                onPressed: () => showRecordConsumptionSheet(
                  context,
                  services: context.read<ApiServices>(),
                  categoryFilter: category,
                  consumedOn: provider.date,
                  onRecorded: provider.loadConsumptions,
                ),
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Enregistrer'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (provider.consumptionsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (provider.consumptionsError != null)
            InlineErrorCard(
                message: provider.consumptionsError!,
                onRetry: provider.loadConsumptions)
          else if (provider.productBreakdown.isEmpty)
            const InlineEmptyCard(
                message: 'Aucune consommation enregistrée pour ce jour.')
          else
            CardContainer(
              child: Column(
                children: [
                  for (var i = 0;
                      i < provider.productBreakdown.length;
                      i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(provider.productBreakdown[i].productName),
                      trailing: Text(
                        '${provider.productBreakdown[i].count}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      subtitle: Text(
                          formatAmount(provider.productBreakdown[i].amount)),
                    ),
                  ],
                  const Divider(height: 1),
                  ListTile(
                    title: const Text('Total',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Text(
                      '${provider.consumptionsCount}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16),
                    ),
                    subtitle: Text(formatAmount(provider.consumptionsAmount)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
