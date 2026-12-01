import '../core/api_exception.dart';
import '../models/enums.dart';
import 'orders_day_provider.dart';

/// Total, pour un produit, consommé à la date sélectionnée.
class ProductConsumptionSummary {
  ProductConsumptionSummary(
      {required this.productName, required this.count, required this.amount});

  final String productName;
  final int count;
  final double amount;
}

/// Étend [OrdersDayProvider] avec la ventilation par produit des
/// consommations déjà enregistrées pour la ligne budgétaire des commandes
/// (petit-déjeuner ou avocat) — c'est cette
/// répartition (« Café 65, Pain 72… ») qui aide à préparer la quantité
/// nécessaire, les commandes elles-mêmes ne précisant qu'un type générique.
class OrdersWithConsumptionsProvider extends OrdersDayProvider {
  OrdersWithConsumptionsProvider(super.services, super.orderType,
      {required this.category});

  /// Ligne budgétaire dont on suit les consommations.
  final BudgetCategory category;

  bool consumptionsLoading = true;
  String? consumptionsError;
  List<ProductConsumptionSummary> productBreakdown = [];
  double consumptionsAmount = 0;
  int consumptionsCount = 0;

  @override
  Future<void> load() async {
    await super.load();
    await loadConsumptions();
  }

  Future<void> loadConsumptions() async {
    consumptionsLoading = true;
    consumptionsError = null;
    notifyListeners();

    try {
      final items = await services.consumptions
          .list(dateFrom: date, dateTo: date, limit: 200);
      final categoryItems =
          items.where((item) => item.budgetCategory == category).toList();

      final byProduct = <String, ProductConsumptionSummary>{};

      for (final item in categoryItems) {
        final key = item.product?.id ?? item.label;
        final existing = byProduct[key];
        byProduct[key] = ProductConsumptionSummary(
          productName: item.label,
          count: (existing?.count ?? 0) + 1,
          amount: (existing?.amount ?? 0) + item.amount,
        );
      }

      productBreakdown = byProduct.values.toList()
        ..sort((a, b) => b.count.compareTo(a.count));
      consumptionsCount = categoryItems.length;
      consumptionsAmount =
          categoryItems.fold(0.0, (sum, item) => sum + item.amount);
      consumptionsLoading = false;
    } on ApiException catch (e) {
      consumptionsError = e.message;
      consumptionsLoading = false;
    } catch (_) {
      consumptionsError = 'Impossible de charger les consommations.';
      consumptionsLoading = false;
    }

    notifyListeners();
  }
}
