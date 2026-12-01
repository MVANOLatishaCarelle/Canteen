import 'enums.dart';

/// Miroir de `BudgetLineStatus` (app.schemas.budget) : consommé / plafond /
/// restant pour une ligne budgétaire donnée, ou pour la ligne globale quand
/// `category` est `null`.
class BudgetLine {
  BudgetLine({
    required this.category,
    required this.limit,
    required this.consumed,
    required this.remaining,
    required this.exceeded,
  });

  factory BudgetLine.fromJson(Map<String, dynamic> json) {
    return BudgetLine(
      category: json['category'] != null
          ? BudgetCategory.fromApi(json['category'] as String)
          : null,
      limit: json['limit'] != null ? (json['limit'] as num).toDouble() : null,
      consumed: (json['consumed'] as num).toDouble(),
      remaining: json['remaining'] != null
          ? (json['remaining'] as num).toDouble()
          : null,
      exceeded: json['exceeded'] as bool,
    );
  }

  final BudgetCategory? category;
  final double? limit;
  final double consumed;
  final double? remaining;
  final bool exceeded;

  /// Fraction consommée du plafond (0 à 1, au-delà si dépassé) — `null` sans
  /// plafond défini, auquel cas rien n'est à signaler.
  double? get usageRatio =>
      limit == null || limit == 0 ? null : consumed / limit!;

  bool get isNearLimit => (usageRatio ?? 0) >= 0.8 && !exceeded;
}

/// Miroir de `BudgetStatusResponse` (app.schemas.budget).
class BudgetStatus {
  BudgetStatus({
    required this.year,
    required this.month,
    required this.hasBudget,
    required this.lines,
    required this.globalLine,
  });

  factory BudgetStatus.fromJson(Map<String, dynamic> json) {
    return BudgetStatus(
      year: json['year'] as int,
      month: json['month'] as int,
      hasBudget: json['has_budget'] as bool,
      lines: (json['lines'] as List<dynamic>)
          .map((item) => BudgetLine.fromJson(item as Map<String, dynamic>))
          .toList(),
      globalLine:
          BudgetLine.fromJson(json['global_line'] as Map<String, dynamic>),
    );
  }

  final int year;
  final int month;
  final bool hasBudget;
  final List<BudgetLine> lines;
  final BudgetLine globalLine;

  BudgetLine? lineFor(BudgetCategory category) {
    for (final line in lines) {
      if (line.category == category) return line;
    }
    return null;
  }
}
