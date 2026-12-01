import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/daily_meal.dart';
import '../../models/product.dart';
import '../../widgets/card_container.dart';
import '../../widgets/live_clock.dart';

/// Le menu du jour, tel que publié par le Meal Manager — l'employé ne crée
/// ni ne modifie rien ici, il consulte seulement : produits disponibles,
/// prix, et catégories (plat principal, accompagnement, supplément…).
class EmployeeMealScreen extends StatefulWidget {
  const EmployeeMealScreen({super.key});

  @override
  State<EmployeeMealScreen> createState() => _EmployeeMealScreenState();
}

class _EmployeeMealScreenState extends State<EmployeeMealScreen> {
  late final ApiServices _services;

  bool _loading = true;
  String? _error;
  DailyMeal? _meal;
  double? _lunchPrice;

  @override
  void initState() {
    super.initState();
    _services = context.read<ApiServices>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final meal = await _services.dailyMeals.today();
      // Facultatif : sans le prix du déjeuner, le menu s'affiche quand même.
      final lunchPrice =
          await _services.settings.lunchPrice().catchError((_) => null);
      setState(() {
        _meal = meal;
        _lunchPrice = lunchPrice;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Menu du jour'),
        actions: const [LiveClock()],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                    onPressed: _load, child: const Text('Réessayer')),
              ],
            ),
          ),
        ],
      );
    }

    final meal = _meal;

    if (meal == null) {
      return ListView(
        children: const [
          Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(Icons.restaurant_menu, size: 40, color: AppColors.ink300),
                SizedBox(height: 12),
                Text(
                  "Aucun repas publié pour aujourd'hui.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.ink500, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final byCategory = <String, List<Product>>{};
    for (final product in meal.products) {
      byCategory.putIfAbsent(product.category.name, () => []).add(product);
    }
    final categories = byCategory.keys.toList()..sort();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(formatLongDate(meal.serviceDate),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        if (meal.description != null &&
            meal.description!.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.ink200),
            ),
            child: Text(meal.description!, style: const TextStyle(height: 1.4)),
          ),
        ],
        if (_lunchPrice != null &&
            meal.products.any((p) => p.isIncludedInLunch)) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.leaf50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.leaf200),
            ),
            child: Text(
              'Déjeuner : ${formatAmount(_lunchPrice!)}, tout le menu est inclus.',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
        for (final category in categories) ...[
          const SizedBox(height: 20),
          Text(
            category,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.ink500),
          ),
          const SizedBox(height: 8),
          CardContainer(
            child: Column(
              children: [
                for (var i = 0; i < byCategory[category]!.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ListTile(
                    title: Text(byCategory[category]![i].name),
                    trailing: Text(
                      byCategory[category]![i].priceLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
