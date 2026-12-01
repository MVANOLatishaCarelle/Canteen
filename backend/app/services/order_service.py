"""Commandes : une commande est un ensemble de consommations (une par produit)
qui partagent le même `order_ref` et le même statut.

Il n'y a qu'une seule classe, `Consumption`. La « commande » exposée par l'API
est une vue qui regroupe ses lignes ; son statut suit le cycle
ORDERED → CONFIRMED → SERVED, ou ORDERED → CANCELLED (annulée par l'employé,
ou refusée par le gestionnaire quand elle arrive trop tard).

Un employé peut passer plusieurs commandes le même jour.
"""
import uuid
from collections import defaultdict
from datetime import date, datetime, timezone
from decimal import Decimal

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.consumption import Consumption
from app.models.consumption_status import ConsumptionStatus
from app.models.order_status import ALLOWED_TRANSITIONS, OrderStatus, can_transition
from app.models.order_type import OrderType
from app.models.role import UserRole
from app.models.user import User
from app.repositories import order_repository, product_repository
from app.schemas.order import OrderCreateRequest, OrderItemRequest, OrderUpdateRequest
from app.services import audit_service, budget_service


# Statuts exposés qui reposent tous sur une consommation « servie ».
_SERVED_STATUSES = (OrderStatus.COMPLETED, OrderStatus.RECEIVED)
# De même pour une consommation « annulée ».
_CANCELLED_STATUSES = (OrderStatus.CANCELLED, OrderStatus.REFUSED)

# Rôles qui voient et pilotent les commandes de tout le monde.
MANAGER_ROLES = (UserRole.MEAL_MANAGER, UserRole.ADMIN)

# Type de commande <-> ligne budgétaire des produits commandés.
ORDER_TYPE_CATEGORY = {
    OrderType.BREAKFAST: BudgetCategory.BREAKFAST,
    OrderType.AVOCADO: BudgetCategory.AVOCADO,
}
CATEGORY_ORDER_TYPE = {category: order_type for order_type, category in ORDER_TYPE_CATEGORY.items()}

# Statut interne de la consommation <-> statut exposé par l'API des commandes.
TO_API_STATUS = {
    ConsumptionStatus.ORDERED: OrderStatus.PENDING,
    ConsumptionStatus.CONFIRMED: OrderStatus.CONFIRMED,
    ConsumptionStatus.SERVED: OrderStatus.COMPLETED,
    ConsumptionStatus.CANCELLED: OrderStatus.CANCELLED,
}
FROM_API_STATUS = {api: internal for internal, api in TO_API_STATUS.items()}
# « Reçue » est une commande servie que l'employé a confirmée.
FROM_API_STATUS[OrderStatus.RECEIVED] = ConsumptionStatus.SERVED
# « Refusée » est une commande annulée par le gestionnaire.
FROM_API_STATUS[OrderStatus.REFUSED] = ConsumptionStatus.CANCELLED


class OrderView:
    """Vue d'une commande construite à partir de ses lignes (consommations)."""

    def __init__(self, rows: list[Consumption]) -> None:
        first = rows[0]

        self.rows = rows
        self.id = first.order_ref
        self.user = first.employee
        self.user_id = first.employee_id
        self.order_type = CATEGORY_ORDER_TYPE[first.budget_category]
        self.received_at = first.received_at
        self.refused_at = first.refused_at

        if first.status is ConsumptionStatus.SERVED and first.received_at is not None:
            self.status = OrderStatus.RECEIVED
        elif first.status is ConsumptionStatus.CANCELLED and first.refused_at is not None:
            self.status = OrderStatus.REFUSED
        else:
            self.status = TO_API_STATUS[first.status]

        self.service_date = first.consumed_on
        self.items = rows
        self.note = first.note
        self.confirmed_at = first.confirmed_at
        self.completed_at = first.served_at
        self.cancelled_at = first.cancelled_at
        self.created_at = min((row.created_at for row in rows if row.created_at), default=None)
        self.updated_at = max((row.updated_at for row in rows if row.updated_at), default=None)

    @property
    def user_email(self) -> str | None:
        return self.user.email

    @property
    def user_name(self) -> str | None:
        """Nom de l'employé (vide si le compte n'en a pas)."""
        return self.user.full_name or None

    @property
    def total_amount(self) -> Decimal:
        """Montant figé une fois servie, sinon estimé au prix actuel."""
        return sum(
            (
                row.amount if row.amount is not None else row.product.price * row.quantity
                for row in self.rows
            ),
            Decimal(0),
        )


def _is_manager(viewer: User) -> bool:
    return viewer.role in MANAGER_ROLES


def _group(rows: list[Consumption]) -> list[OrderView]:
    grouped: dict[str, list[Consumption]] = {}

    for row in rows:
        grouped.setdefault(row.order_ref, []).append(row)

    return [OrderView(group) for group in grouped.values()]


def list_orders(
    db: Session,
    viewer: User,
    user_id: str | None = None,
    order_status: OrderStatus | None = None,
    order_type: OrderType | None = None,
    service_date: date | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[OrderView]:
    # Un employé ne voit que ses propres commandes.
    if not _is_manager(viewer):
        user_id = viewer.id

    rows = order_repository.list_rows(
        db,
        user_id=user_id,
        status=FROM_API_STATUS[order_status] if order_status is not None else None,
        received=(order_status is OrderStatus.RECEIVED) if order_status in _SERVED_STATUSES else None,
        refused=(order_status is OrderStatus.REFUSED) if order_status in _CANCELLED_STATUSES else None,
        category=ORDER_TYPE_CATEGORY[order_type] if order_type is not None else None,
        service_date=service_date,
    )

    return _group(rows)[skip : skip + limit]


def get_order(db: Session, order_id: str, viewer: User) -> OrderView:
    rows = order_repository.rows_by_ref(db, order_id)

    # La commande d'un autre employé est traitée comme inexistante.
    if not rows or (rows[0].employee_id != viewer.id and not _is_manager(viewer)):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Commande introuvable.",
        )

    return OrderView(rows)


def ensure_owner(order: OrderView, viewer: User) -> None:
    """Modifier ou annuler une commande reste l'affaire de son auteur,
    y compris pour un MEAL_MANAGER ou un ADMIN."""
    if order.user_id != viewer.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Seul l'auteur d'une commande peut la modifier ou l'annuler.",
        )


def _build_rows(
    db: Session,
    employee: User,
    order_type: OrderType,
    service_date: date,
    order_ref: str,
    items: list[OrderItemRequest],
    note: str | None,
) -> list[Consumption]:
    """Valide les produits d'une commande (existants, disponibles, de la ligne
    budgétaire du type de commande, sans doublon), vérifie que la commande tient
    dans les plafonds du mois, et crée une ligne par produit."""
    expected = ORDER_TYPE_CATEGORY[order_type]
    seen: set[str] = set()
    rows: list[Consumption] = []
    total = Decimal(0)

    for item in items:
        if item.product_id in seen:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Un même produit ne peut figurer qu'une fois dans une commande.",
            )

        seen.add(item.product_id)
        product = product_repository.get_by_id(db, item.product_id)

        if product is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Produit introuvable.",
            )

        if not product.is_available:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=f"Le produit « {product.name} » n'est pas disponible.",
            )

        if product.budget_category is not expected:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=(
                    f"Le produit « {product.name} » ne relève pas de la ligne "
                    f"{expected.value} d'une commande {order_type.value}."
                ),
            )

        total += product.price * item.quantity
        rows.append(
            Consumption(
                employee_id=employee.id,
                product_id=product.id,
                consumed_on=service_date,
                budget_category=product.budget_category,
                quantity=item.quantity,
                amount=None,
                status=ConsumptionStatus.ORDERED,
                note=note,
                recorded_by_id=employee.id,
                order_ref=order_ref,
            )
        )

    # Une commande qui ferait dépasser un plafond est refusée dès sa saisie.
    budget_service.ensure_within_limits(
        db,
        employee=employee,
        category=expected,
        amount=total,
        consumed_on=service_date,
        count_open_orders=True,
        exclude_order_ref=order_ref,
    )

    return rows


def create_order(db: Session, viewer: User, payload: OrderCreateRequest) -> OrderView:
    if viewer.employee_code is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Seul un employé enregistré (avec matricule) peut passer une commande.",
        )

    rows = _build_rows(
        db,
        viewer,
        payload.order_type,
        payload.service_date,
        str(uuid.uuid4()),
        payload.items,
        payload.note,
    )

    return OrderView(order_repository.add_all(db, rows))


def _ensure_status(order: OrderView, expected: OrderStatus, message: str) -> None:
    if order.status is not expected:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"{message} (statut actuel : {order.status.value}).",
        )


def update_order(db: Session, order: OrderView, payload: OrderUpdateRequest) -> OrderView:
    _ensure_status(
        order, OrderStatus.PENDING, "Seule une commande au statut PENDING peut être modifiée"
    )

    changes = payload.model_dump(exclude_unset=True)
    new_items = changes.pop("items", None)

    target_type = changes.get("order_type", order.order_type)
    target_date = changes.get("service_date", order.service_date)
    note = changes["note"] if "note" in changes else order.note

    if new_items is not None:
        requested = [OrderItemRequest(**item) for item in new_items]
    else:
        requested = [
            OrderItemRequest(product_id=row.product_id, quantity=row.quantity)
            for row in order.rows
        ]

    # Les lignes sont reconstruites : elles sont validées de nouveau (type,
    # disponibilité) et l'ancienne version, jamais servie, est supprimée.
    rows = _build_rows(db, order.user, target_type, target_date, order.id, requested, note)
    order_repository.delete_rows(db, order.rows)

    return OrderView(order_repository.add_all(db, rows))


def _ensure_transition(order: OrderView, target: OrderStatus) -> None:
    if not can_transition(order.status, target):
        allowed = ALLOWED_TRANSITIONS[order.status]

        detail = (
            f"Transition {order.status.value} → {target.value} interdite. "
            + (
                "Statut(s) possible(s) depuis " + order.status.value + " : "
                + ", ".join(sorted(item.value for item in allowed))
                + "."
                if allowed
                else f"Une commande {order.status.value} est définitive."
            )
        )

        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=detail)


def _transition(db: Session, order: OrderView, target: OrderStatus) -> OrderView:
    _ensure_transition(order, target)

    now = datetime.now(timezone.utc)

    for row in order.rows:
        row.status = FROM_API_STATUS[target]

        if target is OrderStatus.CONFIRMED:
            row.confirmed_at = now
        elif target is OrderStatus.CANCELLED:
            row.cancelled_at = now

    order_repository.save(db)

    return OrderView(order_repository.rows_by_ref(db, order.id))


def receive_order(db: Session, order: OrderView, actor: User) -> OrderView:
    """L'employé confirme avoir bien reçu sa commande distribuée. Le montant
    est déjà facturé depuis la distribution : seule la date de réception
    s'ajoute."""
    _ensure_transition(order, OrderStatus.RECEIVED)

    now = datetime.now(timezone.utc)

    for row in order.rows:
        row.received_at = now

    order_repository.save(db)

    audit_service.log(
        db,
        actor,
        "order.received",
        f"Commande de {order.user.first_name} {order.user.last_name} "
        f"confirmée reçue ({order.service_date})",
        entity_type="order",
        entity_id=order.id,
    )

    return OrderView(order_repository.rows_by_ref(db, order.id))


def confirm_order(db: Session, order: OrderView) -> OrderView:
    return _transition(db, order, OrderStatus.CONFIRMED)


def cancel_order(db: Session, order: OrderView) -> OrderView:
    return _transition(db, order, OrderStatus.CANCELLED)


def refuse_order(db: Session, order: OrderView, actor: User) -> OrderView:
    """Le gestionnaire refuse une commande en attente arrivée trop tard. Rien
    n'est facturé et le plafond de l'employé est libéré."""
    _ensure_transition(order, OrderStatus.REFUSED)

    now = datetime.now(timezone.utc)

    for row in order.rows:
        row.status = ConsumptionStatus.CANCELLED
        row.refused_at = now
        row.recorded_by_id = actor.id

    order_repository.save(db)

    audit_service.log(
        db,
        actor,
        "order.refused",
        f"Commande de {order.user.first_name} {order.user.last_name} "
        f"refusée : trop tard ({order.service_date})",
        entity_type="order",
        entity_id=order.id,
    )

    return OrderView(order_repository.rows_by_ref(db, order.id))


def complete_order(db: Session, order: OrderView, actor: User) -> OrderView:
    """Sert la commande : chaque ligne passe à « servie » et son montant est
    figé au prix actuel du produit. Si un plafond mensuel serait dépassé, rien
    n'est modifié et la commande reste confirmée."""
    _ensure_transition(order, OrderStatus.COMPLETED)

    employee = order.user

    if employee.employee_code is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Cette commande n'a pas d'employé (matricule) à qui imputer les consommations.",
        )

    totals: dict[BudgetCategory, Decimal] = defaultdict(Decimal)

    for row in order.rows:
        totals[row.product.budget_category] += row.product.price * row.quantity

    for category, amount in totals.items():
        budget_service.ensure_within_limits(
            db,
            employee=employee,
            category=category,
            amount=amount,
            consumed_on=order.service_date,
        )

    now = datetime.now(timezone.utc)

    for row in order.rows:
        row.status = ConsumptionStatus.SERVED
        row.served_at = now
        row.amount = row.product.price * row.quantity
        row.recorded_by_id = actor.id

    order_repository.save(db)

    audit_service.log(
        db,
        actor,
        "order.completed",
        f"Commande de {employee.first_name} {employee.last_name} servie : "
        f"{sum(row.quantity for row in order.rows)} repas, {sum(totals.values())} à déduire",
        entity_type="order",
        entity_id=order.id,
    )

    return OrderView(order_repository.rows_by_ref(db, order.id))
