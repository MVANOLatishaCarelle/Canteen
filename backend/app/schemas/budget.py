from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field, field_serializer

from app.models.budget_category import BudgetCategory
from app.schemas.employee import EmployeeResponse


class MonthlyBudgetSetRequest(BaseModel):
    """Les plafonds qu'un employé se fixe pour un mois (création ou
    modification : la requête remplace les plafonds existants)."""

    breakfast_limit: Decimal = Field(ge=0, max_digits=12, decimal_places=2)
    lunch_limit: Decimal = Field(ge=0, max_digits=12, decimal_places=2)
    avocado_limit: Decimal = Field(ge=0, max_digits=12, decimal_places=2)
    global_limit: Decimal | None = Field(
        default=None,
        ge=0,
        max_digits=12,
        decimal_places=2,
        description=(
            "Plafond global facultatif. Ce n'est pas la somme des trois : "
            "il s'applique en plus, et peut être inférieur à leur total."
        ),
    )


class MonthlyBudgetResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    employee: EmployeeResponse
    year: int
    month: int
    breakfast_limit: Decimal
    lunch_limit: Decimal
    avocado_limit: Decimal
    global_limit: Decimal | None
    created_at: datetime
    updated_at: datetime

    @field_serializer(
        "breakfast_limit", "lunch_limit", "avocado_limit", "global_limit"
    )
    def serialize_limit(self, limit: Decimal | None) -> float | None:
        return None if limit is None else float(limit)


class BudgetLineStatus(BaseModel):
    category: BudgetCategory | None = Field(
        default=None,
        description="null pour la ligne globale.",
    )
    limit: float | None
    consumed: float
    remaining: float | None
    exceeded: bool


class BudgetStatusResponse(BaseModel):
    employee: EmployeeResponse
    year: int
    month: int
    has_budget: bool
    lines: list[BudgetLineStatus]
    global_line: BudgetLineStatus
