import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    Enum,
    ForeignKey,
    Numeric,
    String,
    Text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base
from app.models.budget_category import BudgetCategory
from app.models.product_category import ProductCategory


class Product(Base):
    __tablename__ = "products"

    __table_args__ = (
        CheckConstraint("price >= 0", name="ck_products_price_positive"),
        # Le déjeuner a un prix unique (AppSettings.lunch_price) : ses produits
        # n'ont pas de prix propre, tous les autres en ont un.
        CheckConstraint(
            "(budget_category = 'LUNCH') = (price IS NULL)",
            name="ck_products_price_by_budget_line",
        ),
    )

    id: Mapped[str] = mapped_column(
        String(36),
        primary_key=True,
        default=lambda: str(uuid.uuid4()),
    )

    name: Mapped[str] = mapped_column(
        String(150),
        unique=True,
        nullable=False,
        index=True,
    )

    description: Mapped[str | None] = mapped_column(Text, nullable=True)

    category_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("product_categories.id", ondelete="RESTRICT"),
        nullable=False,
        index=True,
    )

    category: Mapped[ProductCategory] = relationship(lazy="selectin")

    # Ligne budgétaire sur laquelle ce produit est imputé.
    budget_category: Mapped[BudgetCategory] = mapped_column(
        Enum(BudgetCategory, name="budget_category"),
        nullable=False,
        default=BudgetCategory.LUNCH,
        server_default=BudgetCategory.LUNCH.value,
        index=True,
    )

    # Vide pour un produit du déjeuner : il est inclus dans le prix du déjeuner.
    price: Mapped[Decimal | None] = mapped_column(Numeric(10, 2), nullable=True)

    is_available: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=True,
        server_default="true",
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
        return f"<Product {self.name} ({self.category.name})>"
