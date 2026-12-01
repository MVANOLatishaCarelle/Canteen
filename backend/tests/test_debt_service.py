from datetime import date
from types import SimpleNamespace

import pytest

from app.models.budget_category import BudgetCategory
from app.repositories import debt_repository
from app.services import debt_service

EMPLOYEE = SimpleNamespace(id=1)


@pytest.mark.parametrize(
    "year, month, last_day",
    [(2026, 10, 31), (2026, 2, 28), (2028, 2, 29), (2026, 4, 30)],
)
def test_bornes_du_mois(year, month, last_day):
    assert debt_repository.month_bounds(year, month) == (
        date(year, month, 1),
        date(year, month, last_day),
    )


def test_dette_mensuelle_totaux_et_depassements(db, monkeypatch):
    monkeypatch.setattr(
        debt_service.debt_repository,
        "monthly_by_category",
        lambda *a: {BudgetCategory.LUNCH: (3500.0, 2), BudgetCategory.BREAKFAST: (400.0, 1)},
    )
    monkeypatch.setattr(
        debt_service.budget_repository,
        "get_for_period",
        lambda *a: SimpleNamespace(
            breakfast_limit=1000, lunch_limit=3000, avocado_limit=500, global_limit=3600
        ),
    )

    result = debt_service.monthly_debt(db, EMPLOYEE, 2026, 10)
    lines = {line.category: line for line in result["lines"]}

    assert result["total"] == 3900.0
    assert result["count"] == 3
    assert lines[BudgetCategory.LUNCH].over_limit is True
    assert lines[BudgetCategory.BREAKFAST].over_limit is False
    assert result["over_global_limit"] is True


def test_dette_mensuelle_sans_plafond(db, monkeypatch):
    monkeypatch.setattr(
        debt_service.debt_repository, "monthly_by_category", lambda *a: {BudgetCategory.LUNCH: (2500.0, 1)}
    )
    monkeypatch.setattr(debt_service.budget_repository, "get_for_period", lambda *a: None)

    result = debt_service.monthly_debt(db, EMPLOYEE, 2026, 10)

    assert result["total"] == 2500.0
    assert result["global_limit"] is None
    assert result["over_global_limit"] is False
    assert all(line.limit is None and not line.over_limit for line in result["lines"])


def test_dette_journaliere_additionne_les_jours(db, monkeypatch):
    monkeypatch.setattr(
        debt_service.debt_repository,
        "daily_amounts",
        lambda *a: [(date(2026, 10, 1), 2500.0, 1), (date(2026, 10, 2), 3000.0, 2)],
    )

    result = debt_service.daily_debt(db, EMPLOYEE, date(2026, 10, 1), date(2026, 10, 31))

    assert result["total"] == 5500.0
    assert result["count"] == 3
