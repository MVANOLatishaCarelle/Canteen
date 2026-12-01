"""Périodes des rapports : un mois, plusieurs mois, tout l'historique — et
les montants à déduire calculés mois par mois sur un intervalle."""

from datetime import date
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.models.budget_category import BudgetCategory
from app.services import report_service
from app.services.report_service import MonthPeriod


def test_par_defaut_le_mois_en_cours(db):
    today = date.today()

    period = report_service.resolve_month_period(db)

    assert period == MonthPeriod((today.year, today.month), (today.year, today.month))
    assert period.all_months is False


def test_un_mois_donne(db):
    period = report_service.resolve_month_period(db, year=2026, month=2)

    assert period.date_from == date(2026, 2, 1)
    assert period.date_to == date(2026, 2, 28)
    assert period.slug == "2026-02"


def test_plusieurs_mois_a_cheval_sur_deux_annees(db):
    period = report_service.resolve_month_period(db, month_from="2025-11", month_to="2026-02")

    assert period.date_from == date(2025, 11, 1)
    assert period.date_to == date(2026, 2, 28)
    assert period.spans_several_months is True
    assert period.slug == "2025-11-au-2026-02"
    assert report_service.months_between(period.first, period.last) == [
        (2025, 11),
        (2025, 12),
        (2026, 1),
        (2026, 2),
    ]


def test_une_seule_borne_vaut_un_seul_mois(db):
    period = report_service.resolve_month_period(db, month_to="2026-09")

    assert period == MonthPeriod((2026, 9), (2026, 9))


def test_intervalle_a_l_envers_refuse(db):
    with pytest.raises(HTTPException) as error:
        report_service.resolve_month_period(db, month_from="2026-11", month_to="2026-08")

    assert error.value.status_code == 400


@pytest.mark.parametrize("value", ["2026-13", "2026-8", "1999-12", "abc"])
def test_mois_mal_forme_refuse(value):
    with pytest.raises(HTTPException) as error:
        report_service.parse_month(value)

    assert error.value.status_code == 400


def test_deux_types_de_periode_a_la_fois_refuses(db):
    with pytest.raises(HTTPException) as error:
        report_service.resolve_month_period(db, year=2026, month=11, all_months=True)

    assert error.value.status_code == 400


def test_tout_l_historique_du_premier_au_dernier_mois_consomme(db, monkeypatch):
    monkeypatch.setattr(
        report_service.report_repository,
        "consumption_bounds",
        lambda *a, **k: (date(2026, 8, 14), date(2026, 11, 3)),
    )

    period = report_service.resolve_month_period(db, all_months=True)

    assert period == MonthPeriod((2026, 8), (2026, 11), all_months=True)
    assert period.date_to == date(2026, 11, 30)
    assert period.slug == "tout"


def test_tout_l_historique_sans_consommation_retombe_sur_le_mois_en_cours(db, monkeypatch):
    today = date.today()
    monkeypatch.setattr(
        report_service.report_repository, "consumption_bounds", lambda *a, **k: (None, None)
    )

    period = report_service.resolve_month_period(db, all_months=True)

    assert period.first == period.last == (today.year, today.month)
    assert period.all_months is True


def test_totaux_par_mois_complets_du_plus_recent_au_plus_ancien(db, monkeypatch):
    monkeypatch.setattr(
        report_service.report_repository,
        "by_month",
        lambda *a, **k: {(2026, 8): (6000.0, 2), (2026, 10): (3000.0, 1)},
    )

    totals = report_service._month_totals(db, date(2026, 8, 1), date(2026, 10, 31))

    assert [(t.year, t.month, t.amount, t.count) for t in totals] == [
        (2026, 10, 3000.0, 1),
        (2026, 9, 0.0, 0),
        (2026, 8, 6000.0, 2),
    ]


def _employee(employee_id, first_name, last_name):
    return SimpleNamespace(
        id=employee_id,
        first_name=first_name,
        last_name=last_name,
        employee_code=f"EMP-{employee_id}",
        department_id=None,
        department=None,
        phone=None,
        email=None,
        is_active=True,
        role="EMPLOYEE",
        has_account=True,
    )


def test_deductions_sur_plusieurs_mois_comparees_au_plafond_de_chaque_mois(db, monkeypatch):
    alice = _employee("1", "Alice", "Akimana")
    bruno = _employee("2", "Bruno", "Bizimana")

    monkeypatch.setattr(
        report_service.report_repository,
        "by_employee_month_and_category",
        lambda *a, **k: [
            (alice, 2026, 10, {BudgetCategory.LUNCH: 9000.0}, 9000.0, 3),
            (alice, 2026, 9, {BudgetCategory.LUNCH: 9000.0}, 9000.0, 3),
            (bruno, 2026, 9, {BudgetCategory.BREAKFAST: 1500.0}, 1500.0, 2),
        ],
    )
    # Alice a relevé son plafond global en octobre : 9000 dépasse en
    # septembre (8000) mais pas en octobre (10000).
    monkeypatch.setattr(
        report_service.budget_repository,
        "for_months",
        lambda *a, **k: {
            ("1", 2026, 9): SimpleNamespace(global_limit=8000),
            ("1", 2026, 10): SimpleNamespace(global_limit=10000),
        },
    )

    report = report_service.deduction_report(db, MonthPeriod((2026, 9), (2026, 10)))
    rows = {(row.employee.id, row.month): row for row in report["rows"]}

    assert report["month_from"] == "2026-09"
    assert report["month_to"] == "2026-10"
    assert report["grand_total"] == 19500.0
    assert report["employee_count"] == 2
    assert report["over_limit_count"] == 1
    assert rows[("1", 9)].over_global_limit is True
    assert rows[("1", 10)].over_global_limit is False
    assert rows[("2", 9)].global_limit is None
    assert rows[("2", 9)].over_global_limit is False
