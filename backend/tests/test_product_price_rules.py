"""Prix des produits : aucun pour le déjeuner (prix unique), obligatoire ailleurs."""

from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from app.models.budget_category import BudgetCategory
from app.schemas.product import ProductCreateRequest, ProductUpdateRequest
from app.services import product_service

ADMIN = SimpleNamespace(id="a1", email="admin@example.com")


def create(**kwargs):
    data = {"name": "Poulet DG", "category_id": "c1"}
    data.update(kwargs)
    return ProductCreateRequest(**data)


def test_un_produit_du_dejeuner_se_cree_sans_prix():
    payload = create(budget_category=BudgetCategory.LUNCH)

    assert payload.price is None


def test_un_produit_du_dejeuner_avec_un_prix_est_refuse():
    with pytest.raises(ValidationError):
        create(budget_category=BudgetCategory.LUNCH, price=Decimal("2500"))


def test_un_produit_hors_dejeuner_exige_un_prix():
    with pytest.raises(ValidationError):
        create(budget_category=BudgetCategory.BREAKFAST)

    assert create(budget_category=BudgetCategory.BREAKFAST, price=Decimal("600")).price == Decimal("600")


@pytest.fixture
def env(monkeypatch):
    state = {"pending_orders": False}
    svc = product_service

    monkeypatch.setattr(svc.product_repository, "save", lambda db, product: product)
    monkeypatch.setattr(svc.product_repository, "get_by_name", lambda db, name: None)
    monkeypatch.setattr(
        svc.order_repository,
        "has_pending_rows_for_product",
        lambda db, pid: state["pending_orders"],
    )
    monkeypatch.setattr(svc.audit_service, "log", lambda *a, **k: None)
    return state


def product(category=BudgetCategory.BREAKFAST, price=Decimal("600.00")):
    return SimpleNamespace(id="p1", name="Jus de gingembre", budget_category=category, price=price)


def test_passer_un_produit_au_dejeuner_efface_son_prix(db, env):
    result = product_service.update_product(
        db, product(), ProductUpdateRequest(budget_category=BudgetCategory.LUNCH), ADMIN
    )

    assert result.budget_category is BudgetCategory.LUNCH
    assert result.price is None


def test_donner_un_prix_a_un_produit_du_dejeuner_est_refuse(db, env):
    with pytest.raises(HTTPException) as exc:
        product_service.update_product(
            db,
            product(BudgetCategory.LUNCH, None),
            ProductUpdateRequest(price=Decimal("2000")),
            ADMIN,
        )

    assert exc.value.status_code == 400


def test_sortir_un_produit_du_dejeuner_exige_un_prix(db, env):
    with pytest.raises(HTTPException) as exc:
        product_service.update_product(
            db,
            product(BudgetCategory.LUNCH, None),
            ProductUpdateRequest(budget_category=BudgetCategory.BREAKFAST),
            ADMIN,
        )

    assert exc.value.status_code == 400

    result = product_service.update_product(
        db,
        product(BudgetCategory.LUNCH, None),
        ProductUpdateRequest(budget_category=BudgetCategory.BREAKFAST, price=Decimal("800")),
        ADMIN,
    )

    assert result.price == Decimal("800")


def test_un_produit_en_commande_ne_passe_pas_au_dejeuner(db, env):
    env["pending_orders"] = True

    with pytest.raises(HTTPException) as exc:
        product_service.update_product(
            db, product(), ProductUpdateRequest(budget_category=BudgetCategory.LUNCH), ADMIN
        )

    assert exc.value.status_code == 409
