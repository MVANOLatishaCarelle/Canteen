import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/daily_meal.dart';
import '../../models/enums.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/card_container.dart';
import '../../widgets/status_pill.dart';
import 'meal_form_screen.dart';

class MealDetailScreen extends StatefulWidget {
  const MealDetailScreen({super.key, required this.mealId});

  final String mealId;

  @override
  State<MealDetailScreen> createState() => _MealDetailScreenState();
}

class _MealDetailScreenState extends State<MealDetailScreen> {
  DailyMeal? _meal;
  bool _loading = true;
  String? _error;
  bool _actionInProgress = false;

  late final ApiServices _services;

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
      final meal = await _services.dailyMeals.get(widget.mealId);
      setState(() {
        _meal = meal;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _publish() async {
    setState(() => _actionInProgress = true);

    try {
      final meal = await _services.dailyMeals.publish(widget.mealId);
      if (mounted) setState(() => _meal = meal);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer ce repas ?'),
        content: Text(
          'Le repas du ${formatLongDate(_meal!.serviceDate)} sera définitivement supprimé.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _actionInProgress = true);

    try {
      await _services.dailyMeals.delete(widget.mealId);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _actionInProgress = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().user?.role == UserRole.admin;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Détail du repas'),
        actions: [
          if (_meal != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Modifier',
              onPressed: () async {
                final changed = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                      builder: (_) => MealFormScreen(mealId: widget.mealId)),
                );
                if (changed == true) _load();
              },
            ),
        ],
      ),
      body: _buildBody(isAdmin),
    );
  }

  Widget _buildBody(bool isAdmin) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    final meal = _meal!;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  formatLongDate(meal.serviceDate),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
              StatusPill.meal(meal.status),
            ],
          ),
          if (meal.publishedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              'Publié le ${formatFullDate(meal.publishedAt!)}',
              style: const TextStyle(color: AppColors.ink500, fontSize: 12.5),
            ),
          ],
          if (meal.description != null &&
              meal.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.ink200),
              ),
              child:
                  Text(meal.description!, style: const TextStyle(height: 1.4)),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Produits (${meal.products.length})',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 8),
          if (meal.products.isEmpty)
            const Text('Aucun produit ajouté pour l\'instant.',
                style: TextStyle(color: AppColors.ink500))
          else
            CardContainer(
              child: Column(
                children: [
                  for (var i = 0; i < meal.products.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(meal.products[i].name),
                      subtitle: Text(meal.products[i].category.name),
                      trailing: Text(meal.products[i].priceLabel),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 28),
          if (meal.status == MealStatus.draft)
            ElevatedButton.icon(
              onPressed:
                  _actionInProgress || !meal.canPublish ? null : _publish,
              icon: const Icon(Icons.campaign_outlined),
              label: Text(
                meal.canPublish
                    ? 'Publier le repas'
                    : 'Ajoutez au moins un produit pour publier',
              ),
            ),
          if (isAdmin) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _actionInProgress ? null : _delete,
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              label: const Text('Supprimer',
                  style: TextStyle(color: AppColors.danger)),
              style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.danger)),
            ),
          ] else if (meal.status == MealStatus.draft) ...[
            const SizedBox(height: 10),
            const Text(
              'Seul un administrateur peut supprimer un repas.',
              style: TextStyle(color: AppColors.ink400, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
