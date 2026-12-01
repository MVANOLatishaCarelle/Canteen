from datetime import date

from fastapi import APIRouter, Depends, Query

from app.api.deps import DbSession, require_meal_manager
from app.schemas.budget import BudgetStatusResponse, MonthlyBudgetResponse
from app.services import budget_service, employee_service


# Consultation seulement : chaque employé fixe lui-même ses plafonds
# (PUT /me/budgets/{year}/{month}) ; l'Admin et le Meal Manager les visualisent.
router = APIRouter(
    prefix="/budgets",
    tags=["Budgets"],
    dependencies=[Depends(require_meal_manager)],
)


@router.get(
    "",
    response_model=list[MonthlyBudgetResponse],
    summary="Lister les plafonds (MEAL_MANAGER, ADMIN)",
)
def list_budgets(
    db: DbSession,
    employee_id: str | None = None,
    year: int | None = None,
    month: int | None = Query(default=None, ge=1, le=12),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
) -> list[MonthlyBudgetResponse]:
    """Sans `year` ni `month` : les plafonds de tous les mois, du plus récent
    au plus ancien."""
    budgets = budget_service.list_budgets(
        db,
        employee_id=employee_id,
        year=year,
        month=month,
        skip=skip,
        limit=limit,
    )

    return [MonthlyBudgetResponse.model_validate(budget) for budget in budgets]


# Déclaré avant /{budget_id} : sinon « status » passerait pour un id.
@router.get(
    "/status",
    response_model=BudgetStatusResponse,
    summary="Consommé / restant par ligne budgétaire (MEAL_MANAGER, ADMIN)",
)
def get_status(
    db: DbSession,
    employee_id: str,
    year: int | None = Query(default=None, ge=2000, le=2100),
    month: int | None = Query(default=None, ge=1, le=12),
) -> BudgetStatusResponse:
    """Par défaut : le mois en cours. `has_budget=false` signifie qu'aucun
    plafond n'est défini pour cette période — rien n'est alors bloqué."""
    today = date.today()
    employee = employee_service.get_employee(db, employee_id)

    return BudgetStatusResponse.model_validate(
        budget_service.get_status(
            db,
            employee=employee,
            year=year or today.year,
            month=month or today.month,
        )
    )


@router.get(
    "/{budget_id}",
    response_model=MonthlyBudgetResponse,
    summary="Détail d'un plafond (MEAL_MANAGER, ADMIN)",
)
def get_budget(budget_id: str, db: DbSession) -> MonthlyBudgetResponse:
    budget = budget_service.get_budget(db, budget_id)

    return MonthlyBudgetResponse.model_validate(budget)
