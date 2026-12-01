import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/daily_meal.dart';
import '../../providers/meals_provider.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/status_pill.dart';
import 'meal_detail_screen.dart';

class MealsListTab extends StatelessWidget {
  const MealsListTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MealsProvider>();

    return RefreshIndicator(
      onRefresh: provider.load,
      child: Column(
        children: [
          if (!provider.todayLoading)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: _TodayMealCard(meal: provider.todayMeal),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                      label: 'À venir',
                      value: MealsFilter.upcoming,
                      current: provider.filter),
                  const SizedBox(width: 8),
                  _FilterChip(
                      label: 'Brouillons',
                      value: MealsFilter.drafts,
                      current: provider.filter),
                  const SizedBox(width: 8),
                  _FilterChip(
                      label: 'Publiés',
                      value: MealsFilter.published,
                      current: provider.filter),
                  const SizedBox(width: 8),
                  _FilterChip(
                      label: 'Tous',
                      value: MealsFilter.all,
                      current: provider.filter),
                ],
              ),
            ),
          ),
          Expanded(
            child: AsyncStateView(
              loading: provider.loading,
              error: provider.error,
              onRetry: provider.load,
              isEmpty: provider.meals.isEmpty,
              emptyMessage: 'Aucun repas pour ce filtre.',
              emptyIcon: Icons.restaurant_menu,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: provider.meals.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _MealCard(meal: provider.meals[index]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayMealCard extends StatelessWidget {
  const _TodayMealCard({required this.meal});

  final DailyMeal? meal;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: meal == null
          ? null
          : () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => MealDetailScreen(mealId: meal!.id)),
              );
              if (context.mounted) context.read<MealsProvider>().load();
            },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.ember500,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.wb_sunny_outlined,
                    color: Colors.white, size: 18),
                const SizedBox(width: 8),
                const Text(
                  "Déjeuner d'aujourd'hui",
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13),
                ),
                const Spacer(),
                if (meal != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      meal!.status.label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              meal == null
                  ? "Aucun repas créé pour aujourd'hui."
                  : meal!.products.isEmpty
                      ? 'Aucun produit ajouté pour le moment.'
                      : meal!.products.map((p) => p.name).join(' · '),
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(
      {required this.label, required this.value, required this.current});

  final String label;
  final MealsFilter value;
  final MealsFilter current;

  @override
  Widget build(BuildContext context) {
    final selected = value == current;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => context.read<MealsProvider>().setFilter(value),
      selectedColor: AppColors.ember100,
      labelStyle: TextStyle(
        color: selected ? AppColors.ember700 : AppColors.ink600,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: AppColors.ink100,
    );
  }
}

class _MealCard extends StatelessWidget {
  const _MealCard({required this.meal});

  final DailyMeal meal;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final isToday = isSameDay(meal.serviceDate, today);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => MealDetailScreen(mealId: meal.id)),
        );
        if (context.mounted) context.read<MealsProvider>().load();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink200),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isToday ? AppColors.ember100 : AppColors.ink100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${meal.serviceDate.day}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: isToday ? AppColors.ember700 : AppColors.ink700,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formatLongDate(meal.serviceDate),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14.5),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      StatusPill.meal(meal.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meal.products.isEmpty
                        ? 'Aucun produit'
                        : meal.products.map((p) => p.name).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: AppColors.ink500, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
