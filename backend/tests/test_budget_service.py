from datetime import date
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.models.budget_category import BudgetCategory
from app.services import budget_service

EMPLOYEE = SimpleNamespace(id=1, employee_code="EMP-001")
DAY = date(2026, 10, 12)


def budget(breakfast=1000, lunch=3000, avocado=500, global_limit=None):
    return SimpleNamespace(
        breakfast_limit=Decimal(breakfast),
        lunch_limit=Decimal(lunch),
        avocado_limit=Decimal(avocado),
        global_limit=None if global_limit is None else Decimal(global_limit),
    )


@pytest.fixture
def setup(monkeypatch):
    repo = budget_service.budget_repository

    def configure(budget_obj, consumed=None):
        monkeypatch.setattr(repo, "get_for_period", lambda *a: budget_obj)
        monkeypatch.setattr(repo, "consumed_by_category", lambda *a: consumed or {})

    return configure


def check(db, category, amount):
    budget_service.ensure_within_limits(db, EMPLOYEE, category, Decimal(amount), DAY)


def test_sans_plafond_aucune_limite(db, setup):
    setup(None, {BudgetCategory.LUNCH: 999999.0})

    check(db, BudgetCategory.LUNCH, 5000)


def test_une_consommation_dans_le_plafond_est_acceptee(db, setup):
    setup(budget(), {BudgetCategory.LUNCH: 500.0})

    check(db, BudgetCategory.LUNCH, 2500)


def test_atteindre_exactement_le_plafond_est_accepte(db, setup):
    setup(budget(), {BudgetCategory.LUNCH: 500.0})

    check(db, BudgetCategory.LUNCH, 2500)


def test_depasser_le_plafond_de_categorie_est_refuse(db, setup):
    setup(budget(), {BudgetCategory.LUNCH: 600.0})

    with pytest.raises(HTTPException) as exc:
        check(db, BudgetCategory.LUNCH, 2500)

    assert exc.value.status_code == 409
    assert "Plafond déjeuner dépassé" in exc.value.detail


def test_les_categories_ont_des_plafonds_independants(db, setup):
    setup(budget(), {BudgetCategory.LUNCH: 3000.0})

    check(db, BudgetCategory.BREAKFAST, 1000)


def test_depasser_le_plafond_global_est_refuse(db, setup):
    setup(
        budget(global_limit=3300),
        {BudgetCategory.LUNCH: 2500.0, BudgetCategory.BREAKFAST: 300.0},
    )

    with pytest.raises(HTTPException) as exc:
        check(db, BudgetCategory.BREAKFAST, 600)

    assert exc.value.status_code == 409
    assert "Plafond global dépassé" in exc.value.detail


def test_le_plafond_global_est_facultatif(db, setup):
    setup(budget(), {BudgetCategory.LUNCH: 2500.0, BudgetCategory.BREAKFAST: 900.0})

    check(db, BudgetCategory.AVOCADO, 400)


def test_statut_sans_plafond(db, setup):
    setup(None, {BudgetCategory.LUNCH: 2500.0})

    status = budget_service.get_status(db, EMPLOYEE, 2026, 10)

    assert status["has_budget"] is False
    assert all(line.limit is None and not line.exceeded for line in status["lines"])
    assert status["global_line"].consumed == 2500.0


def test_statut_avec_plafonds_calcule_le_restant_et_le_depassement(db, setup):
    setup(budget(global_limit=3000), {BudgetCategory.LUNCH: 3500.0, BudgetCategory.BREAKFAST: 400.0})

    status = budget_service.get_status(db, EMPLOYEE, 2026, 10)
    lines = {line.category: line for line in status["lines"]}

    assert lines[BudgetCategory.LUNCH].exceeded is True
    assert lines[BudgetCategory.LUNCH].remaining == -500.0
    assert lines[BudgetCategory.BREAKFAST].remaining == 600.0
    assert status["global_line"].consumed == 3900.0
    assert status["global_line"].exceeded is True


def test_les_commandes_en_cours_comptent_au_moment_de_commander(db, setup, monkeypatch):
    setup(budget(breakfast=1000), {BudgetCategory.BREAKFAST: 200.0})
    monkeypatch.setattr(
        budget_service.budget_repository, "open_orders_by_category",
        lambda *a: {BudgetCategory.BREAKFAST: 600.0},
    )

    # Au comptoir, seul le consommé compte ; à la commande, le réservé aussi.
    check(db, BudgetCategory.BREAKFAST, 300)

    with pytest.raises(HTTPException) as exc:
        budget_service.ensure_within_limits(
            db, EMPLOYEE, BudgetCategory.BREAKFAST, Decimal(300), DAY, count_open_orders=True
        )

    assert exc.value.status_code == 409
    lines = exc.value.detail.replace("\u00a0", " ").split("\n")
    assert lines == [
        "Plafond petit-déjeuner dépassé (octobre 2026).",
        "Plafond : 1 000 BIF",
        "Déjà consommé ou commandé : 800 BIF",
        "Demandé : 300 BIF",
        "Reste disponible : 200 BIF",
    ]
