import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/daily_meal.dart';
import '../../models/product.dart';
import '../../widgets/card_container.dart';

/// Créer un nouveau repas (`mealId` null), ou modifier un repas existant.
class MealFormScreen extends StatefulWidget {
  const MealFormScreen({super.key, this.mealId});

  final String? mealId;

  bool get isEditing => mealId != null;

  @override
  State<MealFormScreen> createState() => _MealFormScreenState();
}

class _MealFormScreenState extends State<MealFormScreen> {
  final _descriptionController = TextEditingController();
  DateTime _serviceDate = dateOnly(DateTime.now());
  final Set<String> _selectedProductIds = {};

  bool _loading = true;
  String? _loadError;
  bool _submitting = false;
  List<Product> _products = [];

  late final ApiServices _services;

  @override
  void initState() {
    super.initState();
    _services = context.read<ApiServices>();
    _bootstrap();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final productsFuture = _services.products.list(limit: 200);
      DailyMeal? existing;

      if (widget.isEditing) {
        existing = await _services.dailyMeals.get(widget.mealId!);
      }

      _products = await productsFuture;

      if (existing != null) {
        _serviceDate = existing.serviceDate;
        _descriptionController.text = existing.description ?? '';
        _selectedProductIds.addAll(existing.products.map((p) => p.id));
      }

      setState(() => _loading = false);
    } on ApiException catch (e) {
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    } catch (_) {
      setState(() {
        _loadError = 'Impossible de charger ce repas.';
        _loading = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _serviceDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _serviceDate = dateOnly(picked));
  }

  Future<void> _submit() async {
    if (_submitting) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final description = _descriptionController.text.trim();
    final wasEditing = widget.isEditing;

    setState(() => _submitting = true);

    // Appel direct à l'API : ce formulaire s'ouvre dans sa propre route, hors
    // de portée du MealsProvider de l'onglet « Repas ». L'écran appelant
    // recharge sa liste quand on revient avec `true`.
    try {
      if (wasEditing) {
        await _services.dailyMeals.update(
          widget.mealId!,
          serviceDate: _serviceDate,
          description: description.isEmpty ? null : description,
          productIds: _selectedProductIds.toList(),
        );
      } else {
        await _services.dailyMeals.create(
          serviceDate: _serviceDate,
          description: description.isEmpty ? null : description,
          productIds: _selectedProductIds.toList(),
        );
      }

      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.leaf600,
          content: Text(wasEditing
              ? 'Repas modifié avec succès.'
              : 'Repas créé avec succès (brouillon).'),
        ),
      );
      navigator.pop(true);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Impossible d'enregistrer ce repas.")),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title:
              Text(widget.isEditing ? 'Modifier le repas' : 'Nouveau repas')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                  onPressed: _bootstrap, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final byCategory = <String, List<Product>>{};
    for (final product in _products) {
      byCategory.putIfAbsent(product.category.name, () => []).add(product);
    }
    final categories = byCategory.keys.toList()..sort();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              const Text('Date de service',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _pickDate,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.ink200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined,
                          size: 18, color: AppColors.ink500),
                      const SizedBox(width: 10),
                      Text(formatLongDate(_serviceDate),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Description (facultatif)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              TextField(
                controller: _descriptionController,
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(
                  hintText:
                      'Ex. Plat principal : riz, haricots, viande — Supplément : avocat',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Produits du repas',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(width: 8),
                  if (_selectedProductIds.isNotEmpty)
                    Text(
                      '${_selectedProductIds.length} sélectionné${_selectedProductIds.length > 1 ? 's' : ''}',
                      style: const TextStyle(
                          color: AppColors.ink500, fontSize: 12.5),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (_products.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                      'Aucun produit disponible. Créez-en depuis l\'application Admin.'),
                )
              else
                for (final category in categories) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      category,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink500),
                    ),
                  ),
                  CardContainer(
                    child: Column(
                      children: [
                        for (var i = 0;
                            i < byCategory[category]!.length;
                            i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _ProductCheckboxTile(
                            product: byCategory[category]![i],
                            selected: _selectedProductIds
                                .contains(byCategory[category]![i].id),
                            onChanged: (checked) {
                              setState(() {
                                final id = byCategory[category]![i].id;
                                if (checked) {
                                  _selectedProductIds.add(id);
                                } else {
                                  _selectedProductIds.remove(id);
                                }
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: ElevatedButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white),
                    )
                  : Text(widget.isEditing
                      ? 'Enregistrer les modifications'
                      : 'Créer le repas'),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductCheckboxTile extends StatelessWidget {
  const _ProductCheckboxTile({
    required this.product,
    required this.selected,
    required this.onChanged,
  });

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
      title: Text(product.name,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        product.isAvailable
            ? product.priceLabel
            : '${product.priceLabel} · indisponible',
        style: TextStyle(
            color: product.isAvailable ? AppColors.ink500 : AppColors.danger),
      ),
    );
  }
}
