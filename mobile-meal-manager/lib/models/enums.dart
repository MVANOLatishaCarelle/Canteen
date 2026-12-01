/// Rôle d'un compte utilisateur — miroir de `app.models.role.UserRole` côté API.
enum UserRole {
  employee,
  mealManager,
  admin;

  static UserRole fromApi(String value) {
    switch (value) {
      case 'MEAL_MANAGER':
        return UserRole.mealManager;
      case 'ADMIN':
        return UserRole.admin;
      case 'EMPLOYEE':
      default:
        return UserRole.employee;
    }
  }

  String get label {
    switch (this) {
      case UserRole.employee:
        return 'Employé';
      case UserRole.mealManager:
        return 'Meal Manager';
      case UserRole.admin:
        return 'Administrateur';
    }
  }
}

/// Statut d'un repas du jour — `app.models.meal_status.MealStatus`.
enum MealStatus {
  draft,
  published;

  static MealStatus fromApi(String value) =>
      value == 'PUBLISHED' ? MealStatus.published : MealStatus.draft;

  String get apiValue => this == MealStatus.published ? 'PUBLISHED' : 'DRAFT';

  String get label => this == MealStatus.published ? 'Publié' : 'Brouillon';
}

/// Type d'une commande — `app.models.order_type.OrderType`.
enum OrderType {
  breakfast,
  avocado;

  static OrderType fromApi(String value) =>
      value == 'AVOCADO' ? OrderType.avocado : OrderType.breakfast;

  String get apiValue => this == OrderType.avocado ? 'AVOCADO' : 'BREAKFAST';

  String get label => this == OrderType.avocado ? 'Avocat' : 'Petit-déjeuner';
}

/// Statut d'une commande — `app.models.order_status.OrderStatus`, avec le
/// cycle de vie autorisé côté API :
/// PENDING → CONFIRMED → COMPLETED, ou PENDING → CANCELLED / REFUSED.
enum OrderStatus {
  pending,
  confirmed,
  completed,
  received,
  cancelled,

  /// Écartée par le gestionnaire parce qu'arrivée trop tard.
  refused;

  static OrderStatus fromApi(String value) {
    switch (value) {
      case 'CONFIRMED':
        return OrderStatus.confirmed;
      case 'COMPLETED':
        return OrderStatus.completed;
      case 'RECEIVED':
        return OrderStatus.received;
      case 'CANCELLED':
        return OrderStatus.cancelled;
      case 'REFUSED':
        return OrderStatus.refused;
      case 'PENDING':
      default:
        return OrderStatus.pending;
    }
  }

  String get apiValue {
    switch (this) {
      case OrderStatus.pending:
        return 'PENDING';
      case OrderStatus.confirmed:
        return 'CONFIRMED';
      case OrderStatus.completed:
        return 'COMPLETED';
      case OrderStatus.received:
        return 'RECEIVED';
      case OrderStatus.cancelled:
        return 'CANCELLED';
      case OrderStatus.refused:
        return 'REFUSED';
    }
  }

  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'En attente';
      case OrderStatus.confirmed:
        return 'Confirmée';
      case OrderStatus.completed:
        return 'Distribuée';
      case OrderStatus.received:
        return 'Reçue';
      case OrderStatus.cancelled:
        return 'Annulée';
      case OrderStatus.refused:
        return 'Refusée';
    }
  }
}

/// Ligne budgétaire — `app.models.budget_category.BudgetCategory`. Distincte
/// du type de commande : l'avocat comme le petit-déjeuner ont chacun leur
/// propre plafond mensuel.
enum BudgetCategory {
  breakfast,
  lunch,
  avocado;

  static BudgetCategory fromApi(String value) {
    switch (value) {
      case 'LUNCH':
        return BudgetCategory.lunch;
      case 'AVOCADO':
        return BudgetCategory.avocado;
      case 'BREAKFAST':
      default:
        return BudgetCategory.breakfast;
    }
  }

  String get apiValue {
    switch (this) {
      case BudgetCategory.breakfast:
        return 'BREAKFAST';
      case BudgetCategory.lunch:
        return 'LUNCH';
      case BudgetCategory.avocado:
        return 'AVOCADO';
    }
  }

  String get label {
    switch (this) {
      case BudgetCategory.breakfast:
        return 'Petit-déjeuner';
      case BudgetCategory.lunch:
        return 'Déjeuner';
      case BudgetCategory.avocado:
        return 'Avocat';
    }
  }
}
