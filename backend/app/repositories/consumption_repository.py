from datetime import date

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus


def get_by_id(db: Session, consumption_id: str) -> Consumption | None:
    """Une consommation du registre : seul un repas servi y figure."""
    consumption = db.get(Consumption, consumption_id)

    if consumption is None or consumption.status is not ConsumptionStatus.SERVED:
        return None

    return consumption


def _filtered(
    stmt,
    employee_id: str | None,
    product_id: str | None,
    daily_meal_id: str | None,
    date_from: date | None,
    date_to: date | None,
    budget_category: BudgetCategory | None = None,
):
    stmt = stmt.where(Consumption.status == ConsumptionStatus.SERVED)

    if budget_category is not None:
        stmt = stmt.where(Consumption.budget_category == budget_category)

    if employee_id is not None:
        stmt = stmt.where(Consumption.employee_id == employee_id)

    if product_id is not None:
        stmt = stmt.where(Consumption.product_id == product_id)

    if daily_meal_id is not None:
        stmt = stmt.where(Consumption.daily_meal_id == daily_meal_id)

    if date_from is not None:
        stmt = stmt.where(Consumption.consumed_on >= date_from)

    if date_to is not None:
        stmt = stmt.where(Consumption.consumed_on <= date_to)

    return stmt


def list_consumptions(
    db: Session,
    employee_id: str | None = None,
    product_id: str | None = None,
    daily_meal_id: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = 0,
    limit: int = 50,
    budget_category: BudgetCategory | None = None,
) -> list[Consumption]:
    stmt = select(Consumption).order_by(
        Consumption.consumed_on.desc(),
        Consumption.created_at.desc(),
    )
    stmt = _filtered(
        stmt, employee_id, product_id, daily_meal_id, date_from, date_to,
        budget_category,
    )

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())


def summarize(
    db: Session,
    employee_id: str | None = None,
    product_id: str | None = None,
    daily_meal_id: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
) -> tuple[int, float]:
    """Nombre de consommations et montant total, sur le même filtre."""
    stmt = select(
        func.coalesce(func.sum(Consumption.quantity), 0),
        func.coalesce(func.sum(Consumption.amount), 0),
    )
    stmt = _filtered(
        stmt, employee_id, product_id, daily_meal_id, date_from, date_to
    )

    count, total = db.execute(stmt).one()

    return int(count), float(total)


def create(db: Session, consumption: Consumption) -> Consumption:
    db.add(consumption)
    db.commit()
    db.refresh(consumption)

    return consumption


def create_many(db: Session, consumptions: list[Consumption]) -> list[Consumption]:
    """Insère plusieurs consommations dans une même transaction."""
    db.add_all(consumptions)
    db.commit()

    return consumptions


def exists_for(
    db: Session,
    employee_id: str,
    consumed_on: date,
    product_id: str,
) -> bool:
    stmt = select(Consumption.id).where(
        Consumption.employee_id == employee_id,
        Consumption.consumed_on == consumed_on,
        Consumption.product_id == product_id,
        Consumption.status == ConsumptionStatus.SERVED,
    )

    return db.execute(stmt).first() is not None


def lunch_served_on(db: Session, employee_id: str, consumed_on: date) -> bool:
    """L'employé a-t-il déjà déjeuné ce jour-là ?"""
    stmt = select(Consumption.id).where(
        Consumption.employee_id == employee_id,
        Consumption.consumed_on == consumed_on,
        Consumption.budget_category == BudgetCategory.LUNCH,
        Consumption.status == ConsumptionStatus.SERVED,
    )

    return db.execute(stmt.limit(1)).first() is not None
