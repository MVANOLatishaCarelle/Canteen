import 'enums.dart';

/// Miroir de `DebtLine` (app.schemas.debt) : la consommation d'une ligne
/// budgétaire sur un mois, comparée au plafond quand il y en a un.
class DebtLine {
  DebtLine({
    required this.category,
    required this.amount,
    required this.count,
    required this.limit,
    required this.overLimit,
  });

  factory DebtLine.fromJson(Map<String, dynamic> json) {
    return DebtLine(
      category: BudgetCategory.fromApi(json['category'] as String),
      amount: (json['amount'] as num).toDouble(),
      count: json['count'] as int,
      limit: json['limit'] != null ? (json['limit'] as num).toDouble() : null,
      overLimit: json['over_limit'] as bool,
    );
  }

  final BudgetCategory category;
  final double amount;
  final int count;
  final double? limit;
  final bool overLimit;
}

/// Miroir de `MonthlyDebtResponse` (app.schemas.debt) : ce qu'un employé doit
/// pour un mois — le total est ce qui sera prélevé sur le salaire.
class MonthlyDebt {
  MonthlyDebt({
    required this.year,
    required this.month,
    required this.currency,
    required this.lines,
    required this.total,
    required this.count,
    required this.globalLimit,
    required this.overGlobalLimit,
  });

  factory MonthlyDebt.fromJson(Map<String, dynamic> json) {
    return MonthlyDebt(
      year: json['year'] as int,
      month: json['month'] as int,
      currency: json['currency'] as String,
      lines: (json['lines'] as List<dynamic>)
          .map((item) => DebtLine.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num).toDouble(),
      count: json['count'] as int,
      globalLimit: json['global_limit'] != null
          ? (json['global_limit'] as num).toDouble()
          : null,
      overGlobalLimit: json['over_global_limit'] as bool,
    );
  }

  final int year;
  final int month;
  final String currency;
  final List<DebtLine> lines;
  final double total;
  final int count;
  final double? globalLimit;
  final bool overGlobalLimit;

  DebtLine? lineFor(BudgetCategory category) {
    for (final line in lines) {
      if (line.category == category) return line;
    }
    return null;
  }
}

/// Miroir de `DailyAmount` (app.schemas.debt) : ce qu'un employé a consommé
/// un jour donné.
class DailyAmount {
  DailyAmount(
      {required this.consumedOn, required this.amount, required this.count});

  factory DailyAmount.fromJson(Map<String, dynamic> json) {
    return DailyAmount(
      consumedOn: DateTime.parse(json['consumed_on'] as String),
      amount: (json['amount'] as num).toDouble(),
      count: json['count'] as int,
    );
  }

  final DateTime consumedOn;
  final double amount;
  final int count;
}

/// Miroir de `DailyDebtResponse` (app.schemas.debt) : la consommation jour
/// par jour sur une période.
class DailyDebt {
  DailyDebt({
    required this.dateFrom,
    required this.dateTo,
    required this.currency,
    required this.days,
    required this.total,
    required this.count,
  });

  factory DailyDebt.fromJson(Map<String, dynamic> json) {
    return DailyDebt(
      dateFrom: DateTime.parse(json['date_from'] as String),
      dateTo: DateTime.parse(json['date_to'] as String),
      currency: json['currency'] as String,
      days: (json['days'] as List<dynamic>)
          .map((item) => DailyAmount.fromJson(item as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num).toDouble(),
      count: json['count'] as int,
    );
  }

  final DateTime dateFrom;
  final DateTime dateTo;
  final String currency;
  final List<DailyAmount> days;
  final double total;
  final int count;
}
