"""Plafonds fixés par l'employé lui-même (PUT /me/budgets/{year}/{month})."""

from datetime import date
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.models.budget_category import BudgetCategory
from app.schemas.budget import MonthlyBudgetSetRequest
from app.services import budget_service

EMPLOYEE = SimpleNamespace(id="e1", employee_code="EMP-001", first_name="Jean", last_name="Mvano")
TODAY = date.today()
NEXT_MONTH = (TODAY.year + TODAY.month // 12, TODAY.month % 12 + 1)
LAST_MONTH = (TODAY.year - 1, 12) if TODAY.month == 1 else (TODAY.year, TODAY.month - 1)


def limits(breakfast=50000, lunch=80000, avocado=30000, global_limit=None):
    return MonthlyBudgetSetRequest(
        breakfast_limit=Decimal(breakfast),
        lunch_limit=Decimal(lunch),
        avocado_limit=Decimal(avocado),
        global_limit=None if global_limit is None else Decimal(global_limit),
    )


@pytest.fixture
def env(monkeypatch):
    state = {"existing": None, "consumed": {}, "created": None, "audit": []}
    repo = budget_service.budget_repository

    monkeypatch.setattr(repo, "get_for_period", lambda *a: state["existing"])
    monkeypatch.setattr(repo, "consumed_by_category", lambda *a: state["consumed"])

    def fake_create(db, budget):
        state["created"] = budget
        return budget

    monkeypatch.setattr(repo, "create", fake_create)
    monkeypatch.setattr(repo, "save", lambda db, budget: budget)
    monkeypatch.setattr(
        budget_service.audit_service, "log", lambda db, actor, action, *a, **k: state["audit"].append((actor, action))
    )
    return state


def test_l_employe_fixe_ses_plafonds_du_mois_en_cours(db, env):
    result = budget_service.set_own_budget(db, EMPLOYEE, TODAY.year, TODAY.month, limits())

    assert env["created"] is result
    assert result.employee_id == "e1"
    assert (result.year, result.month) == (TODAY.year, TODAY.month)
    assert result.lunch_limit == Decimal(80000)
    assert env["audit"] == [(EMPLOYEE, "budget.created")]


def test_l_employe_peut_preparer_le_mois_suivant(db, env):
    result = budget_service.set_own_budget(db, EMPLOYEE, *NEXT_MONTH, limits())

    assert (result.year, result.month) == NEXT_MONTH


def test_l_employe_modifie_des_plafonds_existants(db, env):
    env["existing"] = SimpleNamespace(
        id="b1", breakfast_limit=Decimal(1), lunch_limit=Decimal(1), avocado_limit=Decimal(1), global_limit=None
    )

    result = budget_service.set_own_budget(
        db, EMPLOYEE, TODAY.year, TODAY.month, limits(lunch=90000, global_limit=150000)
    )

    assert env["created"] is None
    assert result.lunch_limit == Decimal(90000)
    assert result.global_limit == Decimal(150000)
    assert env["audit"] == [(EMPLOYEE, "budget.updated")]


def test_un_mois_ecoule_ne_se_modifie_plus(db, env):
    with pytest.raises(HTTPException) as exc:
        budget_service.set_own_budget(db, EMPLOYEE, *LAST_MONTH, limits())

    assert exc.value.status_code == 409
    assert env["created"] is None


def test_un_plafond_ne_descend_pas_sous_le_deja_consomme(db, env):
    env["consumed"] = {BudgetCategory.LUNCH: 12000.0}

    with pytest.raises(HTTPException) as exc:
        budget_service.set_own_budget(db, EMPLOYEE, TODAY.year, TODAY.month, limits(lunch=9000))

    assert exc.value.status_code == 400
    assert "déjeuner" in exc.value.detail
    assert env["created"] is None


def test_le_plafond_global_ne_descend_pas_sous_le_total_consomme(db, env):
    env["consumed"] = {BudgetCategory.LUNCH: 12000.0, BudgetCategory.BREAKFAST: 3000.0}

    with pytest.raises(HTTPException) as exc:
        budget_service.set_own_budget(
            db, EMPLOYEE, TODAY.year, TODAY.month, limits(global_limit=14000)
        )

    assert exc.value.status_code == 400
    assert "global" in exc.value.detail


def test_un_plafond_egal_au_deja_consomme_est_accepte(db, env):
    env["consumed"] = {BudgetCategory.LUNCH: 12000.0}

    result = budget_service.set_own_budget(db, EMPLOYEE, TODAY.year, TODAY.month, limits(lunch=12000))

    assert result.lunch_limit == Decimal(12000)
