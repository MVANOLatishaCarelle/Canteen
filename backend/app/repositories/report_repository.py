"""Agrégations génériques sur les consommations.

Toutes les fonctions travaillent sur un intervalle de dates et acceptent les
mêmes filtres facultatifs : c'est le socle commun des rapports et du calcul
des dettes.
"""

from datetime import date

from sqlalchemy import Select, func, select
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.department import Department
from app.models.user import User
from app.models.product import Product


def _scoped(
    stmt: Select,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
    category: BudgetCategory | None = None,
) -> Select:
    stmt = stmt.where(
        Consumption.status == ConsumptionStatus.SERVED,
        Consumption.consumed_on >= date_from,
        Consumption.consumed_on <= date_to,
    )

    if employee_id is not None:
        stmt = stmt.where(Consumption.employee_id == employee_id)

    if category is not None:
        stmt = stmt.where(Consumption.budget_category == category)

    return stmt


def by_category(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
) -> dict[BudgetCategory, tuple[float, int]]:
    stmt = select(
        Consumption.budget_category,
        func.sum(Consumption.amount),
        func.sum(Consumption.quantity),
    ).group_by(Consumption.budget_category)

    stmt = _scoped(stmt, date_from, date_to, employee_id=employee_id)

    return {
        category: (float(total), int(count))
        for category, total, count in db.execute(stmt)
    }


def by_department(
    db: Session,
    date_from: date,
    date_to: date,
    category: BudgetCategory | None = None,
) -> list[tuple[str | None, float, int]]:
    stmt = (
        select(Department.name, func.sum(Consumption.amount), func.sum(Consumption.quantity))
        .select_from(User)
        .join(Consumption, Consumption.employee_id == User.id)
        .outerjoin(Department, Department.id == User.department_id)
        .group_by(Department.name)
        .order_by(func.sum(Consumption.amount).desc())
    )

    stmt = _scoped(stmt, date_from, date_to, category=category)

    return [
        (department, float(total), int(count))
        for department, total, count in db.execute(stmt)
    ]


def by_employee(
    db: Session,
    date_from: date,
    date_to: date,
    category: BudgetCategory | None = None,
) -> list[tuple[User, float, int]]:
    stmt = (
        select(User, func.sum(Consumption.amount), func.sum(Consumption.quantity))
        .join(Consumption, Consumption.employee_id == User.id)
        .group_by(User.id)
        .order_by(func.sum(Consumption.amount).desc())
    )

    stmt = _scoped(stmt, date_from, date_to, category=category)

    return [
        (employee, float(total), int(count))
        for employee, total, count in db.execute(stmt)
    ]


def by_employee_and_category(
    db: Session,
    date_from: date,
    date_to: date,
) -> list[tuple[User, dict[BudgetCategory, float], float, int]]:
    """Une ligne par employé, ventilée par catégorie — la forme utilisée par
    le rapport journalier, le rapport mensuel et les montants à déduire."""
    stmt = (
        select(
            User,
            Consumption.budget_category,
            func.sum(Consumption.amount),
            func.sum(Consumption.quantity),
        )
        .join(Consumption, Consumption.employee_id == User.id)
        .group_by(User.id, Consumption.budget_category)
        .order_by(User.last_name, User.first_name)
    )

    stmt = _scoped(stmt, date_from, date_to)

    aggregated: dict[str, tuple[User, dict[BudgetCategory, float], float, int]] = {}

    for employee, category, total, count in db.execute(stmt):
        _, split, running_total, running_count = aggregated.setdefault(
            employee.id, (employee, {}, 0.0, 0)
        )

        split[category] = float(total)

        aggregated[employee.id] = (
            employee,
            split,
            round(running_total + float(total), 2),
            running_count + int(count),
        )

    return list(aggregated.values())


def by_product(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
    category: BudgetCategory | None = None,
) -> list[tuple[Product, float, int]]:
    stmt = (
        select(Product, func.sum(Consumption.amount), func.sum(Consumption.quantity))
        .join(Consumption, Consumption.product_id == Product.id)
        .group_by(Product.id)
        .order_by(func.sum(Consumption.amount).desc())
    )

    stmt = _scoped(stmt, date_from, date_to, employee_id=employee_id, category=category)

    return [
        (product, float(total), int(count))
        for product, total, count in db.execute(stmt)
    ]


def lunch_menus(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
    category: BudgetCategory | None = None,
) -> tuple[float, int]:
    """Montant et nombre des déjeuners au prix unique (lignes sans produit),
    qui n'apparaissent pas dans `by_product`."""
    stmt = select(
        func.coalesce(func.sum(Consumption.amount), 0),
        func.coalesce(func.sum(Consumption.quantity), 0),
    ).where(Consumption.product_id.is_(None))

    stmt = _scoped(stmt, date_from, date_to, employee_id=employee_id, category=category)

    total, count = db.execute(stmt).one()

    return float(total), int(count)


def by_day(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
    category: BudgetCategory | None = None,
) -> list[tuple[date, float, int]]:
    stmt = (
        select(
            Consumption.consumed_on,
            func.sum(Consumption.amount),
            func.sum(Consumption.quantity),
        )
        .group_by(Consumption.consumed_on)
        .order_by(Consumption.consumed_on)
    )

    stmt = _scoped(stmt, date_from, date_to, employee_id=employee_id, category=category)

    return [
        (consumed_on, float(total), int(count))
        for consumed_on, total, count in db.execute(stmt)
    ]


def consumption_bounds(
    db: Session,
    employee_id: str | None = None,
) -> tuple[date | None, date | None]:
    """Première et dernière date de consommation servie — les bornes de
    « tout l'historique ». (None, None) s'il n'y a encore rien."""
    stmt = select(
        func.min(Consumption.consumed_on),
        func.max(Consumption.consumed_on),
    ).where(Consumption.status == ConsumptionStatus.SERVED)

    if employee_id is not None:
        stmt = stmt.where(Consumption.employee_id == employee_id)

    first, last = db.execute(stmt).one()

    return first, last


def _year_month():
    return (
        func.extract("year", Consumption.consumed_on),
        func.extract("month", Consumption.consumed_on),
    )


def by_month(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
) -> dict[tuple[int, int], tuple[float, int]]:
    """Montant et nombre par mois, indexés par (année, mois) ; les mois sans
    consommation sont absents."""
    year, month = _year_month()

    stmt = select(
        year,
        month,
        func.sum(Consumption.amount),
        func.sum(Consumption.quantity),
    ).group_by(year, month)

    stmt = _scoped(stmt, date_from, date_to, employee_id=employee_id)

    return {
        (int(y), int(m)): (float(total), int(count))
        for y, m, total, count in db.execute(stmt)
    }


def by_employee_month_and_category(
    db: Session,
    date_from: date,
    date_to: date,
) -> list[tuple[User, int, int, dict[BudgetCategory, float], float, int]]:
    """Une ligne par employé et par mois, ventilée par catégorie — la forme
    des montants à déduire, qui se calculent mois par mois (paie et plafonds
    sont mensuels). Du mois le plus récent au plus ancien, puis par nom."""
    year, month = _year_month()

    stmt = (
        select(
            User,
            year,
            month,
            Consumption.budget_category,
            func.sum(Consumption.amount),
            func.sum(Consumption.quantity),
        )
        .join(Consumption, Consumption.employee_id == User.id)
        .group_by(User.id, year, month, Consumption.budget_category)
        .order_by(year.desc(), month.desc(), User.last_name, User.first_name, User.id)
    )

    stmt = _scoped(stmt, date_from, date_to)

    aggregated: dict[
        tuple[str, int, int], tuple[User, int, int, dict[BudgetCategory, float], float, int]
    ] = {}

    for employee, y, m, category, total, count in db.execute(stmt):
        key = (employee.id, int(y), int(m))
        _, _, _, split, running_total, running_count = aggregated.setdefault(
            key, (employee, int(y), int(m), {}, 0.0, 0)
        )

        split[category] = float(total)

        aggregated[key] = (
            employee,
            int(y),
            int(m),
            split,
            round(running_total + float(total), 2),
            running_count + int(count),
        )

    return list(aggregated.values())
