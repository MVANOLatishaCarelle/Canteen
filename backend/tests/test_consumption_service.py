from datetime import date
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from app.models.budget_category import BudgetCategory
from app.schemas.consumption import ConsumptionCreateRequest
from app.services import consumption_service

EMPLOYEE = SimpleNamespace(id="e1", employee_code="EMP-001", first_name="Jean", last_name="Mvano")
MANAGER = SimpleNamespace(id="m1")
PRODUCT = SimpleNamespace(
    id="p1", name="Salade d'avocat", price=Decimal("2500.00"), budget_category=BudgetCategory.AVOCADO
)
# Produit du déjeuner : pas de prix, il est inclus dans le prix du déjeuner.
LUNCH_PRODUCT = SimpleNamespace(
    id="p-lunch", name="Poulet DG", price=None, budget_category=BudgetCategory.LUNCH
)


@pytest.fixture
def env(monkeypatch):
    """Dépôts et services voisins remplacés ; renvoie ce qui a été enregistré."""
    state = {"limits": [], "saved": None}
    svc = consumption_service

    monkeypatch.setattr(svc.employee_service, "get_employee", lambda db, eid: EMPLOYEE)
    monkeypatch.setattr(
        svc.employee_service,
        "identify",
        lambda db, code: SimpleNamespace(id="f1", employee=EMPLOYEE),
    )
    monkeypatch.setattr(
        svc.product_repository,
        "get_by_id",
        lambda db, pid: {"p1": PRODUCT, "p-lunch": LUNCH_PRODUCT}.get(pid),
    )
    monkeypatch.setattr(svc.daily_meal_repository, "get_by_id", lambda db, mid: None)

    def fake_limits(db, **kwargs):
        state["limits"].append(kwargs)

    monkeypatch.setattr(svc.budget_service, "ensure_within_limits", fake_limits)

    def fake_create(db, consumption):
        state["saved"] = consumption
        return consumption

    monkeypatch.setattr(svc.consumption_repository, "create", fake_create)
    monkeypatch.setattr(svc.audit_service, "log", lambda *a, **k: None)
    return state


def request(**kwargs):
    data = {"employee_id": "e1", "product_id": "p1"}
    data.update(kwargs)
    return ConsumptionCreateRequest(**data)


def test_le_montant_par_defaut_est_le_prix_du_produit(db, env):
    result = consumption_service.record_consumption(db, request(), MANAGER)

    assert result.amount == Decimal("2500.00")
    assert result.budget_category is BudgetCategory.AVOCADO
    assert result.recorded_by_id == "m1"


def test_un_montant_explicite_remplace_le_prix(db, env):
    result = consumption_service.record_consumption(db, request(amount=Decimal("1800")), MANAGER)

    assert result.amount == Decimal("1800")


def test_la_date_par_defaut_est_aujourd_hui(db, env):
    result = consumption_service.record_consumption(db, request(), MANAGER)

    assert result.consumed_on == date.today()


def test_les_plafonds_sont_verifies_avec_la_categorie_du_produit(db, env):
    consumption_service.record_consumption(db, request(), MANAGER)

    call = env["limits"][0]
    assert call["category"] is BudgetCategory.AVOCADO
    assert call["amount"] == Decimal("2500.00")


def test_un_depassement_de_plafond_empeche_l_enregistrement(db, env, monkeypatch):
    def refuse(db, **kwargs):
        raise HTTPException(status_code=409, detail="Plafond LUNCH dépassé")

    monkeypatch.setattr(consumption_service.budget_service, "ensure_within_limits", refuse)

    with pytest.raises(HTTPException) as exc:
        consumption_service.record_consumption(db, request(), MANAGER)

    assert exc.value.status_code == 409
    assert env["saved"] is None


def test_l_identification_par_empreinte_trace_l_empreinte(db, env):
    result = consumption_service.record_consumption(
        db, request(employee_id=None, fingerprint_code="FP-DEMO-EMP001"), MANAGER
    )

    assert result.fingerprint_id == "f1"
    assert result.employee_id == "e1"


def test_un_produit_inconnu_est_refuse(db, env):
    with pytest.raises(HTTPException) as exc:
        consumption_service.record_consumption(db, request(product_id="zzz"), MANAGER)

    assert exc.value.status_code == 404


def test_le_produit_doit_faire_partie_du_repas_indique(db, env, monkeypatch):
    meal = SimpleNamespace(id="m1", service_date=date(2026, 10, 12), products=[SimpleNamespace(id="autre")])
    monkeypatch.setattr(consumption_service.daily_meal_repository, "get_by_id", lambda db, mid: meal)

    with pytest.raises(HTTPException) as exc:
        consumption_service.record_consumption(db, request(daily_meal_id="m1"), MANAGER)

    assert exc.value.status_code == 400


def test_il_faut_identifier_l_employe_d_une_seule_facon():
    with pytest.raises(ValidationError):
        ConsumptionCreateRequest(product_id="p1")
    with pytest.raises(ValidationError):
        ConsumptionCreateRequest(product_id="p1", employee_id="e1", fingerprint_code="FP-DEMO-EMP001")


def test_un_montant_negatif_est_refuse():
    with pytest.raises(ValidationError):
        ConsumptionCreateRequest(product_id="p1", employee_id="e1", amount=Decimal("-1"))


def test_un_repas_saisi_au_comptoir_est_servi_tout_de_suite(db, env):
    from app.models.consumption_status import ConsumptionStatus

    result = consumption_service.record_consumption(db, request(), MANAGER)

    assert result.status is ConsumptionStatus.SERVED
    assert result.served_at is not None
    assert result.order_ref is None


def test_le_montant_est_le_prix_multiplie_par_la_quantite(db, env):
    result = consumption_service.record_consumption(db, request(quantity=3), MANAGER)

    assert result.quantity == 3
    assert result.amount == Decimal("7500.00")


def test_les_plafonds_portent_sur_le_montant_total_de_la_ligne(db, env):
    consumption_service.record_consumption(db, request(quantity=2), MANAGER)

    assert env["limits"][0]["amount"] == Decimal("5000.00")


def test_un_produit_du_dejeuner_ne_s_enregistre_pas_a_l_unite(db, env):
    with pytest.raises(HTTPException) as exc:
        consumption_service.record_consumption(db, request(product_id="p-lunch"), MANAGER)

    assert exc.value.status_code == 400
    assert "déjeuner" in exc.value.detail
    assert env["saved"] is None
