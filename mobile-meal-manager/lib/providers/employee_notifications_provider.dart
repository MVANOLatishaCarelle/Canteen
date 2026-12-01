import 'package:flutter/foundation.dart';

import '../api/api_services.dart';
import '../core/format.dart';
import '../models/app_notification.dart';
import '../models/budget_status.dart';
import '../models/daily_meal.dart';
import '../models/debt.dart';
import '../models/enums.dart';
import '../models/order.dart';

/// Fil d'activité de l'employé, construit à la volée depuis les endpoints
/// existants (menu du jour, commandes, budget, déductions). Ce n'est PAS un
/// système de notifications : rien n'est persisté, rien n'est poussé, et il
/// n'y a pas d'état « lu / non lu ». Les notifications réelles (push, à
/// l'événement) demandent un chantier backend distinct.
class EmployeeNotificationsProvider extends ChangeNotifier {
  EmployeeNotificationsProvider(this._services);

  final ApiServices _services;

  bool loading = true;
  String? error;
  List<AppNotification> items = [];

  Future<T?> _safe<T>(Future<T> Function() fetch) async {
    try {
      return await fetch();
    } catch (_) {
      return null;
    }
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final today = dateOnly(DateTime.now());

      final mealFuture = _safe<DailyMeal?>(() => _services.dailyMeals.today());
      final ordersFuture =
          _safe<List<Order>>(() => _services.orders.list(limit: 30));
      final budgetFuture =
          _safe<BudgetStatus>(() => _services.budgets.myStatus());
      final debtFuture =
          _safe<MonthlyDebt>(() => _services.debts.myMonthlyDebt());

      final meal = await mealFuture;
      final orders = await ordersFuture ?? const <Order>[];
      final budget = await budgetFuture;
      final debt = await debtFuture;

      final built = <AppNotification>[];

      if (meal != null && meal.isPublished && meal.products.isNotEmpty) {
        built.add(AppNotification(
          kind: NotificationKind.menuPublished,
          title: 'Nouveau menu publié',
          body:
              'Déjeuner du jour : ${meal.products.map((p) => p.name).join(' + ')}',
          at: meal.publishedAt,
        ));
      }

      for (final order in orders) {
        final what =
            '${order.orderType.label} du ${formatFullDate(order.serviceDate)} · quantité ${order.quantity}';

        switch (order.status) {
          case OrderStatus.confirmed:
            built.add(AppNotification(
              kind: NotificationKind.orderConfirmed,
              title: 'Commande confirmée',
              body: what,
              at: order.confirmedAt ?? order.updatedAt,
            ));
          case OrderStatus.cancelled:
            built.add(AppNotification(
              kind: NotificationKind.orderCancelled,
              title: 'Commande annulée',
              body: what,
              at: order.cancelledAt ?? order.updatedAt,
            ));
          case OrderStatus.refused:
            built.add(AppNotification(
              kind: NotificationKind.orderCancelled,
              title: 'Commande refusée : trop tard',
              body: what,
              at: order.refusedAt ?? order.updatedAt,
            ));
          case OrderStatus.pending:
            if (!order.serviceDate.isBefore(today)) {
              built.add(AppNotification(
                kind: NotificationKind.orderReminder,
                title: 'Commande en attente de confirmation',
                body: what,
                at: order.createdAt,
              ));
            }
          case OrderStatus.completed:
            built.add(AppNotification(
              kind: NotificationKind.orderDelivered,
              title: 'Commande distribuée : confirmez la réception',
              body: what,
              at: order.completedAt ?? order.updatedAt,
            ));
          case OrderStatus.received:
            break;
        }
      }

      if (budget != null && budget.hasBudget) {
        for (final line in [...budget.lines, budget.globalLine]) {
          final label = line.category?.label.toLowerCase() ?? 'global';
          if (line.exceeded) {
            built.add(AppNotification(
              kind: NotificationKind.budgetAlert,
              title: 'Plafond dépassé',
              body: 'Plafond $label dépassé ce mois-ci.',
            ));
          } else if (line.isNearLimit) {
            final percent = ((line.usageRatio ?? 0) * 100).round();
            built.add(AppNotification(
              kind: NotificationKind.budgetAlert,
              title: 'Plafond presque atteint',
              body: 'Vous avez atteint $percent % de votre plafond $label.',
            ));
          }
        }
      }

      if (debt != null && debt.total > 0) {
        built.add(AppNotification(
          kind: NotificationKind.deduction,
          title: 'Montant de déduction prévu',
          body:
              'Déduction prévue ce mois-ci : ${formatAmount(debt.total, currency: debt.currency)}',
        ));
      }

      built.sort((a, b) {
        if (a.at == null && b.at == null) return 0;
        if (a.at == null) return 1;
        if (b.at == null) return -1;
        return b.at!.compareTo(a.at!);
      });

      items = built;
      loading = false;
    } catch (_) {
      error = 'Impossible de charger les notifications.';
      loading = false;
    }

    notifyListeners();
  }
}
