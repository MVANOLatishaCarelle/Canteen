import 'enums.dart';

/// Miroir de `CategoryTotal` (app.schemas.report) : un total pour une ligne
/// budgétaire donnée.
class CategoryTotal {
  CategoryTotal(
      {required this.category, required this.amount, required this.count});

  factory CategoryTotal.fromJson(Map<String, dynamic> json) {
    return CategoryTotal(
      category: BudgetCategory.fromApi(json['category'] as String),
      amount: (json['amount'] as num).toDouble(),
      count: json['count'] as int,
    );
  }

  final BudgetCategory category;
  final double amount;
  final int count;
}

/// Miroir de `ProductTotal` (app.schemas.report) : un total pour un produit
/// donné, sur la période du rapport.
class ProductTotal {
  ProductTotal({
    required this.productId,
    required this.productName,
    required this.budgetCategory,
    required this.amount,
    required this.count,
  });

  factory ProductTotal.fromJson(Map<String, dynamic> json) {
    return ProductTotal(
      productId: json['product_id'] as String?,
      productName: json['product_name'] as String,
      budgetCategory: BudgetCategory.fromApi(json['budget_category'] as String),
      amount: (json['amount'] as num).toDouble(),
      count: json['count'] as int,
    );
  }

  /// Vide pour la ligne « Déjeuner » (déjeuners au prix unique, sans produit).
  final String? productId;
  final String productName;
  final BudgetCategory budgetCategory;
  final double amount;
  final int count;
}

/// Sous-ensemble de `DailyReport` (app.schemas.report) utile au dashboard, à
/// l'onglet petit-déjeuner et à l'onglet Rapports : le total consommé un
/// jour donné, ventilé par ligne budgétaire et par produit.
class DailyReport {
  DailyReport({
    required this.consumedOn,
    required this.currency,
    required this.byCategory,
    required this.byProduct,
    required this.total,
    required this.employeeCount,
    required this.count,
  });

  factory DailyReport.fromJson(Map<String, dynamic> json) {
    return DailyReport(
      consumedOn: DateTime.parse(json['consumed_on'] as String),
      currency: json['currency'] as String,
      byCategory: (json['by_category'] as List<dynamic>)
          .map((item) => CategoryTotal.fromJson(item as Map<String, dynamic>))
          .toList(),
      byProduct: (json['by_product'] as List<dynamic>)
          .map((item) => ProductTotal.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num).toDouble(),
      employeeCount: json['employee_count'] as int,
      count: json['count'] as int,
    );
  }

  final DateTime consumedOn;
  final String currency;
  final List<CategoryTotal> byCategory;
  final List<ProductTotal> byProduct;
  final double total;
  final int employeeCount;
  final int count;

  int countFor(BudgetCategory category) => categoryTotal(category).count;

  double amountFor(BudgetCategory category) => categoryTotal(category).amount;

  /// Le total d'une ligne budgétaire, ou un total à zéro si elle n'apparaît
  /// pas dans le rapport (rien consommé sur cette ligne ce jour-là).
  CategoryTotal categoryTotal(BudgetCategory category) {
    return byCategory.firstWhere(
      (item) => item.category == category,
      orElse: () => CategoryTotal(category: category, amount: 0, count: 0),
    );
  }
}
