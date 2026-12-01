import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_services.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../models/app_notification.dart';
import '../../providers/employee_notifications_provider.dart';
import '../../widgets/card_container.dart';

/// Activité récente de l'employé — voir [EmployeeNotificationsProvider] :
/// dérivée des données existantes, pas un vrai système de notifications.
class EmployeeNotificationsScreen extends StatefulWidget {
  const EmployeeNotificationsScreen({super.key});

  @override
  State<EmployeeNotificationsScreen> createState() =>
      _EmployeeNotificationsScreenState();
}

class _EmployeeNotificationsScreenState
    extends State<EmployeeNotificationsScreen> {
  late final EmployeeNotificationsProvider _provider;

  @override
  void initState() {
    super.initState();
    _provider = EmployeeNotificationsProvider(context.read<ApiServices>());
    _provider.load();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: Consumer<EmployeeNotificationsProvider>(
          builder: (context, provider, _) {
            return RefreshIndicator(
              onRefresh: provider.load,
              child: _buildBody(provider),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(EmployeeNotificationsProvider provider) {
    if (provider.loading) {
      return ListView(children: const [
        Padding(
            padding: EdgeInsets.symmetric(vertical: 64),
            child: Center(child: CircularProgressIndicator())),
      ]);
    }

    if (provider.error != null) {
      return ListView(children: [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            Text(provider.error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
                onPressed: provider.load, child: const Text('Réessayer')),
          ]),
        ),
      ]);
    }

    if (provider.items.isEmpty) {
      return ListView(children: const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Column(children: [
            Icon(Icons.notifications_none, size: 40, color: AppColors.ink300),
            SizedBox(height: 12),
            Text('Rien de nouveau pour le moment.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.ink500, fontWeight: FontWeight.w500)),
          ]),
        ),
      ]);
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: provider.items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) =>
          _NotificationTile(item: provider.items[index]),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item});

  final AppNotification item;

  (IconData, Color) get _visual {
    switch (item.kind) {
      case NotificationKind.menuPublished:
        return (Icons.restaurant_menu, AppColors.leaf600);
      case NotificationKind.orderConfirmed:
        return (Icons.check_circle_outline, AppColors.leaf600);
      case NotificationKind.orderDelivered:
        return (Icons.local_shipping_outlined, AppColors.ember600);
      case NotificationKind.orderCancelled:
        return (Icons.cancel_outlined, AppColors.danger);
      case NotificationKind.orderReminder:
        return (Icons.schedule, AppColors.ember500);
      case NotificationKind.budgetAlert:
        return (Icons.warning_amber_rounded, AppColors.ember600);
      case NotificationKind.deduction:
        return (Icons.payments_outlined, AppColors.ink700);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (icon, color) = _visual;

    return CardContainer(
      borderRadius: 14,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14.5)),
                const SizedBox(height: 3),
                Text(item.body,
                    style:
                        const TextStyle(color: AppColors.ink500, fontSize: 13)),
                if (item.at != null) ...[
                  const SizedBox(height: 4),
                  Text(formatFullDate(item.at!.toLocal()),
                      style: const TextStyle(
                          color: AppColors.ink400, fontSize: 11.5)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
