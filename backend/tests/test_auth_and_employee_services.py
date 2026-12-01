from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.core.security import hash_fingerprint, hash_password
from app.models.role import UserRole
from app.schemas.employee import FingerprintEnrollRequest
from app.services import auth_service, employee_service


from app.models.user import User


def user(active=True, with_account=True):
    return User(
        id="u1", email="a@b.c", role=UserRole.EMPLOYEE, is_active=active,
        password_hash=hash_password("Secret123!") if with_account else None,
    )


def test_connexion_reussie(db, monkeypatch):
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: user())

    assert auth_service.authenticate(db, "a@b.c", "Secret123!").id == "u1"


def test_mauvais_mot_de_passe_et_email_inconnu_donnent_le_meme_message(db, monkeypatch):
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: user())
    with pytest.raises(HTTPException) as bad_password:
        auth_service.authenticate(db, "a@b.c", "faux")

    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: None)
    with pytest.raises(HTTPException) as unknown:
        auth_service.authenticate(db, "x@y.z", "Secret123!")

    assert bad_password.value.status_code == unknown.value.status_code == 401
    assert bad_password.value.detail == unknown.value.detail


def test_un_compte_desactive_est_refuse(db, monkeypatch):
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: user(active=False))

    with pytest.raises(HTTPException) as exc:
        auth_service.authenticate(db, "a@b.c", "Secret123!")

    assert exc.value.status_code == 403


def test_inscription_refusee_si_l_email_existe(db, monkeypatch):
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: user())

    with pytest.raises(HTTPException) as exc:
        auth_service.register_user(db, "a@b.c", "Secret123!", UserRole.EMPLOYEE)

    assert exc.value.status_code == 409


def test_une_personne_sans_compte_ne_peut_pas_se_connecter(db, monkeypatch):
    monkeypatch.setattr(
        auth_service.user_repository, "get_by_email", lambda db, e: user(with_account=False)
    )

    with pytest.raises(HTTPException) as exc:
        auth_service.authenticate(db, "a@b.c", "Secret123!")

    assert exc.value.status_code == 401


def test_l_inscription_avec_l_email_d_une_fiche_sans_compte_ouvre_le_compte(db, monkeypatch):
    fiche = user(with_account=False)
    saved = {}
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: fiche)

    def fake_activate(db, existing, password_hash):
        existing.password_hash = password_hash
        saved["user"] = existing
        return existing

    monkeypatch.setattr(auth_service.user_repository, "activate_account", fake_activate)
    monkeypatch.setattr(auth_service.audit_service, "log", lambda *a, **k: None)

    result = auth_service.register_user(db, "a@b.c", "Secret123!", UserRole.EMPLOYEE)

    assert result is fiche
    assert result.has_account is True
    assert result.role is UserRole.EMPLOYEE


def test_un_admin_peut_choisir_le_role_en_ouvrant_le_compte(db, monkeypatch):
    fiche = user(with_account=False)
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: fiche)
    monkeypatch.setattr(
        auth_service.user_repository, "activate_account",
        lambda db, existing, password_hash: setattr(existing, "password_hash", password_hash) or existing,
    )
    monkeypatch.setattr(auth_service.audit_service, "log", lambda *a, **k: None)

    result = auth_service.register_user(
        db, "a@b.c", "Secret123!", UserRole.MEAL_MANAGER, actor=SimpleNamespace(id="adm")
    )

    assert result.role is UserRole.MEAL_MANAGER


def test_inscription_stocke_un_mot_de_passe_hache(db, monkeypatch):
    created = {}
    monkeypatch.setattr(auth_service.user_repository, "get_by_email", lambda db, e: None)

    def fake_create(db, email, password_hash, role):
        created.update(password_hash=password_hash)
        return SimpleNamespace(id="u2", email=email, role=role)

    monkeypatch.setattr(auth_service.user_repository, "create", fake_create)
    monkeypatch.setattr(auth_service.audit_service, "log", lambda *a, **k: None)

    auth_service.register_user(db, "n@b.c", "Secret123!", UserRole.EMPLOYEE)

    assert created["password_hash"] != "Secret123!"


def test_identification_par_empreinte_reussie(db, monkeypatch):
    seen = {}

    def fake_get(db, template_hash):
        seen["hash"] = template_hash
        return SimpleNamespace(id="f1")

    monkeypatch.setattr(employee_service.employee_repository, "get_fingerprint_by_hash", fake_get)

    assert employee_service.identify(db, "FP-DEMO-EMP001").id == "f1"
    assert seen["hash"] == hash_fingerprint("FP-DEMO-EMP001")


def test_empreinte_inconnue(db, monkeypatch):
    monkeypatch.setattr(employee_service.employee_repository, "get_fingerprint_by_hash", lambda db, h: None)

    with pytest.raises(HTTPException) as exc:
        employee_service.identify(db, "FP-INCONNU-1")

    assert exc.value.status_code == 404


def test_une_empreinte_ne_peut_pas_etre_enrolee_pour_deux_employes(db, monkeypatch):
    monkeypatch.setattr(
        employee_service.employee_repository,
        "get_fingerprint_by_hash",
        lambda db, h: SimpleNamespace(employee_id="e2"),
    )
    employee = SimpleNamespace(id="e1", first_name="Jean", last_name="X")

    with pytest.raises(HTTPException) as exc:
        employee_service.enroll_fingerprint(
            db, employee, FingerprintEnrollRequest(fingerprint_code="FP-DEMO-EMP001"), SimpleNamespace(id="m1")
        )

    assert exc.value.status_code == 409


def test_un_employe_cree_sans_email_n_a_pas_de_compte(db, monkeypatch):
    from app.schemas.employee import EmployeeCreateRequest

    created = {}
    monkeypatch.setattr(employee_service.employee_repository, "get_by_code", lambda db, c: None)
    monkeypatch.setattr(employee_service.employee_repository, "get_by_email", lambda db, e: None)

    def fake_create(db, person):
        created["person"] = person
        return person

    monkeypatch.setattr(employee_service.employee_repository, "create", fake_create)
    monkeypatch.setattr(employee_service.audit_service, "log", lambda *a, **k: None)

    person = employee_service.create_employee(
        db,
        EmployeeCreateRequest(first_name="Alice", last_name="Niyo", employee_code="EMP-9"),
        actor=SimpleNamespace(id="m1"),
    )

    assert person.password_hash is None
    assert person.has_account is False
    assert person.role is UserRole.EMPLOYEE


def test_creer_un_employe_avec_l_email_d_un_compte_rattache_la_fiche(db, monkeypatch):
    from app.schemas.employee import EmployeeCreateRequest

    compte = user()
    monkeypatch.setattr(employee_service.employee_repository, "get_by_code", lambda db, c: None)
    monkeypatch.setattr(employee_service.employee_repository, "get_by_email", lambda db, e: compte)
    monkeypatch.setattr(employee_service.employee_repository, "save", lambda db, p: p)
    monkeypatch.setattr(employee_service.audit_service, "log", lambda *a, **k: None)

    person = employee_service.create_employee(
        db,
        EmployeeCreateRequest(
            first_name="Jean", last_name="Mukiza", employee_code="EMP-1", email="a@b.c"
        ),
        actor=SimpleNamespace(id="m1"),
    )

    assert person is compte
    assert person.employee_code == "EMP-1"
    assert person.has_account is True


def test_un_email_deja_porte_par_un_autre_employe_est_refuse(db, monkeypatch):
    from app.schemas.employee import EmployeeCreateRequest

    autre = user()
    autre.employee_code = "EMP-2"
    monkeypatch.setattr(employee_service.employee_repository, "get_by_code", lambda db, c: None)
    monkeypatch.setattr(employee_service.employee_repository, "get_by_email", lambda db, e: autre)

    with pytest.raises(HTTPException) as exc:
        employee_service.create_employee(
            db,
            EmployeeCreateRequest(
                first_name="Jean", last_name="Mukiza", employee_code="EMP-1", email="a@b.c"
            ),
            actor=SimpleNamespace(id="m1"),
        )

    assert exc.value.status_code == 409
