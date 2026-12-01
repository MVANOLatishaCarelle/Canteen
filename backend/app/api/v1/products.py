from fastapi import APIRouter, Depends, Query, Response, status

from app.api.deps import (
    CurrentUser,
    DbSession,
    require_admin,
    require_meal_manager,
)
from app.schemas.product import (
    ProductAvailabilityUpdateRequest,
    ProductCreateRequest,
    ProductResponse,
    ProductUpdateRequest,
)
from app.services import product_service


router = APIRouter(prefix="/products", tags=["Products"])


@router.get(
    "",
    response_model=list[ProductResponse],
    summary="Lister les produits (tous les rôles connectés)",
)
def list_products(
    db: DbSession,
    current_user: CurrentUser,
    category_id: str | None = None,
    is_available: bool | None = Query(
        default=None,
        description=(
            "Filtre réservé au MEAL_MANAGER et à l'ADMIN : "
            "un EMPLOYEE ne voit que les produits disponibles."
        ),
    ),
    search: str | None = Query(default=None, description="Recherche sur le nom"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
) -> list[ProductResponse]:
    products = product_service.list_products(
        db,
        viewer=current_user,
        category_id=category_id,
        is_available=is_available,
        search=search,
        skip=skip,
        limit=limit,
    )

    return [ProductResponse.model_validate(product) for product in products]


@router.get(
    "/{product_id}",
    response_model=ProductResponse,
    summary="Détail d'un produit (tous les rôles connectés)",
)
def get_product(
    product_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> ProductResponse:
    product = product_service.get_product(db, product_id, viewer=current_user)

    return ProductResponse.model_validate(product)


@router.post(
    "",
    response_model=ProductResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_admin)],
    summary="Créer un produit (ADMIN uniquement)",
)
def create_product(
    payload: ProductCreateRequest, db: DbSession, current_user: CurrentUser
) -> ProductResponse:
    product = product_service.create_product(db, payload, actor=current_user)

    return ProductResponse.model_validate(product)


@router.patch(
    "/{product_id}",
    response_model=ProductResponse,
    dependencies=[Depends(require_admin)],
    summary="Modifier un produit, dont son prix (ADMIN uniquement)",
)
def update_product(
    product_id: str,
    payload: ProductUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> ProductResponse:
    product = product_service.get_product(db, product_id, viewer=current_user)
    product = product_service.update_product(db, product, payload, actor=current_user)

    return ProductResponse.model_validate(product)


@router.patch(
    "/{product_id}/availability",
    response_model=ProductResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Activer / désactiver la disponibilité (MEAL_MANAGER, ADMIN)",
)
def update_availability(
    product_id: str,
    payload: ProductAvailabilityUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> ProductResponse:
    product = product_service.get_product(db, product_id, viewer=current_user)
    product = product_service.set_availability(
        db, product, payload.is_available, actor=current_user
    )

    return ProductResponse.model_validate(product)


@router.delete(
    "/{product_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    dependencies=[Depends(require_admin)],
    summary="Supprimer définitivement un produit (ADMIN uniquement)",
)
def delete_product(
    product_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> Response:
    product = product_service.get_product(db, product_id, viewer=current_user)

    product_service.delete_product(db, product, actor=current_user)

    return Response(status_code=status.HTTP_204_NO_CONTENT)
