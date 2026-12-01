"""Filtre du registre des consommations (repas pris par période)."""
from datetime import date

from sqlalchemy import select

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.repositories import consumption_repository


def sql(**filters) -> str:
    values = dict(employee_id=None, product_id=None, daily_meal_id=None,
                  date_from=None, date_to=None)
    values.update(filters)
    return str(consumption_repository._filtered(select(Consumption), **values))


def test_le_filtre_par_ligne_budgetaire_et_periode():
    query = sql(date_from=date(2026, 12, 1), date_to=date(2026, 12, 31),
                budget_category=BudgetCategory.LUNCH)

    assert "consumptions.budget_category =" in query
    assert "consumptions.consumed_on >=" in query
    assert "consumptions.consumed_on <=" in query


def test_sans_ligne_budgetaire_rien_n_est_ecarte():
    assert "consumptions.budget_category =" not in sql()
