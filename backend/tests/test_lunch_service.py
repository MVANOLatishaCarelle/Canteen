"""Déjeuner au prix unique : une ligne pour tout le menu du jour."""

from datetime import date
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.models.budget_category import BudgetCategory
from app.models.consumption_status import ConsumptionStatus
from app.schemas.consumption import LunchConsumptionCreateRequest
from app.services import consumption_service

EMPLOYEE = SimpleNamespace(id="e1", employee_code="EMP-001", first_name="Jean", last_name="Mvano")
MANAGER = SimpleNamespace(id="m1")
TODAY = date.today()
MEAL = SimpleNamespace(id="meal-1", service_date=TODAY, products=[])


@pytest.fixture
def env(monkeypatch):
    state = {
        "limits": [],
        "saved": None,
        "meals": {TODAY: MEAL},
        "already_served": False,
        "lunch_price": Decimal("3000.00"),
    }
    svc = consumption_service

    monkeypatch.setattr(svc.employee_service, "get_employee", lambda db, eid: EMPLOYEE)
    monkeypatch.setattr(
        svc.employee_service,
        "identify",
        lambda db, code: SimpleNamespace(id="f1", employee=EMPLOYEE),
    )
    monkeypatch.setattr(
        svc.daily_meal_repository, "get_by_date", lambda db, day: state["meals"].get(day)
    )
    monkeypatch.setattr(
        svc.consumption_repository,
        "lunch_served_on",
        lambda db, employee_id, day: state["already_served"],
    )
    monkeypatch.setattr(
        svc.settings_service.settings_repository,
        "get",
        lambda db: SimpleNamespace(lunch_price=state["lunch_price"]),
    )

    def fake_limits(db, **kwargs):
        state["limits"].append(kwargs)

    monkeypatch.setattr(svc.budget_service, "ensure_within_limits", fake_limits)

    def fake_create(db, consumption):
        state["saved"] = consumption
        return consumption

    monkeypatch.setattr(svc.consumption_repository, "create", fake_create)
    monkeypatch.setattr(svc.audit_service, "log", lambda *a, **k: None)
    return state


def lunch(**kwargs):
    data = {"employee_id": "e1"}
    data.update(kwargs)
    return LunchConsumptionCreateRequest(**data)


def test_le_dejeuner_est_facture_au_prix_unique(db, env):
    result = consumption_service.record_lunch(db, lunch(), MANAGER)

    assert result.amount == Decimal("3000.00")
    assert result.budget_category is BudgetCategory.LUNCH
    assert result.quantity == 1
    assert result.status is ConsumptionStatus.SERVED


def test_le_dejeuner_couvre_tout_le_menu_sans_produit(db, env):
    result = consumption_service.record_lunch(db, lunch(), MANAGER)

    assert result.product_id is None
    assert result.daily_meal_id == "meal-1"
    assert result.consumed_on == TODAY


def test_le_plafond_dejeuner_est_verifie_avec_le_prix_unique(db, env):
    consumption_service.record_lunch(db, lunch(), MANAGER)

    call = env["limits"][0]
    assert call["category"] is BudgetCategory.LUNCH
    assert call["amount"] == Decimal("3000.00")


def test_un_second_dejeuner_le_meme_jour_est_refuse(db, env):
    env["already_served"] = True

    with pytest.raises(HTTPException) as exc:
        consumption_service.record_lunch(db, lunch(), MANAGER)

    assert exc.value.status_code == 409
    assert env["saved"] is None


def test_sans_menu_ce_jour_la_le_dejeuner_est_refuse(db, env):
    env["meals"] = {}

    with pytest.raises(HTTPException) as exc:
        consumption_service.record_lunch(db, lunch(), MANAGER)

    assert exc.value.status_code == 404
    assert env["saved"] is None


def test_sans_prix_du_dejeuner_defini_l_enregistrement_est_refuse(db, env):
    env["lunch_price"] = None

    with pytest.raises(HTTPException) as exc:
        consumption_service.record_lunch(db, lunch(), MANAGER)

    assert exc.value.status_code == 409
    assert "prix du déjeuner" in exc.value.detail
    assert env["saved"] is None


def test_un_depassement_de_plafond_empeche_le_dejeuner(db, env, monkeypatch):
    def refuse(db, **kwargs):
        raise HTTPException(status_code=409, detail="Plafond LUNCH dépassé")

    monkeypatch.setattr(consumption_service.budget_service, "ensure_within_limits", refuse)

    with pytest.raises(HTTPException):
        consumption_service.record_lunch(db, lunch(), MANAGER)

    assert env["saved"] is None


def test_l_empreinte_est_tracee_pour_le_dejeuner(db, env):
    result = consumption_service.record_lunch(
        db, lunch(employee_id=None, fingerprint_code="FP-DEMO-EMP001"), MANAGER
    )

    assert result.fingerprint_id == "f1"
