from datetime import date

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.daily_meal import DailyMeal
from app.models.meal_status import MealStatus
from app.models.product import Product


def get_by_id(db: Session, meal_id: str) -> DailyMeal | None:
    return db.get(DailyMeal, meal_id)


def get_by_date(db: Session, service_date: date) -> DailyMeal | None:
    stmt = select(DailyMeal).where(DailyMeal.service_date == service_date)

    return db.execute(stmt).scalar_one_or_none()


def list_meals(
    db: Session,
    status: MealStatus | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[DailyMeal]:
    stmt = select(DailyMeal).order_by(DailyMeal.service_date.desc())

    if status is not None:
        stmt = stmt.where(DailyMeal.status == status)

    if date_from is not None:
        stmt = stmt.where(DailyMeal.service_date >= date_from)

    if date_to is not None:
        stmt = stmt.where(DailyMeal.service_date <= date_to)

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())


def get_products_by_ids(db: Session, product_ids: list[str]) -> list[Product]:
    if not product_ids:
        return []

    stmt = select(Product).where(Product.id.in_(product_ids))

    return list(db.execute(stmt).scalars())


def create(db: Session, meal: DailyMeal) -> DailyMeal:
    db.add(meal)
    db.commit()
    db.refresh(meal)

    return meal


def save(db: Session, meal: DailyMeal) -> DailyMeal:
    db.commit()
    db.refresh(meal)

    return meal


def delete(db: Session, meal: DailyMeal) -> None:
    db.delete(meal)
    db.commit()
