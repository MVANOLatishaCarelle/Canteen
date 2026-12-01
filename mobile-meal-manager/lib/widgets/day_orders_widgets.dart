import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/enums.dart';
import '../models/order.dart';
import '../providers/orders_day_provider.dart';
import 'card_container.dart';
import 'limit_alert.dart';
import 'status_pill.dart';

/// Sélecteur de date (jour précédent / suivant / calendrier) partagé par les
/// écrans « Petit-déjeuner », « Avocat » et « Rapports ».
class DateNavigator extends StatelessWidget {
  const DateNavigator(
      {super.key, required this.date, required this.onDateChanged});

  final DateTime date;
  final ValueChanged<DateTime> onDateChanged;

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
            onPressed: () =>
                onDateChanged(date.subtract(const Duration(days: 1))),
          ),
          Expanded(
            child: InkWell(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 30)),
                );
                if (picked != null) onDateChanged(picked);
              },
              child: Center(
                child: Text(
                  formatLongDate(date),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => onDateChanged(date.add(const Duration(days: 1))),
          ),
        ],
      ),
    );
  }
}

class MiniStatCard extends StatelessWidget {
  const MiniStatCard({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Column(
        children: [
          Text(value,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, color: AppColors.ink500)),
        ],
      ),
    );
  }
}

/// Couleur et titre de groupe d'un statut de commande, communs aux filtres et
/// aux groupes de la liste.
extension OrderStatusDisplay on OrderStatus {
  Color get color {
    switch (this) {
      case OrderStatus.pending:
        return AppColors.ember500;
      case OrderStatus.confirmed:
        return AppColors.leaf600;
      case OrderStatus.completed:
        return AppColors.ink600;
      case OrderStatus.received:
        return AppColors.leaf700;
      case OrderStatus.cancelled:
      case OrderStatus.refused:
        return AppColors.danger;
    }
  }

  /// « En attente », « Confirmées », « Distribuées », « Annulées ».
  String get groupTitle {
    switch (this) {
      case OrderStatus.pending:
        return 'En attente';
      case OrderStatus.confirmed:
        return 'Confirmées';
      case OrderStatus.completed:
        return 'Distribuées';
      case OrderStatus.received:
        return 'Reçues';
      case OrderStatus.cancelled:
        return 'Annulées';
      case OrderStatus.refused:
        return 'Refusées';
    }
  }
}

/// Filtres par statut au-dessus d'une liste de commandes : « Toutes », puis
/// un filtre par statut avec son nombre de commandes du jour.
class OrderStatusFilterBar extends StatelessWidget {
  const OrderStatusFilterBar({super.key, required this.provider});

  final OrdersDayProvider provider;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _StatusFilterChip(
            label: 'Toutes',
            count: provider.orders.length,
            color: AppColors.ember600,
            selected: provider.statusFilter == null,
            onSelected: () => provider.setStatusFilter(null),
          ),
          for (final status in OrderStatus.values) ...[
            const SizedBox(width: 8),
            _StatusFilterChip(
              label: status.groupTitle,
              count: provider.countFor(status),
              color: status.color,
              showDot: true,
              selected: provider.statusFilter == status,
              onSelected: () => provider.setStatusFilter(status),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusFilterChip extends StatelessWidget {
  const _StatusFilterChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onSelected,
    this.showDot = false,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onSelected;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      selectedColor: color.withValues(alpha: 0.14),
      backgroundColor: AppColors.ink100,
      side: selected
          ? BorderSide(color: color.withValues(alpha: 0.45))
          : BorderSide.none,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(label),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: selected ? color : AppColors.ink400,
            ),
          ),
        ],
      ),
      labelStyle: TextStyle(
        color: selected ? color : AppColors.ink600,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

/// Un groupe de commandes partageant le même statut (En attente, Confirmées…)
/// avec, si `actionLabel` est fourni, un bouton d'action par ligne.
class OrderStatusGroup extends StatelessWidget {
  const OrderStatusGroup({
    super.key,
    required this.title,
    required this.color,
    required this.orders,
    required this.provider,
    this.actionLabel,
    this.onAction,
    this.onRefuse,
  });

  final String title;
  final Color color;
  final List<Order> orders;
  final OrdersDayProvider provider;
  final String? actionLabel;
  final Future<String?> Function(Order order)? onAction;

  /// Si fourni, chaque ligne propose « Refuser : trop tard ».
  final Future<String?> Function(Order order)? onRefuse;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text('$title (${orders.length})',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13)),
            ],
          ),
          const SizedBox(height: 8),
          CardContainer(
            child: Column(
              children: [
                for (var i = 0; i < orders.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  OrderListTile(
                    key: ValueKey(orders[i].id),
                    order: orders[i],
                    busy: provider.isBusy(orders[i].id),
                    actionLabel: actionLabel,
                    onAction: onAction,
                    onRefuse: onRefuse,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Heure de la commande : « Commandée à 07:42 » (le statut est déjà indiqué
/// par le groupe et la pastille). La date s'ajoute si la commande n'a pas été
/// passée le jour du service (ex. la veille au soir).
String orderTimeline(Order order) {
  final placed = order.createdAt.toLocal();
  final time = formatTime(placed);

  return isSameDay(placed, order.serviceDate)
      ? 'Commandée à $time'
      : 'Commandée le ${formatShortDate(placed)} à $time';
}

/// Nombre de produits montrés avant de replier le reste derrière un bouton.
const int kOrderItemsPreview = 2;

class OrderListTile extends StatefulWidget {
  const OrderListTile(
      {super.key,
      required this.order,
      required this.busy,
      this.actionLabel,
      this.onAction,
      this.onRefuse});

  final Order order;
  final bool busy;
  final String? actionLabel;
  final Future<String?> Function(Order order)? onAction;
  final Future<String?> Function(Order order)? onRefuse;

  @override
  State<OrderListTile> createState() => _OrderListTileState();
}

class _OrderListTileState extends State<OrderListTile> {
  bool _expanded = false;

  /// Demande confirmation (le refus est définitif), puis refuse la commande.
  Future<void> _refuse() async {
    final order = widget.order;
    final onRefuse = widget.onRefuse!;
    // La ligne change de groupe après le refus : on garde le messager avant.
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Refuser cette commande ?'),
        content: Text('La commande de ${order.displayName} sera refusée '
            "parce qu'il est trop tard. Ce choix est définitif."),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Non')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Oui, refuser',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final error = await onRefuse(order);
    messenger.showSnackBar(
        SnackBar(content: Text(error ?? 'Commande refusée : trop tard.')));
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final items = order.items;
    final hasMore = items.length > kOrderItemsPreview;
    final shown =
        _expanded || !hasMore ? items : items.take(kOrderItemsPreview).toList();
    final hidden = items.length - kOrderItemsPreview;
    final note = order.note?.trim() ?? '';

    return ListTile(
      title: Text(order.displayName,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(Icons.schedule, size: 13, color: AppColors.ink500),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  orderTimeline(order),
                  style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.ink700,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final item in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 1),
              child: Text('${item.quantity} × ${item.productName}',
                  style: const TextStyle(fontSize: 12.5)),
            ),
          if (hasMore)
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _expanded
                          ? 'Réduire la liste'
                          : 'Voir $hidden autre${hidden > 1 ? 's' : ''} '
                              'produit${hidden > 1 ? 's' : ''}',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ember600),
                    ),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: AppColors.ember600,
                    ),
                  ],
                ),
              ),
            ),
          if (note.isNotEmpty)
            Text(note,
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.ink500)),
          if (widget.onRefuse != null) ...[
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: widget.busy ? null : _refuse,
              icon: const Icon(Icons.block, size: 16),
              label: const Text('Refuser : trop tard'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: const BorderSide(color: AppColors.danger),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ],
      ),
      trailing: widget.busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.4))
          : widget.actionLabel != null && widget.onAction != null
              ? TextButton(
                  onPressed: () async {
                    final error = await widget.onAction!(order);
                    if (error == null || !context.mounted) return;
                    if (isLimitError(error)) {
                      await showLimitDialog(context, error);
                    } else {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(error)));
                    }
                  },
                  child: Text(widget.actionLabel!),
                )
              : StatusPill.order(order.status),
    );
  }
}

class InlineErrorCard extends StatelessWidget {
  const InlineErrorCard(
      {super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Column(
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
        ],
      ),
    );
  }
}

class InlineEmptyCard extends StatelessWidget {
  const InlineEmptyCard({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.ink200),
      ),
      child: Text(message,
          style: const TextStyle(color: AppColors.ink500),
          textAlign: TextAlign.center),
    );
  }
}
