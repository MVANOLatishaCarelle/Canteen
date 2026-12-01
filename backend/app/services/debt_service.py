from datetime import date

from sqlalchemy.orm import Session

from app.core.config import settings
from app.models.budget_category import BudgetCategory
from app.models.user import User
from app.repositories import budget_repository, debt_repository
from app.schemas.debt import (
    DailyAmount,
    DebtLine,
    EmployeeDebtRow,
)
from app.services.budget_service import LIMIT_FIELDS


def daily_debt(
    db: Session,
    employee: User,
    date_from: date,
    date_to: date,
) -> dict:
    rows = debt_repository.daily_amounts(db, employee.id, date_from, date_to)

    days = [
        DailyAmount(consumed_on=consumed_on, amount=amount, count=count)
        for consumed_on, amount, count in rows
    ]

    return {
        "employee": employee,
        "date_from": date_from,
        "date_to": date_to,
        "currency": settings.currency,
        "days": days,
        "total": round(sum(day.amount for day in days), 2),
        "count": sum(day.count for day in days),
    }


def monthly_debt(
    db: Session,
    employee: User,
    year: int,
    month: int,
) -> dict:
    aggregated = debt_repository.monthly_by_category(db, employee.id, year, month)

    # Les plafonds du mois servent de repère : la dette est comparée au budget.
    budget = budget_repository.get_for_period(db, employee.id, year, month)

    lines = []

    for category in BudgetCategory:
        amount, count = aggregated.get(category, (0.0, 0))
        limit = (
            float(getattr(budget, LIMIT_FIELDS[category]))
            if budget is not None
            else None
        )

        lines.append(
            DebtLine(
                category=category,
                amount=amount,
                count=count,
                limit=limit,
                over_limit=limit is not None and amount > limit,
            )
        )

    total = round(sum(line.amount for line in lines), 2)

    global_limit = (
        float(budget.global_limit)
        if budget is not None and budget.global_limit is not None
        else None
    )

    return {
        "employee": employee,
        "year": year,
        "month": month,
        "currency": settings.currency,
        "lines": lines,
        "total": total,
        "count": sum(line.count for line in lines),
        "global_limit": global_limit,
        "over_global_limit": global_limit is not None and total > global_limit,
    }


def monthly_summary(db: Session, year: int, month: int) -> dict:
    aggregated = debt_repository.monthly_by_employee(db, year, month)

    rows = [
        EmployeeDebtRow(
            employee=employee,
            breakfast=by_category.get(BudgetCategory.BREAKFAST, 0.0),
            lunch=by_category.get(BudgetCategory.LUNCH, 0.0),
            avocado=by_category.get(BudgetCategory.AVOCADO, 0.0),
            total=total,
            count=count,
        )
        for employee, by_category, total, count in aggregated
    ]

    return {
        "year": year,
        "month": month,
        "currency": settings.currency,
        "rows": rows,
        "grand_total": round(sum(row.total for row in rows), 2),
        "employee_count": len(rows),
    }
