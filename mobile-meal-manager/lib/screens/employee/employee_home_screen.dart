import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/budget_status.dart';
import '../../models/daily_meal.dart';
import '../../models/enums.dart';
import '../../models/order.dart';
import '../../providers/employee_dashboard_provider.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/brand_title.dart';
import '../../widgets/status_pill.dart';
import 'employee_budget_screen.dart';
import 'employee_meal_screen.dart';
import 'employee_notifications_screen.dart';
import 'employee_profile_screen.dart';
import 'employee_order_screen.dart';
import '../../widgets/live_clock.dart';

/// Accueil de l'employé : un aperçu — repas du jour, ses commandes de
/// petit-déjeuner et d'avocat, son budget — chaque tuile renvoie vers
/// l'onglet dédié pour agir (commander, modifier, annuler, voir le détail).
class EmployeeHomeScreen extends StatefulWidget {
  const EmployeeHomeScreen({super.key});

  @override
  State<EmployeeHomeScreen> createState() => _EmployeeHomeScreenState();
}

class _EmployeeHomeScreenState extends State<EmployeeHomeScreen> {
  late final EmployeeDashboardProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeDashboardProvider(context.read<ApiServices>());
    _provider.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        appBar: AppBar(
          title: const BrandTitle(),
          actions: [
            IconButton(
              icon: const Icon(Icons.notifications_outlined),
              tooltip: 'Notifications',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const EmployeeNotificationsScreen()),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.person_outline),
              tooltip: 'Mon profil',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const EmployeeProfileScreen()),
              ),
            ),
          ],
        ),
        body: Consumer<EmployeeDashboardProvider>(
          builder: (context, provider, _) {
            return RefreshIndicator(
              onRefresh: provider.load,
              child: AsyncStateView(
                loading: provider.loading,
                error: provider.error,
                onRetry: provider.load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  children: [
                    Text(
                      provider.profile == null
                          ? 'Bonjour'
                          : 'Bonjour ${provider.profile!.firstName}',
                      style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink900),
                    ),
                    const SizedBox(height: 14),
                    const ClockHero(),
                    const SizedBox(height: 20),
                    _OrderPreviewCard(
                      title: 'Petit-déjeuner',
                      icon: Icons.free_breakfast_outlined,
                      accentColor: AppColors.ember500,
                      order: provider.breakfastOrder,
                      count: provider.breakfastCount,
                      destination: const EmployeeOrderScreen(
                        title: 'Petit-déjeuner',
                        orderType: OrderType.breakfast,
                        category: BudgetCategory.breakfast,
                        formTitle: 'Commander mon petit-déjeuner',
                        emptyProductsMessage:
                            'Aucun produit de petit-déjeuner disponible pour le moment.',
                        emptyHistoryMessage:
                            'Aucune commande de petit-déjeuner pour le moment.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    _LunchCard(meal: provider.todayMeal),
                    const SizedBox(height: 12),
                    _OrderPreviewCard(
                      title: 'Avocat',
                      icon: Icons.eco_outlined,
                      accentColor: AppColors.leaf500,
                      order: provider.avocadoOrder,
                      count: provider.avocadoCount,
                      destination: const EmployeeOrderScreen(
                        title: 'Avocat',
                        orderType: OrderType.avocado,
                        category: BudgetCategory.avocado,
                        formTitle: 'Commander mon avocat',
                        emptyProductsMessage:
                            'Aucun avocat disponible pour le moment.',
                        emptyHistoryMessage:
                            "Aucune commande d'avocat pour le moment.",
                      ),
                    ),
                    const SizedBox(height: 12),
                    _BudgetSummaryCard(budget: provider.budget),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _OrderPreviewCard extends StatelessWidget {
  const _OrderPreviewCard({
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.order,
    required this.count,
    required this.destination,
  });

  final String title;
  final IconData icon;
  final Color accentColor;

  /// La commande la plus récente du jour, et le nombre de commandes du jour.
  final Order? order;
  final int count;
  final Widget destination;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => destination)),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink200),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accentColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 4),
                  if (order != null)
                    Row(
                      children: [
                        StatusPill.order(order!.status),
                        if (count > 1) ...[
                          const SizedBox(width: 8),
                          Text('$count commandes',
                              style: const TextStyle(
                                  color: AppColors.ink500, fontSize: 12.5)),
                        ] else if (order!.quantity > 1) ...[
                          const SizedBox(width: 8),
                          Text('× ${order!.quantity}',
                              style: const TextStyle(
                                  color: AppColors.ink500, fontSize: 12.5)),
                        ],
                      ],
                    )
                  else
                    const Text('Non commandé',
                        style:
                            TextStyle(color: AppColors.ink500, fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink300),
          ],
        ),
      ),
    );
  }
}

class _LunchCard extends StatelessWidget {
  const _LunchCard({required this.meal});

  final DailyMeal? meal;

  @override
  Widget build(BuildContext context) {
    final meal = this.meal;
    final hasMeal = meal != null && meal.products.isNotEmpty;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const EmployeeMealScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink200),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.leaf100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.lunch_dining_outlined,
                  color: AppColors.leaf700),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Déjeuner',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 4),
                  Text(
                    hasMeal
                        ? meal.products.map((p) => p.name).join(' + ')
                        : "Aucun repas publié aujourd'hui.",
                    style:
                        const TextStyle(color: AppColors.ink500, fontSize: 13),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink300),
          ],
        ),
      ),
    );
  }
}

class _BudgetSummaryCard extends StatelessWidget {
  const _BudgetSummaryCard({required this.budget});

  final BudgetStatus? budget;

  String _subtitle() {
    final budget = this.budget;

    if (budget == null) return 'Indisponible pour le moment.';
    if (!budget.hasBudget) {
      return 'Aucun plafond fixé ce mois-ci (Finances → Budget).';
    }

    if (budget.globalLine.limit != null) {
      return 'Restant : ${formatAmount(budget.globalLine.remaining ?? 0)}';
    }

    final lunch = budget.lineFor(BudgetCategory.lunch);
    if (lunch?.limit != null) {
      return 'Déjeuner restant : ${formatAmount(lunch!.remaining ?? 0)}';
    }

    return 'Voir le détail';
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const EmployeeBudgetScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.ink200),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.ember100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.pie_chart_outline,
                  color: AppColors.ember700),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Mon budget',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  const SizedBox(height: 4),
                  Text(_subtitle(),
                      style: const TextStyle(
                          color: AppColors.ink500, fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink300),
          ],
        ),
      ),
    );
  }
}
