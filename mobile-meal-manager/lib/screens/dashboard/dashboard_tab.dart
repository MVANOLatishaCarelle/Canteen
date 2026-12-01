import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/async_state_view.dart';
import '../../widgets/live_clock.dart';
import '../../widgets/stat_card.dart';

/// Sous-onglet « Aujourd'hui » de l'écran Dashboard : les tuiles clés de la
/// journée. Le [DashboardProvider] est fourni par l'écran parent.
class DashboardTab extends StatelessWidget {
  const DashboardTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<DashboardProvider>(
      builder: (context, provider, _) {
        return RefreshIndicator(
          onRefresh: provider.load,
          child: AsyncStateView(
            loading: provider.loading,
            error: provider.error,
            onRetry: provider.load,
            child: provider.data == null
                ? const SizedBox.shrink()
                : _DashboardBody(data: provider.data!),
          ),
        );
      },
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        // La même grande horloge que sur l'accueil de l'employé.
        const ClockHero(),
        const SizedBox(height: 20),
        GridView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            // Hauteur fixe, qui suit la taille de texte du téléphone.
            mainAxisExtent: 44 + MediaQuery.textScalerOf(context).scale(70),
          ),
          children: [
            StatCard(
              compact: true,
              label: 'Employés',
              value: formatNumber(data.employeesCount),
              icon: Icons.groups_outlined,
              accentColor: AppColors.ink600,
            ),
            StatCard(
              compact: true,
              label: 'Petits-déjeuners',
              value: formatNumber(data.breakfastOrdersToday),
              icon: Icons.free_breakfast_outlined,
              accentColor: AppColors.ember500,
              footnote: const Text('Commandes du jour'),
            ),
            StatCard(
              compact: true,
              label: 'Déjeuners',
              value: formatNumber(data.lunchServedToday),
              icon: Icons.lunch_dining_outlined,
              accentColor: AppColors.leaf600,
              footnote: const Text('Déjà servis aujourd\'hui'),
            ),
            StatCard(
              compact: true,
              label: 'Avocats',
              value: formatNumber(data.avocadoOrdersToday),
              icon: Icons.eco_outlined,
              accentColor: AppColors.leaf500,
              footnote: const Text('Commandes du jour'),
            ),
            StatCard(
              compact: true,
              label: 'À confirmer',
              value: formatNumber(data.pendingToConfirm),
              icon: Icons.hourglass_empty,
              accentColor: AppColors.ember600,
              footnote: const Text('Petit-déj. + avocat'),
            ),
            StatCard(
              compact: true,
              label: 'Consommations',
              value: formatNumber(data.consumptionsToday),
              icon: Icons.restaurant_outlined,
              accentColor: AppColors.ink700,
              footnote: Text(formatAmount(data.consumptionsAmountToday,
                  currency: data.currency)),
            ),
          ],
        ),
      ],
    );
  }
}
