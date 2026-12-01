import '../core/format.dart';
import 'enums.dart';

/// Miroir de `ProductCategoryResponse` (app.schemas.product_category).
class ProductCategory {
  ProductCategory({required this.id, required this.name});

  factory ProductCategory.fromJson(Map<String, dynamic> json) {
    return ProductCategory(
        id: json['id'] as String, name: json['name'] as String);
  }

  final String id;
  final String name;
}

/// Miroir de `ProductResponse` (app.schemas.product).
class Product {
  Product({
    required this.id,
    required this.name,
    required this.category,
    required this.budgetCategory,
    required this.isAvailable,
    this.price,
    this.description,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      category:
          ProductCategory.fromJson(json['category'] as Map<String, dynamic>),
      budgetCategory: BudgetCategory.fromApi(json['budget_category'] as String),
      price: (json['price'] as num?)?.toDouble(),
      isAvailable: json['is_available'] as bool,
    );
  }

  final String id;
  final String name;
  final String? description;
  final ProductCategory category;
  final BudgetCategory budgetCategory;

  /// Vide pour un produit du déjeuner : il est inclus dans le prix unique du
  /// déjeuner, qui couvre tout le menu du jour.
  final double? price;
  final bool isAvailable;

  bool get isIncludedInLunch => price == null;

  /// Le prix affiché : le montant, ou « Inclus au déjeuner ».
  String get priceLabel =>
      price == null ? 'Inclus au déjeuner' : formatAmount(price!);

  Product copyWith({bool? isAvailable}) {
    return Product(
      id: id,
      name: name,
      description: description,
      category: category,
      budgetCategory: budgetCategory,
      price: price,
      isAvailable: isAvailable ?? this.isAvailable,
    );
  }
}
