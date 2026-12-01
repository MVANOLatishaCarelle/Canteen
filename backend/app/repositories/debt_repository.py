import calendar
from datetime import date

from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.user import User
from app.repositories import report_repository


def month_bounds(year: int, month: int) -> tuple[date, date]:
    """Premier et dernier jour du mois — un intervalle de dates permet
    d'utiliser l'index sur consumed_on, contrairement à extract()."""
    last_day = calendar.monthrange(year, month)[1]

    return date(year, month, 1), date(year, month, last_day)


def daily_amounts(
    db: Session,
    employee_id: str,
    date_from: date,
    date_to: date,
) -> list[tuple[date, float, int]]:
    """Étape « Daily amount » : un total par jour."""
    return report_repository.by_day(
        db, date_from, date_to, employee_id=employee_id
    )


def monthly_by_category(
    db: Session,
    employee_id: str,
    year: int,
    month: int,
) -> dict[BudgetCategory, tuple[float, int]]:
    """Étape « Monthly aggregation » : un total par ligne budgétaire."""
    date_from, date_to = month_bounds(year, month)

    return report_repository.by_category(
        db, date_from, date_to, employee_id=employee_id
    )


def monthly_by_employee(
    db: Session,
    year: int,
    month: int,
) -> list[tuple[User, dict[BudgetCategory, float], float, int]]:
    """Le même calcul, pour tous les employés ayant consommé ce mois-là."""
    date_from, date_to = month_bounds(year, month)

    return report_repository.by_employee_and_category(db, date_from, date_to)
