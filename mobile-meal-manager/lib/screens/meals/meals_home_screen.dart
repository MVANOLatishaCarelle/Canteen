import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../providers/meals_provider.dart';
import '../../providers/products_provider.dart';
import '../../providers/served_meals_provider.dart';
import 'meal_form_screen.dart';
import 'meals_list_tab.dart';
import 'products_tab.dart';
import 'served_meals_tab.dart';
import '../../widgets/live_clock.dart';

/// Onglet « Repas » de la barre de navigation : trois sous-onglets, les menus
/// du midi (créer / modifier / publier), les repas pris (par date) et les
/// produits (disponibilité).
class MealsHomeScreen extends StatefulWidget {
  const MealsHomeScreen({super.key});

  @override
  State<MealsHomeScreen> createState() => _MealsHomeScreenState();
}

class _MealsHomeScreenState extends State<MealsHomeScreen> {
  late final MealsProvider _mealsProvider;
  late final ProductsProvider _productsProvider;
  late final ServedMealsProvider _servedMealsProvider;

  @override
  void initState() {
    super.initState();
    _mealsProvider = MealsProvider(context.read());
    _productsProvider = ProductsProvider(context.read());
    _servedMealsProvider = ServedMealsProvider(context.read());
    _mealsProvider.load();
    _productsProvider.load();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _mealsProvider),
        ChangeNotifierProvider.value(value: _productsProvider),
        ChangeNotifierProvider.value(value: _servedMealsProvider),
      ],
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Gestion des repas'),
            actions: const [LiveClock()],
            bottom: const TabBar(
              labelColor: AppColors.ember600,
              unselectedLabelColor: AppColors.ink500,
              indicatorColor: AppColors.ember500,
              tabs: [
                Tab(text: 'Menus du midi'),
                Tab(text: 'Repas pris'),
                Tab(text: 'Produits'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              MealsListTab(),
              ServedMealsTab(),
              ProductsTab(),
            ],
          ),
          floatingActionButton: Builder(
            builder: (context) {
              final controller = DefaultTabController.of(context);

              return AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  if (controller.index != 0) return const SizedBox.shrink();

                  return FloatingActionButton.extended(
                    onPressed: () async {
                      final created = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                            builder: (_) => const MealFormScreen()),
                      );
                      if (created == true) _mealsProvider.load();
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Nouveau repas'),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
