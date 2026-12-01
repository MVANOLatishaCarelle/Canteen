import uuid
from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    CheckConstraint,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base
from app.models.user import User


class MonthlyBudget(Base):
    """Plafonds mensuels d'un employé : un montant par catégorie, plus un
    plafond global facultatif qui s'applique en plus des trois autres."""

    __tablename__ = "monthly_budgets"

    __table_args__ = (
        UniqueConstraint(
            "employee_id",
            "year",
            "month",
            name="uq_monthly_budgets_employee_period",
        ),
        CheckConstraint("month BETWEEN 1 AND 12", name="ck_monthly_budgets_month"),
        CheckConstraint(
            "breakfast_limit >= 0 AND lunch_limit >= 0 AND avocado_limit >= 0",
            name="ck_monthly_budgets_limits_positive",
        ),
    )

    id: Mapped[str] = mapped_column(
        String(36),
        primary_key=True,
        default=lambda: str(uuid.uuid4()),
    )

    employee_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )

    year: Mapped[int] = mapped_column(Integer, nullable=False, index=True)
    month: Mapped[int] = mapped_column(Integer, nullable=False, index=True)

    breakfast_limit: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)
    lunch_limit: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)
    avocado_limit: Mapped[Decimal] = mapped_column(Numeric(12, 2), nullable=False)

    # Facultatif : n'est pas la somme des trois, mais une limite supplémentaire.
    global_limit: Mapped[Decimal | None] = mapped_column(
        Numeric(12, 2),
        nullable=True,
    )

    employee: Mapped[User] = relationship(lazy="selectin")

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
        return f"<MonthlyBudget employee={self.employee_id} {self.year}-{self.month:02d}>"
