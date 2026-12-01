"""Détail des consommations vu par l'employé (GET /me/consumptions)."""
from datetime import date
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.api.v1 import me
from app.models.consumption import Consumption


@pytest.fixture
def calls(monkeypatch):
    made = []
    monkeypatch.setattr(
        me.consumption_service, "list_consumptions",
        lambda db, **kwargs: made.append(kwargs) or [],
    )
    return made


def test_un_employe_ne_recoit_que_ses_consommations(db, calls):
    user = SimpleNamespace(id="u1", employee_code="EMP-1", email="u1@x.com")

    me.my_consumptions(db, user, date_from=date(2026, 12, 1), date_to=date(2026, 12, 1))

    assert calls[0]["employee_id"] == "u1"
    assert calls[0]["date_from"] == calls[0]["date_to"] == date(2026, 12, 1)


def test_sans_matricule_il_n_y_a_rien_a_montrer(db, calls):
    user = SimpleNamespace(id="u2", employee_code=None, email="u2@x.com")

    with pytest.raises(HTTPException) as exc:
        me.my_consumptions(db, user, date_from=None, date_to=None)

    assert exc.value.status_code == 404
    assert calls == []


def test_le_montant_d_une_ligne_servie_reste_celui_du_service():
    served = SimpleNamespace(amount=Decimal("800"), quantity=2, product=SimpleNamespace(price=Decimal("999")))
    waiting = SimpleNamespace(amount=None, quantity=2, product=SimpleNamespace(price=Decimal("500")))

    assert Consumption.line_amount.fget(served) == Decimal("800")
    assert Consumption.line_amount.fget(waiting) == Decimal("1000")
