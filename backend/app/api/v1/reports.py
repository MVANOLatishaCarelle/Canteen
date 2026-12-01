import csv
import io
from datetime import date
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import StreamingResponse

from app.api.deps import DbSession, require_admin, require_meal_manager
from app.models.budget_category import BudgetCategory
from app.repositories.debt_repository import month_bounds
from app.schemas.report import (
    CategoryReport,
    DashboardResponse,
    DailyReport,
    DeductionReport,
    EmployeeReport,
    MonthlyReport,
)
from app.services import employee_service, report_service
from app.services.report_service import MONTH_PATTERN, MonthPeriod


def _csv_response(rows: list[list], filename: str) -> StreamingResponse:
    buffer = io.StringIO()
    writer = csv.writer(buffer)

    for row in rows:
        writer.writerow(row)

    buffer.seek(0)

    return StreamingResponse(
        iter([buffer.getvalue()]),
        media_type="text/csv",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


router = APIRouter(
    prefix="/reports",
    tags=["Reports"],
    dependencies=[Depends(require_meal_manager)],
)


def _resolve_period(
    date_from: date | None,
    date_to: date | None,
) -> tuple[date, date]:
    """Période demandée, ou le mois en cours par défaut."""
    today = date.today()
    default_from, default_to = month_bounds(today.year, today.month)

    date_from = date_from or default_from
    date_to = date_to or default_to

    if date_from > date_to:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="date_from doit être antérieure ou égale à date_to.",
        )

    return date_from, date_to


def _month_period(
    db: DbSession,
    year: int | None = Query(default=None, ge=2000, le=2100),
    month: int | None = Query(default=None, ge=1, le=12),
    month_from: str | None = Query(
        default=None,
        pattern=MONTH_PATTERN,
        description="Premier mois d'un intervalle (AAAA-MM), inclus",
    ),
    month_to: str | None = Query(
        default=None,
        pattern=MONTH_PATTERN,
        description="Dernier mois d'un intervalle (AAAA-MM), inclus",
    ),
    all_months: bool = Query(
        default=False,
        description="Tout l'historique, du premier au dernier mois consommé",
    ),
) -> MonthPeriod:
    """Un mois (`year`/`month`, le mois en cours par défaut), plusieurs mois
    (`month_from`/`month_to`) ou tout l'historique (`all_months`)."""
    return report_service.resolve_month_period(
        db,
        year=year,
        month=month,
        month_from=month_from,
        month_to=month_to,
        all_months=all_months,
    )


MonthPeriodParam = Annotated[MonthPeriod, Depends(_month_period)]


def _employee_period(
    db: DbSession,
    employee_id: str,
    date_from: date | None,
    date_to: date | None,
    all_months: bool,
) -> tuple[date, date]:
    """Période du rapport par employé : libre (`date_from`/`date_to`, le mois
    en cours par défaut) ou tout son historique (`all_months`)."""
    if not all_months:
        return _resolve_period(date_from, date_to)

    if date_from is not None or date_to is not None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="all_months ne se combine pas avec date_from ou date_to.",
        )

    period = MonthPeriod(*report_service.history_months(db, employee_id=employee_id))

    return period.date_from, period.date_to


@router.get(
    "/dashboard",
    response_model=DashboardResponse,
    dependencies=[Depends(require_admin)],
    summary="Vue d'ensemble du dashboard (ADMIN uniquement)",
)
def dashboard(db: DbSession) -> DashboardResponse:
    """Effectifs, activité du jour et tendance du mois, en un seul appel —
    de quoi peupler le dashboard Admin sans multiplier les requêtes."""
    return DashboardResponse.model_validate(report_service.dashboard(db))


@router.get(
    "/by-employee",
    response_model=EmployeeReport,
    summary="Rapport par employé (MEAL_MANAGER, ADMIN)",
)
def employee_report(
    db: DbSession,
    employee_id: str,
    date_from: date | None = None,
    date_to: date | None = None,
    all_months: bool = Query(
        default=False, description="Tout l'historique de l'employé"
    ),
) -> EmployeeReport:
    """Ce qu'un employé a consommé sur une période : par catégorie, par
    produit, jour par jour et mois par mois. Par défaut, le mois en cours."""
    employee = employee_service.get_employee(db, employee_id)
    period_from, period_to = _employee_period(
        db, employee.id, date_from, date_to, all_months
    )

    return EmployeeReport.model_validate(
        report_service.employee_report(db, employee, period_from, period_to)
    )


@router.get(
    "/by-employee/export",
    summary="Export CSV du rapport par employé (MEAL_MANAGER, ADMIN)",
)
def employee_report_export(
    db: DbSession,
    employee_id: str,
    date_from: date | None = None,
    date_to: date | None = None,
    all_months: bool = Query(
        default=False, description="Tout l'historique de l'employé"
    ),
) -> StreamingResponse:
    employee = employee_service.get_employee(db, employee_id)
    period_from, period_to = _employee_period(
        db, employee.id, date_from, date_to, all_months
    )
    report = report_service.employee_report(db, employee, period_from, period_to)

    rows = [["Catégorie", "Montant", "Nombre"]]

    for line in report["by_category"]:
        rows.append([line.category.value, line.amount, line.count])

    rows.append([])
    rows.append(["Total", report["total"], report["count"]])

    filename = f"rapport-{employee.employee_code}-{period_from}-au-{period_to}.csv"

    return _csv_response(rows, filename)


@router.get(
    "/daily",
    response_model=DailyReport,
    summary="Rapport journalier (MEAL_MANAGER, ADMIN)",
)
def daily_report(
    db: DbSession,
    on: date | None = Query(default=None, description="Par défaut : aujourd'hui"),
) -> DailyReport:
    """Tous les employés servis un jour donné, avec les totaux par catégorie
    et par produit."""
    return DailyReport.model_validate(
        report_service.daily_report(db, on or date.today())
    )


@router.get(
    "/monthly",
    response_model=MonthlyReport,
    summary="Rapport mensuel (MEAL_MANAGER, ADMIN)",
)
def monthly_report(db: DbSession, period: MonthPeriodParam) -> MonthlyReport:
    """La vue d'ensemble d'un mois, de plusieurs mois ou de tout
    l'historique : par catégorie, par produit, jour par jour, mois par mois
    et employé par employé (cumulé sur la période)."""
    return MonthlyReport.model_validate(report_service.monthly_report(db, period))


@router.get(
    "/monthly/export",
    summary="Export CSV du rapport mensuel (MEAL_MANAGER, ADMIN)",
)
def monthly_report_export(db: DbSession, period: MonthPeriodParam) -> StreamingResponse:
    """CSV (compatible Excel) : une ligne par employé, ventilée par ligne
    budgétaire et cumulée sur la période — pratique pour archiver ou
    transmettre un mois clos."""
    report = report_service.monthly_report(db, period)

    rows = [["Employé", "Matricule", "Petit-déjeuner", "Déjeuner", "Avocat", "Total"]]

    for row in report["rows"]:
        employee = row.employee
        rows.append(
            [
                f"{employee.first_name} {employee.last_name}",
                employee.employee_code,
                row.breakfast,
                row.lunch,
                row.avocado,
                row.total,
            ]
        )

    rows.append([])
    rows.append(["Total général", "", "", "", "", report["total"]])

    return _csv_response(rows, f"rapport-mensuel-{period.slug}.csv")


def _category_report(
    db: DbSession,
    category: BudgetCategory,
    date_from: date | None,
    date_to: date | None,
) -> CategoryReport:
    period_from, period_to = _resolve_period(date_from, date_to)

    return CategoryReport.model_validate(
        report_service.category_report(db, category, period_from, period_to)
    )


@router.get(
    "/breakfast",
    response_model=CategoryReport,
    summary="Rapport petit-déjeuner (MEAL_MANAGER, ADMIN)",
)
def breakfast_report(
    db: DbSession,
    date_from: date | None = None,
    date_to: date | None = None,
) -> CategoryReport:
    return _category_report(db, BudgetCategory.BREAKFAST, date_from, date_to)


@router.get(
    "/lunch",
    response_model=CategoryReport,
    summary="Rapport déjeuner (MEAL_MANAGER, ADMIN)",
)
def lunch_report(
    db: DbSession,
    date_from: date | None = None,
    date_to: date | None = None,
) -> CategoryReport:
    return _category_report(db, BudgetCategory.LUNCH, date_from, date_to)


@router.get(
    "/avocado",
    response_model=CategoryReport,
    summary="Rapport avocats (MEAL_MANAGER, ADMIN)",
)
def avocado_report(
    db: DbSession,
    date_from: date | None = None,
    date_to: date | None = None,
) -> CategoryReport:
    return _category_report(db, BudgetCategory.AVOCADO, date_from, date_to)


@router.get(
    "/deductions",
    response_model=DeductionReport,
    summary="Rapport des montants à déduire (MEAL_MANAGER, ADMIN)",
)
def deduction_report(db: DbSession, period: MonthPeriodParam) -> DeductionReport:
    """L'état destiné à la paie : ce qu'il faut retenir sur le salaire de
    chaque employé, mois par mois, et le nombre de dépassements de plafond."""
    return DeductionReport.model_validate(report_service.deduction_report(db, period))


@router.get(
    "/deductions/export",
    summary="Export CSV des montants à déduire (MEAL_MANAGER, ADMIN)",
)
def deduction_report_export(db: DbSession, period: MonthPeriodParam) -> StreamingResponse:
    """Sur plusieurs mois, une colonne « Mois » s'ajoute en tête : une ligne
    par employé et par mois de paie."""
    report = report_service.deduction_report(db, period)
    with_month = period.all_months or period.spans_several_months

    header = [
        "Employé",
        "Matricule",
        "Petit-déjeuner",
        "Déjeuner",
        "Avocat",
        "Montant à déduire",
        "Plafond global",
        "Dépassement",
    ]
    rows = [["Mois", *header] if with_month else header]

    for row in report["rows"]:
        employee = row.employee
        line = [
            f"{employee.first_name} {employee.last_name}",
            employee.employee_code,
            row.breakfast,
            row.lunch,
            row.avocado,
            row.total_to_deduct,
            row.global_limit if row.global_limit is not None else "",
            "Oui" if row.over_global_limit else "Non",
        ]
        rows.append(
            [report_service.month_key((row.year, row.month)), *line]
            if with_month
            else line
        )

    # Le total tombe sous « Montant à déduire ».
    blanks = [""] * (5 if with_month else 4)
    rows.append([])
    rows.append(["Total général", *blanks, report["grand_total"]])

    return _csv_response(rows, f"rapport-deductions-{period.slug}.csv")
