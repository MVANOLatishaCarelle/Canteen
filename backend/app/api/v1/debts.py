from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.api.deps import DbSession, require_meal_manager
from app.repositories.debt_repository import month_bounds
from app.schemas.debt import (
    DailyDebtResponse,
    DebtSummaryResponse,
    MonthlyDebtResponse,
)
from app.services import debt_service, employee_service


router = APIRouter(
    prefix="/debts",
    tags=["Debts"],
    dependencies=[Depends(require_meal_manager)],
)


@router.get(
    "/daily",
    response_model=DailyDebtResponse,
    summary="Montant consommé jour par jour (MEAL_MANAGER, ADMIN)",
)
def daily_debt(
    db: DbSession,
    employee_id: str,
    date_from: date | None = None,
    date_to: date | None = None,
) -> DailyDebtResponse:
    """Par défaut : le mois en cours."""
    employee = employee_service.get_employee(db, employee_id)

    default_from, default_to = month_bounds(date.today().year, date.today().month)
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
    "/monthly",
    response_model=MonthlyDebtResponse,
    summary="Dette d'un employé sur un mois (MEAL_MANAGER, ADMIN)",
)
def monthly_debt(
    db: DbSession,
    employee_id: str,
    year: int | None = Query(default=None, ge=2000, le=2100),
    month: int | None = Query(default=None, ge=1, le=12),
) -> MonthlyDebtResponse:
    """Le total dû, ligne budgétaire par ligne budgétaire, comparé aux
    plafonds du mois quand ils existent. Par défaut : le mois en cours."""
    today = date.today()
    employee = employee_service.get_employee(db, employee_id)

    return MonthlyDebtResponse.model_validate(
        debt_service.monthly_debt(
            db,
            employee,
            year=year or today.year,
            month=month or today.month,
        )
    )


@router.get(
    "/summary",
    response_model=DebtSummaryResponse,
    summary="Récapitulatif de fin de mois, tous employés (MEAL_MANAGER, ADMIN)",
)
def monthly_summary(
    db: DbSession,
    year: int | None = Query(default=None, ge=2000, le=2100),
    month: int | None = Query(default=None, ge=1, le=12),
) -> DebtSummaryResponse:
    """L'état à transmettre à la paie : une ligne par employé ayant consommé,
    et le total général."""
    today = date.today()

    return DebtSummaryResponse.model_validate(
        debt_service.monthly_summary(
            db,
            year=year or today.year,
            month=month or today.month,
        )
    )
