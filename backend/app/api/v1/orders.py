from datetime import date

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.api.deps import CurrentUser, DbSession, require_meal_manager
from app.models.order_status import OrderStatus
from app.models.order_type import OrderType
from app.schemas.order import (
    OrderCreateRequest,
    OrderResponse,
    OrderUpdateRequest,
)
from app.services import order_service


router = APIRouter(prefix="/orders", tags=["Orders"])


@router.post(
    "",
    response_model=OrderResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Créer sa commande avec ses lignes de produits (employés avec matricule)",
)
def create_order(
    payload: OrderCreateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    """La commande est créée au statut `PENDING`, au nom de l'utilisateur
    connecté."""
    order = order_service.create_order(db, viewer=current_user, payload=payload)

    return OrderResponse.model_validate(order)


@router.get(
    "",
    response_model=list[OrderResponse],
    summary="Consulter les commandes (un EMPLOYEE ne voit que les siennes)",
)
def list_orders(
    db: DbSession,
    current_user: CurrentUser,
    user_id: str | None = Query(
        default=None,
        description="Filtre réservé au MEAL_MANAGER et à l'ADMIN.",
    ),
    status_filter: OrderStatus | None = Query(default=None, alias="status"),
    order_type: OrderType | None = None,
    service_date: date | None = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
) -> list[OrderResponse]:
    orders = order_service.list_orders(
        db,
        viewer=current_user,
        user_id=user_id,
        order_status=status_filter,
        order_type=order_type,
        service_date=service_date,
        skip=skip,
        limit=limit,
    )

    return [OrderResponse.model_validate(order) for order in orders]


@router.get(
    "/{order_id}",
    response_model=OrderResponse,
    summary="Détail d'une commande (la sienne, ou toutes pour un manager)",
)
def get_order(
    order_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    order = order_service.get_order(db, order_id, viewer=current_user)

    return OrderResponse.model_validate(order)


@router.patch(
    "/{order_id}",
    response_model=OrderResponse,
    summary="Modifier sa commande (uniquement au statut PENDING)",
)
def update_order(
    order_id: str,
    payload: OrderUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    order = order_service.get_order(db, order_id, viewer=current_user)

    order_service.ensure_owner(order, current_user)

    order = order_service.update_order(db, order, payload)

    return OrderResponse.model_validate(order)


@router.post(
    "/{order_id}/cancel",
    response_model=OrderResponse,
    summary="Annuler sa commande (PENDING → CANCELLED)",
)
def cancel_order(
    order_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    """Une commande déjà CONFIRMED ne peut plus être annulée."""
    order = order_service.get_order(db, order_id, viewer=current_user)

    order_service.ensure_owner(order, current_user)

    order = order_service.cancel_order(db, order)

    return OrderResponse.model_validate(order)


@router.post(
    "/{order_id}/confirm",
    response_model=OrderResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Confirmer une commande — PENDING → CONFIRMED (MEAL_MANAGER, ADMIN)",
)
def confirm_order(
    order_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    order = order_service.get_order(db, order_id, viewer=current_user)
    order = order_service.confirm_order(db, order)

    return OrderResponse.model_validate(order)


@router.post(
    "/{order_id}/refuse",
    response_model=OrderResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Refuser une commande arrivée trop tard — PENDING → REFUSED (MEAL_MANAGER, ADMIN)",
)
def refuse_order(
    order_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    """Une commande déjà CONFIRMED ne peut plus être refusée."""
    order = order_service.get_order(db, order_id, viewer=current_user)

    order = order_service.refuse_order(db, order, current_user)

    return OrderResponse.model_validate(order)


@router.post(
    "/{order_id}/complete",
    response_model=OrderResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Clôturer une commande et générer ses consommations — CONFIRMED → COMPLETED (MEAL_MANAGER, ADMIN)",
)
def complete_order(
    order_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    """Chaque ligne de la commande devient une consommation par unité, au prix
    actuel du produit. Si un plafond mensuel serait dépassé, la clôture est
    refusée (409) et la commande reste CONFIRMED."""
    order = order_service.get_order(db, order_id, viewer=current_user)
    order = order_service.complete_order(db, order, actor=current_user)

    return OrderResponse.model_validate(order)


@router.post(
    "/{order_id}/receive",
    response_model=OrderResponse,
    summary="Confirmer avoir bien reçu sa commande (COMPLETED → RECEIVED)",
)
def receive_order(
    order_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> OrderResponse:
    """Réservé à l'employé qui a passé la commande, une fois qu'elle a été
    distribuée. Ne change pas le montant déjà facturé."""
    order = order_service.get_order(db, order_id, viewer=current_user)

    if order.user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Seul l'employé qui a commandé peut confirmer la réception.",
        )

    order = order_service.receive_order(db, order, actor=current_user)

    return OrderResponse.model_validate(order)
