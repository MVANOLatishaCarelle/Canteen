from datetime import datetime
from decimal import Decimal

from sqlalchemy import CheckConstraint, DateTime, Integer, Numeric
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.sql import func

from app.core.database import Base


# Identifiant de l'unique ligne de réglages.
SETTINGS_ROW_ID = 1


class AppSettings(Base):
    """Réglages du réfectoire, sur une seule ligne (id = 1).

    `lunch_price` est le prix unique du déjeuner : l'employé reçoit tout le
    menu du jour pour ce prix, les produits du déjeuner n'ont donc pas de prix
    propre. Vide tant que l'Admin ne l'a pas renseigné."""

    __tablename__ = "app_settings"

    __table_args__ = (
        CheckConstraint("id = 1", name="ck_app_settings_single_row"),
        CheckConstraint("lunch_price >= 0", name="ck_app_settings_lunch_price_positive"),
    )

    id: Mapped[int] = mapped_column(
        Integer, primary_key=True, autoincrement=False, default=SETTINGS_ROW_ID
    )

    lunch_price: Mapped[Decimal | None] = mapped_column(Numeric(10, 2), nullable=True)

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )

    def __repr__(self) -> str:
        return f"<AppSettings lunch_price={self.lunch_price}>"
