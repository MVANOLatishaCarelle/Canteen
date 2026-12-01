from datetime import date, datetime, timezone
from decimal import Decimal
from types import SimpleNamespace

import pytest
from fastapi import HTTPException

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.order_status import OrderStatus
from app.models.order_type import OrderType
from app.models.role import UserRole
from app.schemas.order import OrderCreateRequest, OrderItemRequest, OrderUpdateRequest
from app.services import order_service
from app.services.order_service import OrderView

DAY = date(2026, 10, 12)
NOW = datetime(2026, 10, 1, tzinfo=timezone.utc)


def make_user(user_id="u1", role=UserRole.EMPLOYEE, code="EMP-1", first="Jean", last="Mukiza"):
    return SimpleNamespace(
        id=user_id, role=role, employee_code=code, first_name=first, last_name=last,
        email=f"{user_id}@x.com",
    )


def make_product(product_id="p1", price="500", category=BudgetCategory.BREAKFAST, available=True):
    return SimpleNamespace(
        id=product_id, name=f"Produit {product_id}", price=Decimal(price),
        budget_category=category, is_available=available,
    )


def make_row(product, quantity=1, status=ConsumptionStatus.ORDERED, user=None, ref="ref-1", amount=None):
    user = user or make_user()
    return SimpleNamespace(
        id=f"row-{product.id}", order_ref=ref, employee=user, employee_id=user.id,
        product=product, product_id=product.id, product_name=product.name,
        unit_price=product.price, budget_category=product.budget_category,
        quantity=quantity, status=status, amount=amount, note=None,
        consumed_on=DAY, confirmed_at=None, served_at=None, cancelled_at=None, received_at=None,
        refused_at=None,
        created_at=NOW, updated_at=NOW, recorded_by_id=user.id,
    )


def make_view(status=ConsumptionStatus.ORDERED, products=None, user=None):
    products = products or [make_product("p1"), make_product("p2", "700")]
    rows = [make_row(p, 2 if i == 0 else 1, status, user) for i, p in enumerate(products)]
    return OrderView(rows)


@pytest.fixture
def repo(monkeypatch):
    r = order_service.order_repository
    state = {"added": None, "deleted": None}
    monkeypatch.setattr(r, "active_rows", lambda *a, **k: [])
    monkeypatch.setattr(r, "add_all", lambda db, rows: state.update(added=rows) or rows)
    monkeypatch.setattr(r, "delete_rows", lambda db, rows: state.update(deleted=rows))
    monkeypatch.setattr(r, "save", lambda db: None)
    monkeypatch.setattr(r, "rows_by_ref", lambda db, ref: state.get("rows") or [])
    products = {"p1": make_product("p1"), "p2": make_product("p2", "700")}
    monkeypatch.setattr(order_service.product_repository, "get_by_id", lambda db, pid: products.get(pid))
    state["products"] = products
    state["limits"] = []
    monkeypatch.setattr(
        order_service.budget_service, "ensure_within_limits",
        lambda db, **kwargs: state["limits"].append(kwargs),
    )
    return state


def payload(items=None, order_type=OrderType.BREAKFAST):
    return OrderCreateRequest(
        order_type=order_type,
        service_date=DAY,
        items=items or [OrderItemRequest(product_id="p1", quantity=2)],
    )


# ---------- création : une ligne (consommation) par produit ----------
def test_une_commande_cree_une_consommation_commandee_par_produit(db, repo):
    items = [OrderItemRequest(product_id="p1", quantity=2), OrderItemRequest(product_id="p2")]

    order = order_service.create_order(db, make_user(), payload(items))

    rows = repo["added"]
    assert len(rows) == 2
    assert all(r.status is ConsumptionStatus.ORDERED for r in rows)
    assert all(r.amount is None for r in rows)
    assert len({r.order_ref for r in rows}) == 1
    assert [(r.product_id, r.quantity) for r in rows] == [("p1", 2), ("p2", 1)]
    assert order.status is OrderStatus.PENDING


def test_les_lignes_portent_l_employe_la_date_et_la_categorie(db, repo):
    order_service.create_order(db, make_user("u9"), payload())

    row = repo["added"][0]
    assert row.employee_id == "u9"
    assert row.recorded_by_id == "u9"
    assert row.consumed_on == DAY
    assert row.budget_category is BudgetCategory.BREAKFAST


def test_une_commande_sans_ligne_est_refusee():
    with pytest.raises(ValueError):
        OrderCreateRequest(order_type=OrderType.BREAKFAST, service_date=DAY, items=[])


def test_la_quantite_d_une_ligne_doit_etre_comprise_entre_1_et_20():
    for bad in (0, 21):
        with pytest.raises(ValueError):
            OrderItemRequest(product_id="p1", quantity=bad)


def test_il_faut_un_matricule_pour_commander(db, repo):
    with pytest.raises(HTTPException) as exc:
        order_service.create_order(db, make_user(code=None), payload())

    assert exc.value.status_code == 409


def test_plusieurs_commandes_le_meme_jour_sont_acceptees(db, repo):
    first = order_service.create_order(db, make_user(), payload())
    second = order_service.create_order(db, make_user(), payload())

    assert first.id != second.id
    assert second.status is OrderStatus.PENDING


def test_un_produit_inconnu_est_refuse(db, repo):
    with pytest.raises(HTTPException) as exc:
        order_service.create_order(db, make_user(), payload([OrderItemRequest(product_id="zzz")]))

    assert exc.value.status_code == 404


def test_un_produit_indisponible_est_refuse(db, repo):
    repo["products"]["p1"].is_available = False

    with pytest.raises(HTTPException) as exc:
        order_service.create_order(db, make_user(), payload())

    assert exc.value.status_code == 409


def test_le_produit_doit_relever_de_la_ligne_du_type_de_commande(db, repo):
    repo["products"]["p1"].budget_category = BudgetCategory.LUNCH

    with pytest.raises(HTTPException) as exc:
        order_service.create_order(db, make_user(), payload())

    assert exc.value.status_code == 400


def test_un_produit_ne_peut_figurer_qu_une_fois(db, repo):
    items = [OrderItemRequest(product_id="p1"), OrderItemRequest(product_id="p1", quantity=3)]

    with pytest.raises(HTTPException) as exc:
        order_service.create_order(db, make_user(), payload(items))

    assert exc.value.status_code == 400


# ---------- plafonds à la commande ----------
def refuser(db, **kwargs):
    raise HTTPException(status_code=409, detail="Plafond BREAKFAST dépassé")


def test_commander_verifie_le_plafond_sur_le_total_et_les_commandes_en_cours(db, repo):
    items = [OrderItemRequest(product_id="p1", quantity=2), OrderItemRequest(product_id="p2")]

    order = order_service.create_order(db, make_user(), payload(items))

    call = repo["limits"][0]
    assert call["category"] is BudgetCategory.BREAKFAST
    assert call["amount"] == Decimal("1700")
    assert call["consumed_on"] == DAY
    assert call["count_open_orders"] is True
    assert call["exclude_order_ref"] == order.id


def test_une_commande_qui_depasse_le_plafond_n_est_pas_creee(db, repo, monkeypatch):
    monkeypatch.setattr(order_service.budget_service, "ensure_within_limits", refuser)

    with pytest.raises(HTTPException) as exc:
        order_service.create_order(db, make_user(), payload())

    assert exc.value.status_code == 409
    assert repo["added"] is None


def test_une_modification_qui_depasse_le_plafond_garde_l_ancienne_commande(db, repo, monkeypatch):
    monkeypatch.setattr(order_service.budget_service, "ensure_within_limits", refuser)

    with pytest.raises(HTTPException):
        order_service.update_order(
            db, make_view(),
            OrderUpdateRequest(items=[OrderItemRequest(product_id="p2", quantity=20)]),
        )

    assert repo["deleted"] is None
    assert repo["added"] is None


# ---------- refus (trop tard) ----------
def test_refuser_une_commande_en_attente(db, repo, monkeypatch):
    logs = []
    monkeypatch.setattr(order_service.audit_service, "log", lambda *a, **k: logs.append(a[2]))
    order = make_view()
    repo["rows"] = order.rows

    result = order_service.refuse_order(db, order, make_user("m1", UserRole.MEAL_MANAGER))

    assert result.status is OrderStatus.REFUSED
    assert all(r.status is ConsumptionStatus.CANCELLED for r in order.rows)
    assert all(r.refused_at is not None and r.amount is None for r in order.rows)
    assert all(r.recorded_by_id == "m1" for r in order.rows)
    assert logs == ["order.refused"]


@pytest.mark.parametrize(
    "status", [ConsumptionStatus.CONFIRMED, ConsumptionStatus.SERVED, ConsumptionStatus.CANCELLED]
)
def test_seule_une_commande_en_attente_peut_etre_refusee(db, repo, status):
    with pytest.raises(HTTPException) as exc:
        order_service.refuse_order(db, make_view(status), make_user("m1", UserRole.MEAL_MANAGER))

    assert exc.value.status_code == 409


# ---------- vue d'une commande ----------
def test_la_vue_regroupe_les_lignes_et_traduit_le_statut():
    view = make_view(ConsumptionStatus.CONFIRMED)

    assert view.id == "ref-1"
    assert view.order_type is OrderType.BREAKFAST
    assert view.status is OrderStatus.CONFIRMED
    assert len(view.items) == 2


def test_le_total_est_estime_au_prix_actuel_tant_que_la_commande_n_est_pas_servie():
    assert make_view().total_amount == Decimal("1700")


def test_le_total_d_une_commande_servie_utilise_les_montants_figes():
    rows = [make_row(make_product("p1", "999"), 2, ConsumptionStatus.SERVED, amount=Decimal("1000"))]

    assert OrderView(rows).total_amount == Decimal("1000")


# ---------- modification ----------
def test_modifier_les_produits_d_une_commande_en_attente(db, repo):
    order = make_view()

    order_service.update_order(
        db, order, OrderUpdateRequest(items=[OrderItemRequest(product_id="p2", quantity=3)])
    )

    assert [(r.product_id, r.quantity) for r in repo["added"]] == [("p2", 3)]
    assert repo["deleted"] == order.rows
    assert repo["added"][0].order_ref == "ref-1"


def test_modifier_une_commande_confirmee_est_interdit(db, repo):
    with pytest.raises(HTTPException) as exc:
        order_service.update_order(db, make_view(ConsumptionStatus.CONFIRMED), OrderUpdateRequest(note="x"))

    assert exc.value.status_code == 409


# ---------- cycle de vie ----------
def test_confirmer_renseigne_la_date_de_confirmation(db, repo, monkeypatch):
    order = make_view()
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: order.rows)

    result = order_service.confirm_order(db, order)

    assert result.status is OrderStatus.CONFIRMED
    assert all(r.confirmed_at is not None for r in order.rows)


def test_annuler_une_commande_en_attente(db, repo, monkeypatch):
    order = make_view()
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: order.rows)

    result = order_service.cancel_order(db, order)

    assert result.status is OrderStatus.CANCELLED
    assert all(r.cancelled_at is not None for r in order.rows)


def test_annuler_une_commande_confirmee_est_interdit(db, repo):
    with pytest.raises(HTTPException) as exc:
        order_service.cancel_order(db, make_view(ConsumptionStatus.CONFIRMED))

    assert exc.value.status_code == 409


def test_une_commande_finale_ne_peut_plus_changer(db, repo):
    with pytest.raises(HTTPException):
        order_service.confirm_order(db, make_view(ConsumptionStatus.SERVED))


# ---------- service : les lignes deviennent des consommations servies ----------
MANAGER = make_user("m1", UserRole.MEAL_MANAGER, code=None)


@pytest.fixture
def serving(monkeypatch, repo):
    state = {"limits": []}
    monkeypatch.setattr(
        order_service.budget_service, "ensure_within_limits",
        lambda db, **kwargs: state["limits"].append(kwargs),
    )
    monkeypatch.setattr(order_service.audit_service, "log", lambda *a, **k: None)
    return state


def test_servir_fige_le_montant_de_chaque_ligne(db, serving, monkeypatch):
    order = make_view(ConsumptionStatus.CONFIRMED)
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: order.rows)

    result = order_service.complete_order(db, order, MANAGER)

    assert result.status is OrderStatus.COMPLETED
    assert [r.amount for r in order.rows] == [Decimal("1000"), Decimal("700")]
    assert all(r.status is ConsumptionStatus.SERVED for r in order.rows)
    assert all(r.served_at is not None for r in order.rows)
    assert all(r.recorded_by_id == "m1" for r in order.rows)


def test_servir_verifie_les_plafonds_sur_le_total_de_la_commande(db, serving, monkeypatch):
    order = make_view(ConsumptionStatus.CONFIRMED)
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: order.rows)

    order_service.complete_order(db, order, MANAGER)

    assert len(serving["limits"]) == 1
    call = serving["limits"][0]
    assert call["category"] is BudgetCategory.BREAKFAST
    assert call["amount"] == Decimal("1700")
    assert call["consumed_on"] == DAY


def test_un_plafond_depasse_laisse_la_commande_confirmee(db, serving, monkeypatch):
    def refuse(db, **kwargs):
        raise HTTPException(status_code=409, detail="Plafond BREAKFAST dépassé")

    monkeypatch.setattr(order_service.budget_service, "ensure_within_limits", refuse)
    order = make_view(ConsumptionStatus.CONFIRMED)

    with pytest.raises(HTTPException) as exc:
        order_service.complete_order(db, order, MANAGER)

    assert exc.value.status_code == 409
    assert all(r.status is ConsumptionStatus.CONFIRMED for r in order.rows)
    assert all(r.amount is None for r in order.rows)


def test_servir_une_commande_en_attente_est_interdit(db, serving):
    with pytest.raises(HTTPException) as exc:
        order_service.complete_order(db, make_view(), MANAGER)

    assert exc.value.status_code == 409


def test_servir_sans_matricule_est_refuse(db, serving):
    order = make_view(ConsumptionStatus.CONFIRMED, user=make_user(code=None))

    with pytest.raises(HTTPException) as exc:
        order_service.complete_order(db, order, MANAGER)

    assert exc.value.status_code == 409


# ---------- visibilité ----------
def test_un_employe_ne_voit_pas_la_commande_d_un_autre(db, monkeypatch):
    other = make_view(user=make_user("autre"))
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: other.rows)

    with pytest.raises(HTTPException) as exc:
        order_service.get_order(db, "ref-1", make_user("u1"))

    assert exc.value.status_code == 404


def test_une_commande_inconnue_est_introuvable(db, monkeypatch):
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: [])

    with pytest.raises(HTTPException) as exc:
        order_service.get_order(db, "zzz", make_user("m1", UserRole.MEAL_MANAGER))

    assert exc.value.status_code == 404


def test_un_gestionnaire_voit_toutes_les_commandes(db, monkeypatch):
    other = make_view(user=make_user("autre"))
    monkeypatch.setattr(order_service.order_repository, "rows_by_ref", lambda db, ref: other.rows)

    order = order_service.get_order(db, "ref-1", make_user("m1", UserRole.MEAL_MANAGER))

    assert order.user_id == "autre"


def test_seul_l_auteur_peut_modifier_sa_commande():
    with pytest.raises(HTTPException) as exc:
        order_service.ensure_owner(make_view(user=make_user("u1")), make_user("m1", UserRole.ADMIN))

    assert exc.value.status_code == 403


def test_l_employe_est_limite_a_ses_commandes(db, monkeypatch):
    seen = {}

    def fake_list(db, **kwargs):
        seen.update(kwargs)
        return []

    monkeypatch.setattr(order_service.order_repository, "list_rows", fake_list)
    order_service.list_orders(db, make_user("u1"), user_id="autre")

    assert seen["user_id"] == "u1"


def test_la_liste_regroupe_les_lignes_par_numero_de_commande(db, monkeypatch):
    user = make_user()
    rows = [
        make_row(make_product("p1"), ref="A", user=user),
        make_row(make_product("p2"), ref="A", user=user),
        make_row(make_product("p1"), ref="B", user=user),
    ]
    monkeypatch.setattr(order_service.order_repository, "list_rows", lambda db, **k: rows)

    orders = order_service.list_orders(db, user)

    assert [(o.id, len(o.items)) for o in orders] == [("A", 2), ("B", 1)]


# --- Réception : l'employé confirme avoir reçu sa commande distribuée ---------


def served_view(user=None, received_at=None):
    view = make_view(ConsumptionStatus.SERVED, user=user)
    for row in view.rows:
        row.amount = Decimal("1000")
        row.received_at = received_at
    return OrderView(view.rows)


def test_une_commande_servie_sans_confirmation_reste_distribuee():
    assert served_view().status is OrderStatus.COMPLETED


def test_une_commande_servie_confirmee_par_l_employe_est_recue():
    assert served_view(received_at=NOW).status is OrderStatus.RECEIVED


def test_recevoir_renseigne_la_date_sans_toucher_au_montant(db, repo, monkeypatch):
    user = make_user()
    order = served_view(user)
    monkeypatch.setattr(order_service.order_repository, "save", lambda db: None)
    monkeypatch.setattr(
        order_service.order_repository, "rows_by_ref", lambda db, ref: order.rows
    )
    monkeypatch.setattr(order_service.audit_service, "log", lambda *a, **k: None)

    received = order_service.receive_order(db, order, actor=user)

    assert received.status is OrderStatus.RECEIVED
    assert all(row.received_at is not None for row in order.rows)
    assert all(row.status is ConsumptionStatus.SERVED for row in order.rows)
    assert received.total_amount == Decimal("2000")  # 2 lignes × 1000, inchangé


@pytest.mark.parametrize(
    "status",
    [ConsumptionStatus.ORDERED, ConsumptionStatus.CONFIRMED, ConsumptionStatus.CANCELLED],
)
def test_recevoir_une_commande_non_distribuee_est_interdit(db, repo, status):
    with pytest.raises(HTTPException) as error:
        order_service.receive_order(db, make_view(status), actor=make_user())

    assert error.value.status_code == 409


def test_recevoir_deux_fois_est_interdit(db, repo):
    with pytest.raises(HTTPException) as error:
        order_service.receive_order(db, served_view(received_at=NOW), actor=make_user())

    assert error.value.status_code == 409


def test_le_filtre_recue_ne_cible_que_les_commandes_servies(db, monkeypatch):
    seen = {}
    monkeypatch.setattr(
        order_service.order_repository,
        "list_rows",
        lambda db, **kwargs: seen.update(kwargs) or [],
    )
    manager = make_user("m1", UserRole.MEAL_MANAGER)

    order_service.list_orders(db, viewer=manager, order_status=OrderStatus.RECEIVED)
    assert seen["status"] is ConsumptionStatus.SERVED and seen["received"] is True

    order_service.list_orders(db, viewer=manager, order_status=OrderStatus.COMPLETED)
    assert seen["status"] is ConsumptionStatus.SERVED and seen["received"] is False

    order_service.list_orders(db, viewer=manager, order_status=OrderStatus.PENDING)
    assert seen["received"] is None
