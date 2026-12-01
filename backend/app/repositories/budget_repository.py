from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.monthly_budget import MonthlyBudget
from app.models.product import Product
from app.models.user import User


def get_by_id(db: Session, budget_id: str) -> MonthlyBudget | None:
    return db.get(MonthlyBudget, budget_id)


def get_for_period(
    db: Session,
    employee_id: str,
    year: int,
    month: int,
) -> MonthlyBudget | None:
    stmt = select(MonthlyBudget).where(
        MonthlyBudget.employee_id == employee_id,
        MonthlyBudget.year == year,
        MonthlyBudget.month == month,
    )

    return db.execute(stmt).scalar_one_or_none()


def for_months(
    db: Session,
    first: tuple[int, int],
    last: tuple[int, int],
) -> dict[tuple[str, int, int], MonthlyBudget]:
    """Tous les plafonds d'un intervalle de mois (bornes incluses), indexés
    par (employé, année, mois) — une seule requête au lieu d'une par ligne."""
    index = MonthlyBudget.year * 12 + MonthlyBudget.month

    stmt = select(MonthlyBudget).where(
        index >= first[0] * 12 + first[1],
        index <= last[0] * 12 + last[1],
    )

    return {
        (budget.employee_id, budget.year, budget.month): budget
        for budget in db.execute(stmt).scalars()
    }


def list_budgets(
    db: Session,
    employee_id: str | None = None,
    year: int | None = None,
    month: int | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[MonthlyBudget]:
    # Du mois le plus récent au plus ancien, puis par nom d'employé.
    stmt = (
        select(MonthlyBudget)
        .join(User, User.id == MonthlyBudget.employee_id)
        .order_by(
            MonthlyBudget.year.desc(),
            MonthlyBudget.month.desc(),
            User.last_name,
            User.first_name,
            MonthlyBudget.id,
        )
    )

    if employee_id is not None:
        stmt = stmt.where(MonthlyBudget.employee_id == employee_id)

    if year is not None:
        stmt = stmt.where(MonthlyBudget.year == year)

    if month is not None:
        stmt = stmt.where(MonthlyBudget.month == month)

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())


def consumed_by_category(
    db: Session,
    employee_id: str,
    year: int,
    month: int,
) -> dict[BudgetCategory, float]:
    """Montant déjà consommé sur le mois, ligne budgétaire par ligne."""
    stmt = (
        select(Consumption.budget_category, func.coalesce(func.sum(Consumption.amount), 0))
        .where(
            Consumption.employee_id == employee_id,
            Consumption.status == ConsumptionStatus.SERVED,
            func.extract("year", Consumption.consumed_on) == year,
            func.extract("month", Consumption.consumed_on) == month,
        )
        .group_by(Consumption.budget_category)
    )

    return {category: float(total) for category, total in db.execute(stmt)}


def open_orders_by_category(
    db: Session,
    employee_id: str,
    year: int,
    month: int,
    exclude_order_ref: str | None = None,
) -> dict[BudgetCategory, float]:
    """Montant des commandes du mois pas encore servies (en attente ou
    confirmées), estimé au prix actuel, ligne budgétaire par ligne."""
    stmt = (
        select(
            Consumption.budget_category,
            func.coalesce(func.sum(Product.price * Consumption.quantity), 0),
        )
        .join(Product, Product.id == Consumption.product_id)
        .where(
            Consumption.employee_id == employee_id,
            Consumption.status.in_((ConsumptionStatus.ORDERED, ConsumptionStatus.CONFIRMED)),
            func.extract("year", Consumption.consumed_on) == year,
            func.extract("month", Consumption.consumed_on) == month,
        )
        .group_by(Consumption.budget_category)
    )

    if exclude_order_ref is not None:
        stmt = stmt.where(Consumption.order_ref != exclude_order_ref)

    return {category: float(total) for category, total in db.execute(stmt)}


def create(db: Session, budget: MonthlyBudget) -> MonthlyBudget:
    db.add(budget)
    db.commit()
    db.refresh(budget)

    return budget


def save(db: Session, budget: MonthlyBudget) -> MonthlyBudget:
    db.commit()
    db.refresh(budget)

    return budget


def delete(db: Session, budget: MonthlyBudget) -> None:
    db.delete(budget)
    db.commit()
