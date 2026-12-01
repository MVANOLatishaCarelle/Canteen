import re
from dataclasses import dataclass
from datetime import date, datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.budget_category import BudgetCategory
from app.models.role import UserRole
from app.models.user import User
from app.repositories import (
    budget_repository,
    consumption_repository,
    daily_meal_repository,
    order_repository,
    report_repository,
    user_repository,
)
from app.repositories.debt_repository import month_bounds
from app.models.order_status import OrderStatus
from app.services import debt_service
from app.schemas.report import (
    CategoryTotal,
    DayTotal,
    DeductionRow,
    DepartmentTotal,
    EmployeeSplitRow,
    EmployeeTotal,
    MonthTotal,
    ProductTotal,
)


# ---------------------------------------------------------------------------
# Périodes : un mois, plusieurs mois consécutifs, ou tout l'historique
# ---------------------------------------------------------------------------

YearMonth = tuple[int, int]

MONTH_PATTERN = r"^(20\d{2}|2100)-(0[1-9]|1[0-2])$"


def month_key(year_month: YearMonth) -> str:
    """(2026, 8) -> "2026-08"."""
    return f"{year_month[0]:04d}-{year_month[1]:02d}"


def parse_month(value: str) -> YearMonth:
    """"2026-08" -> (2026, 8)."""
    if not re.fullmatch(MONTH_PATTERN, value):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Mois invalide : « {value} » (format attendu AAAA-MM).",
        )

    year, month = value.split("-")

    return int(year), int(month)


def months_between(first: YearMonth, last: YearMonth) -> list[YearMonth]:
    """Les mois de `first` à `last`, bornes incluses, dans l'ordre."""
    start = first[0] * 12 + first[1] - 1
    end = last[0] * 12 + last[1] - 1

    return [(index // 12, index % 12 + 1) for index in range(start, end + 1)]


@dataclass(frozen=True)
class MonthPeriod:
    """Un intervalle de mois entiers, bornes incluses. `all_months` signale
    « tout l'historique » : du premier au dernier mois où l'on a consommé."""

    first: YearMonth
    last: YearMonth
    all_months: bool = False

    @property
    def date_from(self) -> date:
        return date(self.first[0], self.first[1], 1)

    @property
    def date_to(self) -> date:
        return month_bounds(*self.last)[1]

    @property
    def spans_several_months(self) -> bool:
        return self.first != self.last

    @property
    def slug(self) -> str:
        """Pour les noms de fichiers d'export."""
        if self.all_months:
            return "tout"
        if not self.spans_several_months:
            return month_key(self.first)
        return f"{month_key(self.first)}-au-{month_key(self.last)}"

    def as_dict(self) -> dict:
        return {
            "month_from": month_key(self.first),
            "month_to": month_key(self.last),
            "all_months": self.all_months,
        }


def history_months(db: Session, employee_id: str | None = None) -> tuple[YearMonth, YearMonth]:
    """Premier et dernier mois consommés (par un employé, ou par tous) ; le
    mois en cours s'il n'y a encore aucune consommation."""
    first, last = report_repository.consumption_bounds(db, employee_id=employee_id)

    if first is None or last is None:
        today = date.today()
        return (today.year, today.month), (today.year, today.month)

    return (first.year, first.month), (last.year, last.month)


def resolve_month_period(
    db: Session,
    *,
    year: int | None = None,
    month: int | None = None,
    month_from: str | None = None,
    month_to: str | None = None,
    all_months: bool = False,
) -> MonthPeriod:
    """Traduit les paramètres d'un rapport en période. Trois façons, au
    choix : `year`/`month` (un mois, le mois en cours par défaut),
    `month_from`/`month_to` (plusieurs mois ; une seule borne = un seul mois)
    ou `all_months` (tout l'historique)."""
    single = year is not None or month is not None
    ranged = month_from is not None or month_to is not None

    if sum((single, ranged, all_months)) > 1:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=(
                "Choisissez un seul type de période : year/month, "
                "month_from/month_to ou all_months."
            ),
        )

    if all_months:
        first, last = history_months(db)
        return MonthPeriod(first, last, all_months=True)

    if ranged:
        first = parse_month(month_from or month_to)
        last = parse_month(month_to or month_from)

        if first > last:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="month_from doit être antérieur ou égal à month_to.",
            )

        return MonthPeriod(first, last)

    today = date.today()
    current = (year or today.year, month or today.month)

    return MonthPeriod(current, current)


def _month_totals(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
) -> list[MonthTotal]:
    """Un total par mois de la période, mois vides compris, du plus récent
    au plus ancien."""
    totals = report_repository.by_month(db, date_from, date_to, employee_id=employee_id)
    months = months_between((date_from.year, date_from.month), (date_to.year, date_to.month))

    return [
        MonthTotal(
            year=year,
            month=month,
            amount=totals.get((year, month), (0.0, 0))[0],
            count=totals.get((year, month), (0.0, 0))[1],
        )
        for year, month in reversed(months)
    ]


def _category_totals(aggregated: dict) -> list[CategoryTotal]:
    """Toujours les trois lignes, y compris celles restées à zéro."""
    return [
        CategoryTotal(
            category=category,
            amount=aggregated.get(category, (0.0, 0))[0],
            count=aggregated.get(category, (0.0, 0))[1],
        )
        for category in BudgetCategory
    ]


def _product_totals(
    db: Session,
    date_from: date,
    date_to: date,
    employee_id: str | None = None,
    category: BudgetCategory | None = None,
) -> list[ProductTotal]:
    """Total par produit, plus une ligne « Déjeuner » pour les déjeuners au
    prix unique (qui couvrent tout le menu, sans produit propre)."""
    totals = [
        ProductTotal(
            product_id=product.id,
            product_name=product.name,
            budget_category=product.budget_category,
            amount=amount,
            count=count,
        )
        for product, amount, count in report_repository.by_product(
            db, date_from, date_to, employee_id=employee_id, category=category
        )
    ]

    lunch_amount, lunch_count = report_repository.lunch_menus(
        db, date_from, date_to, employee_id=employee_id, category=category
    )

    if lunch_count:
        totals.append(
            ProductTotal(
                product_id=None,
                product_name="Déjeuner",
                budget_category=BudgetCategory.LUNCH,
                amount=lunch_amount,
                count=lunch_count,
            )
        )

    return sorted(totals, key=lambda total: total.amount, reverse=True)


def _day_totals(rows: list) -> list[DayTotal]:
    return [
        DayTotal(consumed_on=consumed_on, amount=amount, count=count)
        for consumed_on, amount, count in rows
    ]


def _department_totals(rows: list) -> list[DepartmentTotal]:
    return [
        DepartmentTotal(department=department, amount=amount, count=count)
        for department, amount, count in rows
    ]


def _split_rows(db: Session, date_from: date, date_to: date) -> list[EmployeeSplitRow]:
    return [
        EmployeeSplitRow(
            employee=employee,
            breakfast=split.get(BudgetCategory.BREAKFAST, 0.0),
            lunch=split.get(BudgetCategory.LUNCH, 0.0),
            avocado=split.get(BudgetCategory.AVOCADO, 0.0),
            total=total,
            count=count,
        )
        for employee, split, total, count in
        report_repository.by_employee_and_category(db, date_from, date_to)
    ]


def employee_report(
    db: Session,
    employee: User,
    date_from: date,
    date_to: date,
) -> dict:
    by_category = report_repository.by_category(
        db, date_from, date_to, employee_id=employee.id
    )

    return {
        "employee": employee,
        "date_from": date_from,
        "date_to": date_to,
        "currency": settings.currency,
        "by_category": _category_totals(by_category),
        "by_product": _product_totals(db, date_from, date_to, employee_id=employee.id),
        "by_day": _day_totals(
            report_repository.by_day(db, date_from, date_to, employee_id=employee.id)
        ),
        "by_month": _month_totals(db, date_from, date_to, employee_id=employee.id),
        "total": round(sum(amount for amount, _ in by_category.values()), 2),
        "count": sum(count for _, count in by_category.values()),
    }


def daily_report(db: Session, on: date) -> dict:
    by_category = report_repository.by_category(db, on, on)
    rows = _split_rows(db, on, on)

    return {
        "consumed_on": on,
        "currency": settings.currency,
        "rows": rows,
        "by_category": _category_totals(by_category),
        "by_product": _product_totals(db, on, on),
        "total": round(sum(row.total for row in rows), 2),
        "employee_count": len(rows),
        "count": sum(row.count for row in rows),
    }


def monthly_report(db: Session, period: MonthPeriod) -> dict:
    """Vue d'ensemble d'une période de mois entiers : un mois, plusieurs, ou
    tout l'historique. Les lignes par employé sont cumulées sur la période."""
    date_from, date_to = period.date_from, period.date_to

    by_category = report_repository.by_category(db, date_from, date_to)
    rows = _split_rows(db, date_from, date_to)

    return {
        **period.as_dict(),
        "date_from": date_from,
        "date_to": date_to,
        "currency": settings.currency,
        "by_category": _category_totals(by_category),
        "by_department": _department_totals(
            report_repository.by_department(db, date_from, date_to)
        ),
        "by_product": _product_totals(db, date_from, date_to),
        "by_day": _day_totals(report_repository.by_day(db, date_from, date_to)),
        "by_month": _month_totals(db, date_from, date_to),
        "rows": rows,
        "total": round(sum(row.total for row in rows), 2),
        "employee_count": len(rows),
        "count": sum(row.count for row in rows),
    }


def category_report(
    db: Session,
    category: BudgetCategory,
    date_from: date,
    date_to: date,
) -> dict:
    by_employee = report_repository.by_employee(
        db, date_from, date_to, category=category
    )

    return {
        "category": category,
        "date_from": date_from,
        "date_to": date_to,
        "currency": settings.currency,
        "by_employee": [
            EmployeeTotal(employee=employee, amount=amount, count=count)
            for employee, amount, count in by_employee
        ],
        "by_product": _product_totals(db, date_from, date_to, category=category),
        "by_day": _day_totals(
            report_repository.by_day(db, date_from, date_to, category=category)
        ),
        "total": round(sum(amount for _, amount, _ in by_employee), 2),
        "employee_count": len(by_employee),
        "count": sum(count for _, _, count in by_employee),
    }


def deduction_report(db: Session, period: MonthPeriod) -> dict:
    """Montants à retenir sur la paie, employé par employé et mois par mois :
    chaque mois est comparé à son propre plafond global."""
    budgets = budget_repository.for_months(db, period.first, period.last)

    rows = []

    for employee, year, month, split, total, count in (
        report_repository.by_employee_month_and_category(
            db, period.date_from, period.date_to
        )
    ):
        budget = budgets.get((employee.id, year, month))

        global_limit = (
            float(budget.global_limit)
            if budget is not None and budget.global_limit is not None
            else None
        )

        rows.append(
            DeductionRow(
                employee=employee,
                year=year,
                month=month,
                breakfast=split.get(BudgetCategory.BREAKFAST, 0.0),
                lunch=split.get(BudgetCategory.LUNCH, 0.0),
                avocado=split.get(BudgetCategory.AVOCADO, 0.0),
                total_to_deduct=total,
                count=count,
                global_limit=global_limit,
                over_global_limit=global_limit is not None and total > global_limit,
            )
        )

    return {
        **period.as_dict(),
        "currency": settings.currency,
        "rows": rows,
        "grand_total": round(sum(row.total_to_deduct for row in rows), 2),
        "employee_count": len({row.employee.id for row in rows}),
        "over_limit_count": sum(1 for row in rows if row.over_global_limit),
    }


def dashboard(db: Session) -> dict:
    """Vue d'ensemble pour le dashboard Admin : effectifs, activité du jour,
    et tendance du mois — composée à partir des briques déjà existantes des
    modules produits, repas, commandes, consommations et dettes."""
    today = date.today()
    month_from, month_to = month_bounds(today.year, today.month)

    role_counts = user_repository.count_by_role(db)

    meal = daily_meal_repository.get_by_date(db, today)
    meal_today = {
        "exists": meal is not None,
        "status": meal.status.value if meal is not None else None,
        "description": meal.description if meal is not None else None,
        "product_count": len(meal.products) if meal is not None else 0,
    }

    consumption_count, consumption_amount = consumption_repository.summarize(
        db, date_from=today, date_to=today
    )

    order_counts = order_repository.count_by_status(db, service_date=today)
    orders_today = {
        "pending": order_counts.get(OrderStatus.PENDING, 0),
        "confirmed": order_counts.get(OrderStatus.CONFIRMED, 0),
        "completed": order_counts.get(OrderStatus.COMPLETED, 0),
        "received": order_counts.get(OrderStatus.RECEIVED, 0),
        "cancelled": order_counts.get(OrderStatus.CANCELLED, 0),
        "refused": order_counts.get(OrderStatus.REFUSED, 0),
        "total": sum(order_counts.values()),
    }

    debt = debt_service.monthly_summary(db, today.year, today.month)

    by_category = report_repository.by_category(db, month_from, month_to)

    return {
        "generated_at": datetime.now(timezone.utc),
        "currency": settings.currency,
        "users": {
            "employees": role_counts.get(UserRole.EMPLOYEE, 0),
            "meal_managers": role_counts.get(UserRole.MEAL_MANAGER, 0),
            "admins": role_counts.get(UserRole.ADMIN, 0),
        },
        "meal_today": meal_today,
        "consumptions_today": {
            "count": consumption_count,
            "amount": consumption_amount,
        },
        "orders_today": orders_today,
        "debt_month": {
            "total": debt["grand_total"],
            "employee_count": debt["employee_count"],
        },
        "category_breakdown_month": _category_totals(by_category),
        "daily_trend_month": _day_totals(
            report_repository.by_day(db, month_from, month_to)
        ),
    }
