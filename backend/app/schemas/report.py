from datetime import date, datetime

from pydantic import BaseModel

from app.models.budget_category import BudgetCategory
from app.schemas.employee import EmployeeResponse


class CategoryTotal(BaseModel):
    category: BudgetCategory
    amount: float
    count: int


class ProductTotal(BaseModel):
    # Vide pour la ligne « Déjeuner » : les déjeuners au prix unique couvrent
    # tout le menu, sans produit propre.
    product_id: str | None
    product_name: str
    budget_category: BudgetCategory
    amount: float
    count: int


class DayTotal(BaseModel):
    consumed_on: date
    amount: float
    count: int


class MonthTotal(BaseModel):
    year: int
    month: int
    amount: float
    count: int


class DepartmentTotal(BaseModel):
    department: str | None
    amount: float
    count: int


class EmployeeTotal(BaseModel):
    employee: EmployeeResponse
    amount: float
    count: int


class EmployeeSplitRow(BaseModel):
    """Une ligne d'employé ventilée par catégorie — utilisée par le rapport
    journalier, le rapport mensuel et les montants à déduire."""

    employee: EmployeeResponse
    breakfast: float
    lunch: float
    avocado: float
    total: float
    count: int


class EmployeeReport(BaseModel):
    """Rapport par employé, sur une période libre."""

    employee: EmployeeResponse
    date_from: date
    date_to: date
    currency: str
    by_category: list[CategoryTotal]
    by_product: list[ProductTotal]
    by_day: list[DayTotal]
    # Du mois le plus récent au plus ancien, mois vides compris.
    by_month: list[MonthTotal]
    total: float
    count: int


class DailyReport(BaseModel):
    """Rapport journalier : tous les employés servis un jour donné."""

    consumed_on: date
    currency: str
    rows: list[EmployeeSplitRow]
    by_category: list[CategoryTotal]
    by_product: list[ProductTotal]
    total: float
    employee_count: int
    count: int


class MonthlyReport(BaseModel):
    """Rapport mensuel : la vue d'ensemble du réfectoire sur un mois, sur
    plusieurs mois consécutifs, ou sur tout l'historique."""

    # Premier et dernier mois couverts (AAAA-MM), bornes incluses.
    month_from: str
    month_to: str
    # Vrai pour « tout l'historique » : du premier au dernier mois consommé.
    all_months: bool
    date_from: date
    date_to: date
    currency: str
    by_category: list[CategoryTotal]
    by_department: list[DepartmentTotal]
    by_product: list[ProductTotal]
    by_day: list[DayTotal]
    # Du mois le plus récent au plus ancien, mois vides compris.
    by_month: list[MonthTotal]
    # Un employé par ligne, cumulé sur toute la période.
    rows: list[EmployeeSplitRow]
    total: float
    employee_count: int
    count: int


class CategoryReport(BaseModel):
    """Rapport d'une ligne budgétaire : petit-déjeuner, déjeuner ou avocats."""

    category: BudgetCategory
    date_from: date
    date_to: date
    currency: str
    by_employee: list[EmployeeTotal]
    by_product: list[ProductTotal]
    by_day: list[DayTotal]
    total: float
    employee_count: int
    count: int


class DeductionRow(BaseModel):
    """Ce qu'il faut retenir à un employé pour un mois de paie donné."""

    employee: EmployeeResponse
    year: int
    month: int
    breakfast: float
    lunch: float
    avocado: float
    total_to_deduct: float
    count: int
    global_limit: float | None
    over_global_limit: bool


class DeductionReport(BaseModel):
    """Rapport des montants à déduire : l'état destiné à la paie. Sur
    plusieurs mois, une ligne par employé et par mois, car la retenue et le
    plafond global se calculent mois par mois."""

    month_from: str
    month_to: str
    all_months: bool
    currency: str
    # Du mois le plus récent au plus ancien, puis par nom.
    rows: list[DeductionRow]
    grand_total: float
    # Employés distincts sur la période.
    employee_count: int
    # Lignes (employé × mois) au-delà du plafond global.
    over_limit_count: int


class RoleCounts(BaseModel):
    employees: int
    meal_managers: int
    admins: int


class TodayMeal(BaseModel):
    exists: bool
    status: str | None = None
    description: str | None = None
    product_count: int = 0


class TodayConsumptions(BaseModel):
    count: int
    amount: float


class OrderStatusCounts(BaseModel):
    pending: int
    confirmed: int
    completed: int
    received: int = 0
    cancelled: int
    refused: int = 0
    total: int


class DebtMonth(BaseModel):
    total: float
    employee_count: int


class DashboardResponse(BaseModel):
    """Vue d'ensemble du dashboard Admin."""

    generated_at: datetime
    currency: str
    users: RoleCounts
    meal_today: TodayMeal
    consumptions_today: TodayConsumptions
    orders_today: OrderStatusCounts
    debt_month: DebtMonth
    category_breakdown_month: list[CategoryTotal]
    daily_trend_month: list[DayTotal]
