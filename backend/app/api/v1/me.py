from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Path, Query, status
from sqlalchemy.orm import Session

from app.api.deps import CurrentUser, DbSession, require_employee
from app.models.user import User
from app.repositories.debt_repository import month_bounds
from app.schemas.budget import (
    BudgetStatusResponse,
    MonthlyBudgetResponse,
    MonthlyBudgetSetRequest,
)
from app.schemas.consumption import ConsumptionResponse
from app.schemas.employee import EmployeeResponse
from app.schemas.debt import DailyDebtResponse, MonthlyDebtResponse
from app.services import budget_service, consumption_service, debt_service


router = APIRouter(
    prefix="/me",
    tags=["Self-service"],
    dependencies=[Depends(require_employee)],
)


def _resolve_own_employee(db: Session, current_user: User) -> User:
    """La fiche employé de l'utilisateur connecté : utilisateurs et employés ne
    forment qu'une seule classe, la fiche est donc l'utilisateur lui-même, à
    condition qu'il ait un matricule."""
    if current_user.employee_code is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=(
                f"Aucune fiche employé (matricule) pour ce compte "
                f"({current_user.email}). Contactez le Meal Manager."
            ),
        )

    return current_user


@router.get(
    "/budget-status",
    response_model=BudgetStatusResponse,
    summary="Mon budget du mois (tous les rôles connectés)",
)
def my_budget_status(
    db: DbSession,
    current_user: CurrentUser,
    year: int | None = Query(default=None, ge=2000, le=2100),
    month: int | None = Query(default=None, ge=1, le=12),
) -> BudgetStatusResponse:
    """Équivalent, pour le compte connecté, de `GET /budgets/status` — réservé
    au Meal Manager et paramétré par `employee_id`. Ici, l'employé est résolu
    à partir du compte connecté plutôt que passé en paramètre, pour qu'un
    EMPLOYEE ne puisse consulter que ses propres chiffres."""
    today = date.today()
    employee = _resolve_own_employee(db, current_user)

    return BudgetStatusResponse.model_validate(
        budget_service.get_status(
            db,
            employee=employee,
            year=year or today.year,
            month=month or today.month,
        )
    )


@router.put(
    "/budgets/{year}/{month}",
    response_model=MonthlyBudgetResponse,
    summary="Fixer mes plafonds d'un mois (tous les rôles connectés, avec matricule)",
)
def set_my_budget(
    payload: MonthlyBudgetSetRequest,
    db: DbSession,
    current_user: CurrentUser,
    year: int = Path(ge=2000, le=2100),
    month: int = Path(ge=1, le=12),
) -> MonthlyBudgetResponse:
    """C'est l'employé qui fixe ses plafonds, pas l'Admin : crée ou remplace
    ceux du mois indiqué. Refusé pour un mois écoulé, ou si un plafond
    descend sous ce qui est déjà consommé ce mois-là."""
    employee = _resolve_own_employee(db, current_user)

    return MonthlyBudgetResponse.model_validate(
        budget_service.set_own_budget(db, employee, year, month, payload)
    )


@router.get(
    "/debt/monthly",
    response_model=MonthlyDebtResponse,
    summary="Ma dette du mois — montant prévu pour la déduction (tous les rôles connectés)",
)
def my_monthly_debt(
    db: DbSession,
    current_user: CurrentUser,
    year: int | None = Query(default=None, ge=2000, le=2100),
    month: int | None = Query(default=None, ge=1, le=12),
) -> MonthlyDebtResponse:
    """Équivalent, pour le compte connecté, de `GET /debts/monthly`. Ligne par
    ligne budgétaire, plus le total — c'est ce total qui sera prélevé sur le
    salaire. Par défaut : le mois en cours."""
    today = date.today()
    employee = _resolve_own_employee(db, current_user)

    return MonthlyDebtResponse.model_validate(
        debt_service.monthly_debt(
            db,
            employee,
            year=year or today.year,
            month=month or today.month,
        )
    )


@router.get(
    "/debt/daily",
    response_model=DailyDebtResponse,
    summary="Ma consommation jour par jour (tous les rôles connectés)",
)
def my_daily_debt(
    db: DbSession,
    current_user: CurrentUser,
    date_from: date | None = None,
    date_to: date | None = None,
) -> DailyDebtResponse:
    """Équivalent, pour le compte connecté, de `GET /debts/daily`. Sert aussi
    bien à « ma consommation du jour » (date_from = date_to = aujourd'hui)
    qu'à un historique sur une période libre. Par défaut : le mois en
    cours."""
    today = date.today()
    employee = _resolve_own_employee(db, current_user)

    default_from, default_to = month_bounds(today.year, today.month)
    date_from = date_from or default_from
    date_to = date_to or default_to

    if date_from > date_to:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="date_from doit être antérieure ou égale à date_to.",
        )

    return DailyDebtResponse.model_validate(
        debt_service.daily_debt(db, employee, date_from, date_to)
    )


@router.get(
    "/consumptions",
    response_model=list[ConsumptionResponse],
    summary="Mes consommations servies, avec leur montant (tous les rôles connectés)",
)
def my_consumptions(
    db: DbSession,
    current_user: CurrentUser,
    date_from: date | None = None,
    date_to: date | None = None,
) -> list[ConsumptionResponse]:
    """Le détail de ce que le compte connecté a consommé : un élément par
    produit servi (ou par déjeuner). Par défaut : le mois en cours."""
    today = date.today()
    employee = _resolve_own_employee(db, current_user)

    default_from, default_to = month_bounds(today.year, today.month)

    consumptions = consumption_service.list_consumptions(
        db,
        employee_id=employee.id,
        date_from=date_from or default_from,
        date_to=date_to or default_to,
        limit=500,
    )

    return [ConsumptionResponse.model_validate(item) for item in consumptions]


@router.get(
    "/employee",
    response_model=EmployeeResponse,
    summary="Ma fiche employé — matricule, département, coordonnées (tous les rôles connectés)",
)
def my_employee(db: DbSession, current_user: CurrentUser) -> EmployeeResponse:
    return EmployeeResponse.model_validate(_resolve_own_employee(db, current_user))
