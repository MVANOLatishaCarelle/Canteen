from datetime import date

from pydantic import BaseModel

from app.models.budget_category import BudgetCategory
from app.schemas.employee import EmployeeResponse


class DailyAmount(BaseModel):
    """Étape « Daily amount » : ce qu'un employé a consommé un jour donné."""

    consumed_on: date
    amount: float
    count: int


class DailyDebtResponse(BaseModel):
    employee: EmployeeResponse
    date_from: date
    date_to: date
    currency: str
    days: list[DailyAmount]
    total: float
    count: int


class DebtLine(BaseModel):
    category: BudgetCategory
    amount: float
    count: int
    limit: float | None = None
    over_limit: bool = False


class MonthlyDebtResponse(BaseModel):
    """Étape « Employee debt » : le dû d'un employé pour un mois."""

    employee: EmployeeResponse
    year: int
    month: int
    currency: str
    lines: list[DebtLine]
    total: float
    count: int
    global_limit: float | None = None
    over_global_limit: bool = False


class EmployeeDebtRow(BaseModel):
    employee: EmployeeResponse
    breakfast: float
    lunch: float
    avocado: float
    total: float
    count: int


class DebtSummaryResponse(BaseModel):
    """Le récapitulatif de fin de mois, tous employés confondus."""

    year: int
    month: int
    currency: str
    rows: list[EmployeeDebtRow]
    grand_total: float
    employee_count: int
