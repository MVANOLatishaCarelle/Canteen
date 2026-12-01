"""Les commandes n'ont plus de table propre : ce sont des consommations dont le
statut n'est pas encore « servi », regroupées par `order_ref`."""
from datetime import date

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.order_status import OrderStatus


def rows_by_ref(db: Session, order_ref: str) -> list[Consumption]:
    stmt = (
        select(Consumption)
        .where(Consumption.order_ref == order_ref)
        .order_by(Consumption.created_at, Consumption.id)
    )

    return list(db.execute(stmt).scalars())


def active_rows(
    db: Session,
    user_id: str,
    service_date: date,
    category: BudgetCategory,
) -> list[Consumption]:
    """Les lignes d'une commande non annulée d'un employé pour une date et une
    ligne budgétaire données."""
    stmt = select(Consumption).where(
        Consumption.employee_id == user_id,
        Consumption.consumed_on == service_date,
        Consumption.budget_category == category,
        Consumption.order_ref.is_not(None),
        Consumption.status != ConsumptionStatus.CANCELLED,
    )

    return list(db.execute(stmt).scalars())


def list_rows(
    db: Session,
    user_id: str | None = None,
    status: ConsumptionStatus | None = None,
    category: BudgetCategory | None = None,
    service_date: date | None = None,
    received: bool | None = None,
    refused: bool | None = None,
) -> list[Consumption]:
    """`received` distingue, parmi les commandes servies, celles que l'employé
    a confirmées (True) de celles qui ne le sont pas encore (False). `refused`
    sépare de même, parmi les annulées, les refus du gestionnaire."""
    stmt = (
        select(Consumption)
        .where(Consumption.order_ref.is_not(None))
        .order_by(Consumption.consumed_on.desc(), Consumption.created_at.desc())
    )

    if user_id is not None:
        stmt = stmt.where(Consumption.employee_id == user_id)

    if status is not None:
        stmt = stmt.where(Consumption.status == status)

    if received is True:
        stmt = stmt.where(Consumption.received_at.is_not(None))
    elif received is False:
        stmt = stmt.where(Consumption.received_at.is_(None))

    if refused is True:
        stmt = stmt.where(Consumption.refused_at.is_not(None))
    elif refused is False:
        stmt = stmt.where(Consumption.refused_at.is_(None))

    if category is not None:
        stmt = stmt.where(Consumption.budget_category == category)

    if service_date is not None:
        stmt = stmt.where(Consumption.consumed_on == service_date)

    return list(db.execute(stmt).scalars())


def add_all(db: Session, rows: list[Consumption]) -> list[Consumption]:
    db.add_all(rows)
    db.commit()

    for row in rows:
        db.refresh(row)

    return rows


def save(db: Session) -> None:
    db.commit()


def delete_rows(db: Session, rows: list[Consumption]) -> None:
    for row in rows:
        db.delete(row)

    db.flush()


_TO_API = {
    ConsumptionStatus.ORDERED: OrderStatus.PENDING,
    ConsumptionStatus.CONFIRMED: OrderStatus.CONFIRMED,
    ConsumptionStatus.SERVED: OrderStatus.COMPLETED,
    ConsumptionStatus.CANCELLED: OrderStatus.CANCELLED,
}


def count_by_status(
    db: Session,
    service_date: date | None = None,
) -> dict[OrderStatus, int]:
    """Nombre de commandes (et non de lignes) par statut. Parmi les commandes
    servies, celles que l'employé a confirmées comptent comme « reçues » ;
    parmi les annulées, les refus comptent comme « refusées »."""
    received = Consumption.received_at.is_not(None)
    refused = Consumption.refused_at.is_not(None)

    stmt = (
        select(
            Consumption.status,
            received,
            refused,
            func.count(func.distinct(Consumption.order_ref)),
        )
        .where(Consumption.order_ref.is_not(None))
        .group_by(Consumption.status, received, refused)
    )

    if service_date is not None:
        stmt = stmt.where(Consumption.consumed_on == service_date)

    counts: dict[OrderStatus, int] = {}

    for row_status, is_received, is_refused, count in db.execute(stmt).all():
        if row_status is ConsumptionStatus.SERVED and is_received:
            api_status = OrderStatus.RECEIVED
        elif row_status is ConsumptionStatus.CANCELLED and is_refused:
            api_status = OrderStatus.REFUSED
        else:
            api_status = _TO_API[row_status]

        counts[api_status] = counts.get(api_status, 0) + int(count)

    return counts


def has_pending_rows_for_product(db: Session, product_id: str) -> bool:
    """Le produit figure-t-il dans une commande pas encore servie ni annulée ?"""
    stmt = select(Consumption.id).where(
        Consumption.product_id == product_id,
        Consumption.status.in_((ConsumptionStatus.ORDERED, ConsumptionStatus.CONFIRMED)),
    )

    return db.execute(stmt.limit(1)).first() is not None
