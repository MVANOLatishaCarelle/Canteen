from fastapi import APIRouter, Depends, Response, status

from app.api.deps import CurrentUser, DbSession, require_admin
from app.schemas.product_category import (
    ProductCategoryCreateRequest,
    ProductCategoryResponse,
    ProductCategoryUpdateRequest,
)
from app.services import product_category_service


router = APIRouter(prefix="/product-categories", tags=["Product categories"])


@router.get(
    "",
    response_model=list[ProductCategoryResponse],
    summary="Lister les catégories de produits (tous les rôles connectés)",
)
def list_categories(
    db: DbSession, current_user: CurrentUser
) -> list[ProductCategoryResponse]:
    categories = product_category_service.list_categories(db)

    return [ProductCategoryResponse.model_validate(item) for item in categories]


@router.post(
    "",
    response_model=ProductCategoryResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_admin)],
    summary="Créer une catégorie (ADMIN uniquement)",
)
def create_category(
    payload: ProductCategoryCreateRequest, db: DbSession, current_user: CurrentUser
) -> ProductCategoryResponse:
    category = product_category_service.create_category(db, payload, actor=current_user)

    return ProductCategoryResponse.model_validate(category)


@router.patch(
    "/{category_id}",
    response_model=ProductCategoryResponse,
    dependencies=[Depends(require_admin)],
    summary="Renommer une catégorie (ADMIN uniquement)",
)
def update_category(
    category_id: str,
    payload: ProductCategoryUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> ProductCategoryResponse:
    category = product_category_service.get_category(db, category_id)
    category = product_category_service.update_category(
        db, category, payload, actor=current_user
    )

    return ProductCategoryResponse.model_validate(category)


@router.delete(
    "/{category_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    dependencies=[Depends(require_admin)],
    summary="Supprimer une catégorie vide (ADMIN uniquement)",
)
def delete_category(category_id: str, db: DbSession, current_user: CurrentUser) -> Response:
    category = product_category_service.get_category(db, category_id)

    product_category_service.delete_category(db, category, actor=current_user)

    return Response(status_code=status.HTTP_204_NO_CONTENT)
