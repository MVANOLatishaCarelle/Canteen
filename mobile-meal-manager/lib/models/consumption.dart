import 'enums.dart';
import 'employee.dart';
import 'product.dart';

/// Miroir de `ConsumptionResponse` (app.schemas.consumption).
class Consumption {
  Consumption({
    required this.id,
    required this.employee,
    required this.label,
    required this.consumedOn,
    required this.budgetCategory,
    required this.amount,
    this.quantity = 1,
    required this.identifiedByFingerprint,
    required this.recordedByEmail,
    required this.createdAt,
    this.product,
    this.dailyMealId,
    this.note,
  });

  factory Consumption.fromJson(Map<String, dynamic> json) {
    return Consumption(
      id: json['id'] as String,
      employee: Employee.fromJson(json['employee'] as Map<String, dynamic>),
      product: json['product'] == null
          ? null
          : Product.fromJson(json['product'] as Map<String, dynamic>),
      label: json['label'] as String,
      dailyMealId: json['daily_meal_id'] as String?,
      consumedOn: DateTime.parse(json['consumed_on'] as String),
      budgetCategory: BudgetCategory.fromApi(json['budget_category'] as String),
      amount: (json['amount'] as num).toDouble(),
      quantity: json['quantity'] as int? ?? 1,
      note: json['note'] as String?,
      identifiedByFingerprint: json['identified_by_fingerprint'] as bool,
      recordedByEmail: json['recorded_by_email'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final String id;
  final Employee employee;

  /// Vide pour un déjeuner : la ligne couvre tout le menu du jour, au prix
  /// unique du déjeuner.
  final Product? product;

  /// Ce qui a été servi : le nom du produit, ou « Déjeuner ».
  final String label;
  final String? dailyMealId;
  final DateTime consumedOn;
  final BudgetCategory budgetCategory;
  final double amount;
  final int quantity;
  final String? note;
  final bool identifiedByFingerprint;
  final String recordedByEmail;
  final DateTime createdAt;
}
