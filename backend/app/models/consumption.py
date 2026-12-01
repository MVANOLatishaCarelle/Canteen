import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import (
    CheckConstraint,
    Date,
    Enum,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base
from app.models.budget_category import BudgetCategory
from app.models.consumption_status import ConsumptionStatus
from app.models.daily_meal import DailyMeal
from app.models.product import Product
from app.models.user import User


class Consumption(Base):
    """Un repas d'un employé : commandé à l'avance, confirmé, puis servi, ou
    saisi directement au comptoir (ce qui remplace la ligne du registre papier).

    Une seule classe porte la commande et la consommation : le statut dit où en
    est le repas. Plusieurs produits commandés ensemble sont plusieurs lignes
    qui partagent le même `order_ref`.

    Un déjeuner servi est une seule ligne sans produit : l'employé reçoit tout
    le menu du jour (`daily_meal_id`) au prix unique du déjeuner."""

    __tablename__ = "consumptions"

    __table_args__ = (
        CheckConstraint("amount >= 0", name="ck_consumptions_amount_positive"),
        CheckConstraint("quantity > 0", name="ck_consumptions_quantity_positive"),
        # Seul un déjeuner (le menu entier) peut être une ligne sans produit.
        CheckConstraint(
            "product_id IS NOT NULL OR budget_category = 'LUNCH'",
            name="ck_consumptions_product_or_lunch",
        ),
    )

    id: Mapped[str] = mapped_column(
        String(36),
        primary_key=True,
        default=lambda: str(uuid.uuid4()),
    )

    employee_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("users.id", ondelete="RESTRICT"),
        nullable=False,
        index=True,
    )

    # Vide pour un déjeuner : la ligne porte sur tout le menu du jour.
    product_id: Mapped[str | None] = mapped_column(
        String(36),
        ForeignKey("products.id", ondelete="RESTRICT"),
        nullable=True,
        index=True,
    )

    # Le menu auquel la consommation se rattache, quand il y en a un.
    daily_meal_id: Mapped[str | None] = mapped_column(
        String(36),
        ForeignKey("daily_meals.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )

    consumed_on: Mapped[date] = mapped_column(Date, nullable=False, index=True)

    # Recopiée depuis le produit à l'enregistrement : re-catégoriser un produit
    # ne doit pas réécrire l'historique budgétaire déjà consommé.
    budget_category: Mapped[BudgetCategory] = mapped_column(
        Enum(BudgetCategory, name="budget_category"),
        nullable=False,
        index=True,
    )

    status: Mapped[ConsumptionStatus] = mapped_column(
        Enum(ConsumptionStatus, name="consumption_status"),
        nullable=False,
        default=ConsumptionStatus.SERVED,
        server_default=ConsumptionStatus.SERVED.value,
        index=True,
    )

    quantity: Mapped[int] = mapped_column(
        Integer,
        nullable=False,
        default=1,
        server_default="1",
    )

    # Montant total de la ligne, figé au service : vide tant que le repas est
    # seulement commandé ou confirmé.
    amount: Mapped[Decimal | None] = mapped_column(Numeric(10, 2), nullable=True)

    note: Mapped[str | None] = mapped_column(Text, nullable=True)

    # Traçabilité : qui a enregistré la ligne, et via quelle empreinte.
    recorded_by_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("users.id", ondelete="RESTRICT"),
        nullable=False,
        index=True,
    )

    # Numéro de commande partagé par les lignes commandées ensemble ; vide pour
    # un repas saisi directement au comptoir.
    order_ref: Mapped[str | None] = mapped_column(String(36), nullable=True, index=True)

    confirmed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    served_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    cancelled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    # Confirmation de réception par l'employé, après le service.
    received_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    # Commande refusée par le gestionnaire (trop tard) : statut CANCELLED.
    refused_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)

    fingerprint_id: Mapped[str | None] = mapped_column(
        String(36),
        ForeignKey("fingerprints.id", ondelete="SET NULL"),
        nullable=True,
    )

    employee: Mapped[User] = relationship(lazy="selectin", foreign_keys=[employee_id])
    product: Mapped[Product | None] = relationship(lazy="selectin")
    daily_meal: Mapped[DailyMeal | None] = relationship(lazy="selectin")
    recorded_by: Mapped[User] = relationship(lazy="selectin", foreign_keys=[recorded_by_id])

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

    @property
    def employee_name(self) -> str:
        return f"{self.employee.first_name} {self.employee.last_name}"

    @property
    def is_lunch_menu(self) -> bool:
        """Déjeuner au prix unique : la ligne couvre tout le menu du jour."""
        return self.product_id is None

    @property
    def product_name(self) -> str:
        return self.product.name if self.product is not None else "Déjeuner"

    @property
    def label(self) -> str:
        """Ce qui a été servi, pour l'affichage : le produit, ou « Déjeuner »."""
        return self.product_name

    @property
    def recorded_by_email(self) -> str:
        return self.recorded_by.email

    @property
    def line_amount(self):
        """Montant de la ligne : figé une fois servie, sinon estimé au prix
        actuel du produit."""
        if self.amount is not None:
            return self.amount

        return self.product.price * self.quantity if self.product is not None else None

    @property
    def unit_price(self):
        """Prix actuel du produit (le montant, lui, est figé au service)."""
        return self.product.price if self.product is not None else None

    @property
    def identified_by_fingerprint(self) -> bool:
        return self.fingerprint_id is not None

    def __repr__(self) -> str:
        return f"<Consumption {self.consumed_on} employee={self.employee_id}>"
