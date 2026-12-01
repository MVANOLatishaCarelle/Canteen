import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../providers/employee_order_provider.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/card_container.dart';
import '../../widgets/limit_alert.dart';
import '../../widgets/order_lines.dart';
import '../../widgets/status_pill.dart';

/// Commande employé pour un type donné (petit-déjeuner ou avocat) : menu,
/// commandes du jour (en créer plusieurs, modifier ou annuler celles en
/// attente) et historique. Les deux écrans ne diffèrent que par leurs libellés.
///
/// Version complète (Scaffold + AppBar), pour un accès direct depuis
/// l'accueil. Pour l'embarquer sous un `TabBar` (onglet « Commandes »), voir
/// [EmployeeOrderTab].
class EmployeeOrderScreen extends StatelessWidget {
  const EmployeeOrderScreen({
    super.key,
    required this.title,
    required this.orderType,
    required this.category,
    required this.formTitle,
    required this.emptyProductsMessage,
    required this.emptyHistoryMessage,
  });

  final String title;
  final OrderType orderType;
  final BudgetCategory category;
  final String formTitle;
  final String emptyProductsMessage;
  final String emptyHistoryMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmployeeOrderTab(
        orderType: orderType,
        category: category,
        formTitle: formTitle,
        emptyProductsMessage: emptyProductsMessage,
        emptyHistoryMessage: emptyHistoryMessage,
      ),
    );
  }
}

/// Le contenu de [EmployeeOrderScreen], sans Scaffold ni AppBar — pensé pour
/// être embarqué comme onglet d'un `TabBarView`.
class EmployeeOrderTab extends StatefulWidget {
  const EmployeeOrderTab({
    super.key,
    required this.orderType,
    required this.category,
    required this.formTitle,
    required this.emptyProductsMessage,
    required this.emptyHistoryMessage,
  });

  final OrderType orderType;
  final BudgetCategory category;
  final String formTitle;
  final String emptyProductsMessage;
  final String emptyHistoryMessage;

  @override
  State<EmployeeOrderTab> createState() => _EmployeeOrderTabState();
}

class _EmployeeOrderTabState extends State<EmployeeOrderTab> {
  late final EmployeeOrderProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeOrderProvider(
      context.read<ApiServices>(),
      orderType: widget.orderType,
      category: widget.category,
    );
    _provider.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<EmployeeOrderProvider>(
        builder: (context, provider, _) {
          return RefreshIndicator(
            onRefresh: provider.load,
            child: AsyncStateView(
              loading: provider.loading,
              error: provider.error,
              onRetry: provider.load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  _OrderSection(
                    provider: provider,
                    formTitle: widget.formTitle,
                    emptyProductsMessage: widget.emptyProductsMessage,
                  ),
                  const SizedBox(height: 28),
                  const Text('Historique',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (provider.history.isEmpty)
                    _InfoCard(message: widget.emptyHistoryMessage)
                  else
                    CardContainer(
                      child: Column(
                        children: [
                          for (var i = 0; i < provider.history.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _HistoryTile(order: provider.history[i]),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrderSection extends StatefulWidget {
  const _OrderSection(
      {required this.provider,
      required this.formTitle,
      required this.emptyProductsMessage});

  final EmployeeOrderProvider provider;
  final String formTitle;
  final String emptyProductsMessage;

  @override
  State<_OrderSection> createState() => _OrderSectionState();
}

class _OrderSectionState extends State<_OrderSection> {
  /// Produits choisis et quantité de chacun.
  final Map<String, int> _quantities = {};
  final _noteController = TextEditingController();

  /// Commande en cours de modification, le cas échéant.
  Order? _editing;

  /// Formulaire ouvert pour une commande de plus.
  bool _addingNew = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  double get _estimatedAmount {
    return widget.provider.availableProducts
        .fold(0.0, (sum, p) => sum + (p.price ?? 0) * (_quantities[p.id] ?? 0));
  }

  /// Montant estimé d'une commande en cours de modification.
  double _estimatedEdit(Order order) {
    return order.items.fold(
        0.0,
        (sum, item) =>
            sum +
            item.unitPrice * (_quantities[item.productId] ?? item.quantity));
  }

  /// Affiche le refus sous le formulaire ; un plafond dépassé ouvre en plus
  /// une boîte de dialogue, impossible à manquer.
  Future<void> _showError(String error) async {
    setState(() => _error = error);
    if (isLimitError(error)) await showLimitDialog(context, error);
  }

  void _resetForm() {
    _quantities.clear();
    _noteController.clear();
    _error = null;
  }

  void _startEditing(Order order) {
    setState(() {
      _resetForm();
      _editing = order;
      _addingNew = false;
      for (final item in order.items) {
        _quantities[item.productId] = item.quantity;
      }
      _noteController.text = order.note ?? '';
    });
  }

  void _stopEditing() {
    setState(() {
      _resetForm();
      _editing = null;
    });
  }

  Future<void> _submitNew() async {
    if (_quantities.isEmpty) {
      setState(() => _error = 'Choisissez au moins un produit.');
      return;
    }

    setState(() => _error = null);

    final error =
        await widget.provider.placeOrder(quantities: Map.of(_quantities));

    if (!mounted) return;

    if (error != null) {
      await _showError(error);
      return;
    }

    setState(() {
      _resetForm();
      _addingNew = false;
    });
  }

  Future<void> _submitEdit() async {
    setState(() => _error = null);

    final error = await widget.provider.updateOrder(
      _editing!,
      quantities: Map.of(_quantities),
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
    );

    if (!mounted) return;

    if (error != null) {
      await _showError(error);
      return;
    }

    _stopEditing();
  }

  Future<void> _cancel(Order order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cette commande ?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Non')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Oui, annuler',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final error = await widget.provider.cancelOrder(order);
    if (error != null && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = widget.provider.todayOrders;

    if (_editing != null) return _buildEditForm();
    if (orders.isEmpty) return _buildCreateForm();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final order in orders) ...[
          _buildOrderSummary(order),
          const SizedBox(height: 12),
        ],
        if (_addingNew) ...[
          _buildCreateForm(),
          TextButton(
            onPressed: () => setState(() {
              _resetForm();
              _addingNew = false;
            }),
            child: const Text('Fermer'),
          ),
        ] else
          ElevatedButton.icon(
            onPressed: () => setState(() {
              _resetForm();
              _addingNew = true;
            }),
            icon: const Icon(Icons.add),
            label: const Text('Nouvelle commande'),
          ),
      ],
    );
  }

  Widget _buildOrderSummary(Order order) {
    return CardContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    widget.provider.todayOrders.length > 1
                        ? 'Commande de ${formatTime(order.createdAt.toLocal())}'
                        : 'Votre commande du jour',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              StatusPill.order(order.status),
            ],
          ),
          const SizedBox(height: 10),
          OrderLines(order: order),
          if (order.note != null && order.note!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(order.note!,
                style: const TextStyle(color: AppColors.ink500, fontSize: 13)),
          ],
          if (order.status == OrderStatus.pending) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                      onPressed: () => _startEditing(order),
                      child: const Text('Modifier')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: widget.provider.submitting
                        ? null
                        : () => _cancel(order),
                    style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.danger)),
                    child: const Text('Annuler',
                        style: TextStyle(color: AppColors.danger)),
                  ),
                ),
              ],
            ),
          ] else if (order.status == OrderStatus.completed) ...[
            const SizedBox(height: 10),
            const Text(
              'Votre commande vous a été remise. Confirmez-le pour la clôturer.',
              style: TextStyle(color: AppColors.ink500, fontSize: 13),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: widget.provider.receivingId != null
                    ? null
                    : () => _confirmReceipt(context, widget.provider, order),
                icon: widget.provider.receivingId == order.id
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.4, color: Colors.white))
                    : const Icon(Icons.check_circle_outline),
                label: const Text("J'ai bien reçu ma commande"),
              ),
            ),
          ] else if (order.status == OrderStatus.received) ...[
            const SizedBox(height: 10),
            Text(
              order.receivedAt != null
                  ? 'Réception confirmée à ${formatTime(order.receivedAt!)}.'
                  : 'Réception confirmée.',
              style: const TextStyle(color: AppColors.leaf700, fontSize: 13),
            ),
          ] else ...[
            // Les commandes annulées ou refusées sont écartées dès le
            // chargement : reste CONFIRMED.
            const SizedBox(height: 10),
            const Text(
              'Annulation impossible après confirmation.',
              style: TextStyle(color: AppColors.ink400, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEditForm() {
    final order = _editing!;

    return CardContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Modifier ma commande',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 14),
          for (final item in order.items) ...[
            _QuantityStepper(
              label: item.productName,
              quantity: _quantities[item.productId] ?? item.quantity,
              onChanged: (value) =>
                  setState(() => _quantities[item.productId] = value),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 6),
          _EstimatedAmount(amount: _estimatedEdit(order)),
          const SizedBox(height: 14),
          TextField(
            controller: _noteController,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Note'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            ErrorBanner(message: _error!),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.provider.submitting ? null : _stopEditing,
                  child: const Text('Annuler la modification'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: widget.provider.submitting ? null : _submitEdit,
                  child: widget.provider.submitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: Colors.white),
                        )
                      : const Text('Enregistrer'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCreateForm() {
    final products = widget.provider.availableProducts;

    return CardContainer(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.formTitle,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 4),
          const Text(
            'Choisissez ce que vous souhaitez — utile pour estimer le montant.',
            style: TextStyle(color: AppColors.ink500, fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          if (products.isEmpty)
            Text(widget.emptyProductsMessage)
          else
            Column(
              children: [
                for (final product in products) ...[
                  _ProductCheckbox(
                    product: product,
                    selected: _quantities.containsKey(product.id),
                    onChanged: (checked) {
                      setState(() {
                        if (checked) {
                          _quantities[product.id] = 1;
                        } else {
                          _quantities.remove(product.id);
                        }
                      });
                    },
                  ),
                  if (_quantities.containsKey(product.id))
                    Padding(
                      padding: const EdgeInsets.only(left: 40, bottom: 6),
                      child: _QuantityStepper(
                        key: ValueKey('qty-${product.id}'),
                        label: 'Quantité',
                        quantity: _quantities[product.id]!,
                        onChanged: (value) =>
                            setState(() => _quantities[product.id] = value),
                      ),
                    ),
                ],
              ],
            ),
          const SizedBox(height: 14),
          _EstimatedAmount(amount: _estimatedAmount),
          if (_error != null) ...[
            const SizedBox(height: 8),
            ErrorBanner(message: _error!),
          ],
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: widget.provider.submitting ? null : _submitNew,
            child: widget.provider.submitting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white),
                  )
                : const Text('Commander'),
          ),
        ],
      ),
    );
  }
}

class _ProductCheckbox extends StatelessWidget {
  const _ProductCheckbox(
      {required this.product, required this.selected, required this.onChanged});

  final Product product;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: selected,
      onChanged: (value) => onChanged(value ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.ember500,
      contentPadding: EdgeInsets.zero,
      title: Text(product.name),
      secondary: Text(product.priceLabel,
          style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

class _EstimatedAmount extends StatelessWidget {
  const _EstimatedAmount({required this.amount});

  final double amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('Montant estimé',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        const Spacer(),
        Text(
          formatAmount(amount),
          style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppColors.ember600),
        ),
      ],
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    super.key,
    required this.label,
    required this.quantity,
    required this.onChanged,
  });

  final String label;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label,
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        ),
        IconButton.filledTonal(
          onPressed: quantity > 1 ? () => onChanged(quantity - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 36,
          child: Text('$quantity',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
        IconButton.filledTonal(
          onPressed: quantity < 20 ? () => onChanged(quantity + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}

/// Demande confirmation, puis enregistre la réception de la commande ; un
/// message dit si c'est fait ou non.
Future<void> _confirmReceipt(
    BuildContext context, EmployeeOrderProvider provider, Order order) async {
  final messenger = ScaffoldMessenger.of(context);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Confirmer la réception ?'),
      content:
          const Text('Confirmez que cette commande vous a bien été remise. '
              'Vous ne pourrez plus revenir en arrière.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Pas encore')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Oui, je l\'ai reçue'),
        ),
      ],
    ),
  );

  if (confirmed != true) return;

  final error = await provider.receiveOrder(order);

  messenger.showSnackBar(
    error == null
        ? const SnackBar(
            backgroundColor: AppColors.leaf600,
            content: Text('Réception confirmée. Merci !'))
        : SnackBar(content: Text(error)),
  );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final note = order.note?.trim() ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(formatFullDate(order.serviceDate),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              if (order.status == OrderStatus.completed)
                Builder(builder: (context) {
                  final provider = context.read<EmployeeOrderProvider>();
                  return TextButton(
                    onPressed: provider.receivingId != null
                        ? null
                        : () => _confirmReceipt(context, provider, order),
                    child: const Text('Confirmer\nla réception',
                        textAlign: TextAlign.center),
                  );
                })
              else
                StatusPill.order(order.status),
            ],
          ),
          const SizedBox(height: 6),
          OrderLines(order: order),
          if (note.isNotEmpty)
            Text(note,
                style:
                    const TextStyle(fontSize: 12.5, color: AppColors.ink500)),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.message});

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
