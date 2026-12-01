from datetime import date
from decimal import Decimal

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.budget_category import BudgetCategory
from app.models.monthly_budget import MonthlyBudget
from app.models.user import User
from app.repositories import budget_repository
from app.schemas.budget import BudgetLineStatus, MonthlyBudgetSetRequest
from app.services import audit_service


# Quelle colonne de plafond correspond à quelle ligne budgétaire.
LIMIT_FIELDS = {
    BudgetCategory.BREAKFAST: "breakfast_limit",
    BudgetCategory.LUNCH: "lunch_limit",
    BudgetCategory.AVOCADO: "avocado_limit",
}

CATEGORY_LABELS = {
    BudgetCategory.BREAKFAST: "petit-déjeuner",
    BudgetCategory.LUNCH: "déjeuner",
    BudgetCategory.AVOCADO: "avocat",
}


def get_budget(db: Session, budget_id: str) -> MonthlyBudget:
    budget = budget_repository.get_by_id(db, budget_id)

    if budget is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Plafond introuvable.",
        )

    return budget


def list_budgets(
    db: Session,
    employee_id: str | None = None,
    year: int | None = None,
    month: int | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[MonthlyBudget]:
    return budget_repository.list_budgets(
        db,
        employee_id=employee_id,
        year=year,
        month=month,
        skip=skip,
        limit=limit,
    )


def _ensure_editable_period(year: int, month: int) -> None:
    """Un mois écoulé est clos : ses plafonds servent déjà au calcul des
    déductions, l'employé ne peut plus les changer."""
    today = date.today()

    if (year, month) < (today.year, today.month):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                f"Le mois {year}-{month:02d} est écoulé : ses plafonds ne peuvent "
                "plus être modifiés."
            ),
        )


def _ensure_not_below_consumed(
    db: Session,
    employee: User,
    year: int,
    month: int,
    payload: MonthlyBudgetSetRequest,
) -> None:
    """Un plafond ne peut pas descendre sous ce qui est déjà consommé ce mois-ci."""
    consumed = budget_repository.consumed_by_category(db, employee.id, year, month)

    for category, field in LIMIT_FIELDS.items():
        limit = float(getattr(payload, field))
        already = consumed.get(category, 0.0)

        if limit < already:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Le plafond {CATEGORY_LABELS[category]} ({limit:.0f}) est inférieur à ce "
                    f"qui a déjà été consommé en {year}-{month:02d} ({already:.0f})."
                ),
            )

    total = round(sum(consumed.values()), 2)

    if payload.global_limit is not None and float(payload.global_limit) < total:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                f"Le plafond global ({float(payload.global_limit):.0f}) est inférieur à ce "
                f"qui a déjà été consommé en {year}-{month:02d} ({total:.0f})."
            ),
        )


def set_own_budget(
    db: Session,
    employee: User,
    year: int,
    month: int,
    payload: MonthlyBudgetSetRequest,
) -> MonthlyBudget:
    """L'employé fixe lui-même ses plafonds du mois (création ou
    modification). Seuls le mois en cours et les mois à venir sont ouverts."""
    _ensure_editable_period(year, month)
    _ensure_not_below_consumed(db, employee, year, month, payload)

    budget = budget_repository.get_for_period(db, employee.id, year, month)
    limits = payload.model_dump()

    if budget is None:
        budget = budget_repository.create(
            db,
            MonthlyBudget(employee_id=employee.id, year=year, month=month, **limits),
        )
        action, verb = "budget.created", "définis"
    else:
        for field, value in limits.items():
            setattr(budget, field, value)

        budget = budget_repository.save(db, budget)
        action, verb = "budget.updated", "modifiés"

    audit_service.log(
        db,
        employee,
        action,
        f"Plafonds {year}-{month:02d} {verb} par "
        f"{employee.first_name} {employee.last_name}",
        entity_type="monthly_budget",
        entity_id=budget.id,
    )

    return budget


def _line(
    category: BudgetCategory | None,
    limit: Decimal | None,
    consumed: float,
) -> BudgetLineStatus:
    limit_value = None if limit is None else float(limit)

    return BudgetLineStatus(
        category=category,
        limit=limit_value,
        consumed=consumed,
        remaining=None if limit_value is None else round(limit_value - consumed, 2),
        exceeded=limit_value is not None and consumed > limit_value,
    )


def get_status(db: Session, employee: User, year: int, month: int) -> dict:
    """Consommé / restant, ligne par ligne, pour un employé sur un mois."""
    budget = budget_repository.get_for_period(db, employee.id, year, month)
    consumed = budget_repository.consumed_by_category(db, employee.id, year, month)

    lines = [
        _line(
            category,
            getattr(budget, LIMIT_FIELDS[category]) if budget is not None else None,
            consumed.get(category, 0.0),
        )
        for category in BudgetCategory
    ]

    return {
        "employee": employee,
        "year": year,
        "month": month,
        "has_budget": budget is not None,
        "lines": lines,
        "global_line": _line(
            None,
            budget.global_limit if budget is not None else None,
            round(sum(consumed.values()), 2),
        ),
    }


_MONTHS = (
    "janvier", "février", "mars", "avril", "mai", "juin",
    "juillet", "août", "septembre", "octobre", "novembre", "décembre",
)


def _money(value: float) -> str:
    """2600.0 → « 2 600 BIF » (espaces insécables)."""
    return f"{value:,.0f}".replace(",", "\u00a0") + f"\u00a0{settings.currency}"


def _limit_exceeded(
    label: str,
    employee: User,
    consumed_on: date,
    limit: float,
    consumed: float,
    consumed_label: str,
    requested: float,
) -> HTTPException:
    """Le refus, rédigé pour être lu tel quel à l'écran : un titre, puis une
    ligne « libellé : montant » par information."""
    return HTTPException(
        status_code=status.HTTP_409_CONFLICT,
        detail="\n".join(
            (
                f"Plafond {label} dépassé "
                f"({_MONTHS[consumed_on.month - 1]} {consumed_on.year}).",
                f"Plafond : {_money(limit)}",
                f"{consumed_label} : {_money(consumed)}",
                f"Demandé : {_money(requested)}",
                f"Reste disponible : {_money(max(limit - consumed, 0))}",
            )
        ),
    )


def ensure_within_limits(
    db: Session,
    employee: User,
    category: BudgetCategory,
    amount: Decimal,
    consumed_on: date,
    count_open_orders: bool = False,
    exclude_order_ref: str | None = None,
) -> None:
    """Refuse une consommation qui ferait dépasser un plafond du mois.

    Avec `count_open_orders` (passage ou modification d'une commande), les
    commandes du mois pas encore servies comptent aussi ; `exclude_order_ref`
    écarte la commande en cours de modification.

    Sans plafond défini pour la période, aucune limite n'est appliquée.
    """
    budget = budget_repository.get_for_period(
        db, employee.id, consumed_on.year, consumed_on.month
    )

    if budget is None:
        return

    consumed = dict(
        budget_repository.consumed_by_category(
            db, employee.id, consumed_on.year, consumed_on.month
        )
    )
    consumed_label = "Déjà consommé"

    if count_open_orders:
        reserved = budget_repository.open_orders_by_category(
            db, employee.id, consumed_on.year, consumed_on.month, exclude_order_ref
        )

        for reserved_category, total in reserved.items():
            consumed[reserved_category] = consumed.get(reserved_category, 0.0) + total

        consumed_label = "Déjà consommé ou commandé"

    requested = float(amount)

    category_limit = float(getattr(budget, LIMIT_FIELDS[category]))
    category_consumed = consumed.get(category, 0.0)

    if category_consumed + requested > category_limit:
        raise _limit_exceeded(
            CATEGORY_LABELS[category], employee, consumed_on,
            category_limit, category_consumed, consumed_label, requested,
        )

    if budget.global_limit is None:
        return

    global_limit = float(budget.global_limit)
    global_consumed = sum(consumed.values())

    if global_consumed + requested > global_limit:
        raise _limit_exceeded(
            "global", employee, consumed_on,
            global_limit, global_consumed, consumed_label, requested,
        )
