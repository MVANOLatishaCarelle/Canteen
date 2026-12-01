from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field, field_serializer, model_validator

from app.models.budget_category import BudgetCategory
from app.schemas.employee import EmployeeResponse
from app.schemas.product import ProductResponse


class _CounterIdentification(BaseModel):
    """Identifier l'employé soit par son `employee_id`, soit directement par
    l'empreinte lue au comptoir (`fingerprint_code`)."""

    employee_id: str | None = None
    fingerprint_code: str | None = Field(default=None, min_length=8, max_length=4096)

    consumed_on: date | None = Field(
        default=None,
        description="Par défaut : la date du jour.",
    )
    note: str | None = Field(default=None, max_length=500)

    @model_validator(mode="after")
    def check_identification(self):
        if (self.employee_id is None) == (self.fingerprint_code is None):
            raise ValueError(
                "Renseignez soit employee_id, soit fingerprint_code (pas les deux)."
            )

        return self


class ConsumptionCreateRequest(_CounterIdentification):
    """Un produit servi à l'unité (petit-déjeuner, avocat). Le déjeuner, lui,
    s'enregistre avec `LunchConsumptionCreateRequest`."""

    product_id: str
    daily_meal_id: str | None = None
    quantity: int = Field(default=1, ge=1, le=20)
    amount: Decimal | None = Field(
        default=None,
        ge=0,
        max_digits=10,
        decimal_places=2,
        description="Montant total de la ligne. Par défaut : prix du produit × quantité.",
    )


class LunchConsumptionCreateRequest(_CounterIdentification):
    """Un déjeuner : l'employé reçoit tout le menu du jour `consumed_on`, au
    prix unique du déjeuner."""


class ConsumptionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    employee: EmployeeResponse
    # Vide pour un déjeuner : la ligne couvre tout le menu du jour.
    product: ProductResponse | None
    # Ce qui a été servi : le nom du produit, ou « Déjeuner ».
    label: str
    daily_meal_id: str | None
    consumed_on: date
    budget_category: BudgetCategory
    quantity: int
    amount: Decimal
    note: str | None
    identified_by_fingerprint: bool
    recorded_by_email: str
    created_at: datetime

    @field_serializer("amount")
    def serialize_amount(self, amount: Decimal) -> float:
        return float(amount)
