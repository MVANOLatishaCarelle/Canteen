import 'enums.dart';
import 'product.dart';

/// Miroir de `DailyMealResponse` (app.schemas.daily_meal).
class DailyMeal {
  DailyMeal({
    required this.id,
    required this.serviceDate,
    required this.status,
    required this.products,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.publishedAt,
  });

  factory DailyMeal.fromJson(Map<String, dynamic> json) {
    return DailyMeal(
      id: json['id'] as String,
      serviceDate: DateTime.parse(json['service_date'] as String),
      description: json['description'] as String?,
      status: MealStatus.fromApi(json['status'] as String),
      publishedAt: json['published_at'] != null
          ? DateTime.parse(json['published_at'] as String)
          : null,
      products: (json['products'] as List<dynamic>)
          .map((item) => Product.fromJson(item as Map<String, dynamic>))
          .toList(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  final String id;
  final DateTime serviceDate;
  final String? description;
  final MealStatus status;
  final DateTime? publishedAt;
  final List<Product> products;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPublished => status == MealStatus.published;
  bool get canPublish => status == MealStatus.draft && products.isNotEmpty;
}
