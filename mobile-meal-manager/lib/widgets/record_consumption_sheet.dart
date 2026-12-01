import 'package:flutter/material.dart';

import '../api/api_services.dart';
import '../core/api_exception.dart';
import '../core/constants.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/employee_identification.dart';
import '../models/enums.dart';
import '../models/product.dart';
import 'identify_employee_sheet.dart';
import 'limit_alert.dart';

/// Enregistre une consommation — l'écran-clé du comptoir : on identifie
/// l'employé (empreinte, ou recherche manuelle en secours), on choisit ce
/// qui est servi, puis on valide.
///
/// Le déjeuner s'enregistre d'un bloc : l'employé reçoit tout le menu du jour
/// au prix unique du déjeuner. Les autres produits (petit-déjeuner, avocat)
/// s'enregistrent un par un, à leur prix.
///
/// - `presetEmployee` : quand on part déjà de la fiche d'un employé (onglet
///   Employés), l'identification est inutile et on passe directement au choix
///   du produit.
/// - `categoryFilter` : restreint les produits proposés à une ligne
///   budgétaire (ex. petit-déjeuner) ; laissé à `null` pour tout proposer,
///   déjeuner compris.
Future<void> showRecordConsumptionSheet(
  BuildContext context, {
  required ApiServices services,
  EmployeeIdentification? presetEmployee,
  BudgetCategory? categoryFilter,
  DateTime? consumedOn,
  VoidCallback? onRecorded,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => _RecordConsumptionSheet(
      services: services,
      initialIdentification: presetEmployee,
      categoryFilter: categoryFilter,
      consumedOn: consumedOn,
      onRecorded: onRecorded,
    ),
  );
}

class _RecordConsumptionSheet extends StatefulWidget {
  const _RecordConsumptionSheet({
    required this.services,
    required this.initialIdentification,
    required this.categoryFilter,
    required this.consumedOn,
    required this.onRecorded,
  });

  final ApiServices services;
  final EmployeeIdentification? initialIdentification;
  final BudgetCategory? categoryFilter;
  final DateTime? consumedOn;
  final VoidCallback? onRecorded;

  @override
  State<_RecordConsumptionSheet> createState() =>
      _RecordConsumptionSheetState();
}

class _RecordConsumptionSheetState extends State<_RecordConsumptionSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  EmployeeIdentification? _identification;
  bool _loadingProducts = true;
  String? _loadError;
  List<Product> _products = [];
  Product? _product;
  double? _lunchPrice;
  // Déjeuner (tout le menu, prix unique) ou produit à l'unité.
  late bool _isLunch = _lunchAllowed;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _identification = widget.initialIdentification;
    _loadProducts();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _lunchAllowed =>
      widget.categoryFilter == null ||
      widget.categoryFilter == BudgetCategory.lunch;

  bool get _productsAllowed => widget.categoryFilter != BudgetCategory.lunch;

  Future<void> _loadProducts() async {
    try {
      final products =
          await widget.services.products.list(isAvailable: true, limit: 200);
      final lunchPrice =
          _lunchAllowed ? await widget.services.settings.lunchPrice() : null;
      setState(() {
        // Les produits du déjeuner ne se servent pas à l'unité : ils sont
        // inclus dans le déjeuner.
        _products = products
            .where((p) => !p.isIncludedInLunch)
            .where((p) =>
                widget.categoryFilter == null ||
                p.budgetCategory == widget.categoryFilter)
            .toList();
        _lunchPrice = lunchPrice;
        _loadingProducts = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _loadError = e.message;
        _loadingProducts = false;
      });
    }
  }

  Future<void> _identify() async {
    final identification =
        await showIdentifyEmployeeSheet(context, services: widget.services);
    if (identification != null && mounted) {
      setState(() {
        _identification = identification;
        _error = null;
      });
    }
  }

  void _selectProduct(Product? product) {
    setState(() {
      _product = product;
      _amountController.text =
          product?.price == null ? '' : product!.price!.toStringAsFixed(0);
    });
  }

  Future<void> _submit() async {
    final identification = _identification;

    if (identification == null) {
      setState(() => _error = "Identifiez d'abord l'employé.");
      return;
    }
    if (!_isLunch && _product == null) {
      setState(() => _error = 'Choisissez un produit.');
      return;
    }

    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    final note = _noteController.text.trim().isEmpty
        ? null
        : _noteController.text.trim();

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      if (_isLunch) {
        await widget.services.consumptions.recordLunch(
          employeeId: identification.employeeId,
          fingerprintCode: identification.fingerprintCode,
          consumedOn: widget.consumedOn,
          note: note,
        );
      } else {
        await widget.services.consumptions.record(
          employeeId: identification.employeeId,
          fingerprintCode: identification.fingerprintCode,
          productId: _product!.id,
          consumedOn: widget.consumedOn,
          amount: amount,
          note: note,
        );
      }

      if (!mounted) return;
      widget.onRecorded?.call();
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
      if (isLimitError(e.message)) await showLimitDialog(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    final identification = _identification;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                    color: AppColors.ink200,
                    borderRadius: BorderRadius.circular(999)),
              ),
            ),
            const Text('Enregistrer une consommation',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            const Text('Employé',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            if (identification == null)
              OutlinedButton.icon(
                onPressed: _identify,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Identifier un employé'),
                style:
                    OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.leaf50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.leaf200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle,
                        color: AppColors.leaf600, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(identification.employee.fullName,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          Text(
                            identification.employee.employeeCode,
                            style: const TextStyle(
                                color: AppColors.ink500, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (widget.initialIdentification == null)
                      TextButton(
                          onPressed: _identify, child: const Text('Changer')),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            const Text('Servi',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            if (_lunchAllowed && _productsAllowed) ...[
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                      value: true,
                      label: Text('Déjeuner'),
                      icon: Icon(Icons.lunch_dining_outlined)),
                  ButtonSegment(
                      value: false,
                      label: Text('Autre produit'),
                      icon: Icon(Icons.shopping_basket_outlined)),
                ],
                selected: {_isLunch},
                onSelectionChanged: (selection) => setState(() {
                  _isLunch = selection.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 10),
            ],
            if (_loadingProducts)
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: LinearProgressIndicator())
            else if (_loadError != null)
              Text(_loadError!, style: const TextStyle(color: AppColors.danger))
            else if (_isLunch)
              _LunchSummary(lunchPrice: _lunchPrice)
            else if (_products.isEmpty)
              const Text('Aucun produit disponible pour cette catégorie.',
                  style: TextStyle(color: AppColors.ink500))
            else
              DropdownButtonFormField<Product>(
                initialValue: _product,
                isExpanded: true,
                items: _products
                    .map(
                      (p) => DropdownMenuItem(
                        value: p,
                        child: Text(
                            '${p.name} · ${p.budgetCategory.label} · ${p.priceLabel}'),
                      ),
                    )
                    .toList(),
                onChanged: _selectProduct,
                decoration:
                    const InputDecoration(hintText: 'Sélectionner un produit'),
              ),
            if (!_isLunch) ...[
              const SizedBox(height: 16),
              const Text('Montant',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(suffixText: kCurrency),
              ),
            ],
            const SizedBox(height: 16),
            const Text('Note (facultatif)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            TextField(controller: _noteController, maxLength: 500),
            if (_error != null) ...[
              const SizedBox(height: 4),
              ErrorBanner(message: _error!),
            ],
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _submitting ||
                      (_isLunch && !_loadingProducts && _lunchPrice == null)
                  ? null
                  : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white),
                    )
                  : const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ce que couvre un déjeuner : tout le menu du jour, au prix unique.
class _LunchSummary extends StatelessWidget {
  const _LunchSummary({required this.lunchPrice});

  final double? lunchPrice;

  @override
  Widget build(BuildContext context) {
    final price = lunchPrice;

    if (price == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.ember50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.ember200),
        ),
        child: const Text(
          "Le prix du déjeuner n'est pas encore défini : un admin doit le "
          "renseigner (onglet Produits de la console) avant d'enregistrer un "
          'déjeuner.',
          style: TextStyle(color: AppColors.ember700, fontSize: 13),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.leaf50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.leaf200),
      ),
      child: Row(
        children: [
          const Icon(Icons.lunch_dining_outlined, color: AppColors.leaf600),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Tout le menu du jour',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          Text(formatAmount(price),
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
