import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/reports_provider.dart';
import '../reports/reports_tab.dart';
import 'dashboard_tab.dart';
import '../../widgets/brand_title.dart';

/// Écran d'accueil : la vue du jour (« Aujourd'hui ») et le suivi
/// quotidien / rapports opérationnels (« Rapports »), en deux sous-onglets —
/// même pattern que « Repas » (Menus / Produits).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardProvider _dashboardProvider;
  late final ReportsProvider _reportsProvider;

  @override
  void initState() {
    super.initState();
    final services = context.read<ApiServices>();
    _dashboardProvider = DashboardProvider(services);
    _reportsProvider = ReportsProvider(services);
    _dashboardProvider.load();
    _reportsProvider.load();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _dashboardProvider),
        ChangeNotifierProvider.value(value: _reportsProvider),
      ],
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const BrandTitle(),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                tooltip: user != null
                    ? 'Déconnexion (${user.email})'
                    : 'Déconnexion',
                onPressed: () => context.read<AuthProvider>().logout(),
              ),
            ],
            bottom: const TabBar(
              labelColor: AppColors.ember600,
              unselectedLabelColor: AppColors.ink500,
              indicatorColor: AppColors.ember500,
              tabs: [
                Tab(text: "Aujourd'hui"),
                Tab(text: 'Rapports'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              DashboardTab(),
              ReportsTab(),
            ],
          ),
        ),
      ),
    );
  }
}
