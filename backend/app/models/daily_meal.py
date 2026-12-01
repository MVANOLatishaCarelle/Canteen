import uuid
from datetime import date, datetime

from sqlalchemy import (
    Column,
    Date,
    DateTime,
    Enum,
    ForeignKey,
    String,
    Table,
    Text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base
from app.models.meal_status import MealStatus
from app.models.product import Product


# Table d'association : un repas contient plusieurs produits,
# un produit peut revenir dans plusieurs repas.
daily_meal_products = Table(
    "daily_meal_products",
    Base.metadata,
    Column(
        "daily_meal_id",
        String(36),
        ForeignKey("daily_meals.id", ondelete="CASCADE"),
        primary_key=True,
    ),
    Column(
        "product_id",
        String(36),
        ForeignKey("products.id", ondelete="CASCADE"),
        primary_key=True,
    ),
)


class DailyMeal(Base):
    __tablename__ = "daily_meals"

    id: Mapped[str] = mapped_column(
        String(36),
        primary_key=True,
        default=lambda: str(uuid.uuid4()),
    )

    # Un seul repas par date de service.
    service_date: Mapped[date] = mapped_column(
        Date,
        unique=True,
        nullable=False,
        index=True,
    )

    description: Mapped[str | None] = mapped_column(Text, nullable=True)

    status: Mapped[MealStatus] = mapped_column(
        Enum(MealStatus, name="meal_status"),
        nullable=False,
        default=MealStatus.DRAFT,
        server_default=MealStatus.DRAFT.value,
        index=True,
    )

    published_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True),
        nullable=True,
    )

    products: Mapped[list[Product]] = relationship(
        secondary=daily_meal_products,
        lazy="selectin",
        order_by=Product.name,
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False,
    )

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )

    def __repr__(self) -> str:
        return f"<DailyMeal {self.service_date} ({self.status.value})>"
