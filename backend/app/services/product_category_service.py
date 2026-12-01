from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.product_category import ProductCategory
from app.models.user import User
from app.repositories import product_category_repository
from app.schemas.product_category import (
    ProductCategoryCreateRequest,
    ProductCategoryUpdateRequest,
)
from app.services import audit_service


def _ensure_name_is_free(
    db: Session,
    name: str,
    current_category_id: str | None = None,
) -> None:
    existing = product_category_repository.get_by_name(db, name)

    if existing is not None and existing.id != current_category_id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Une catégorie nommée « {name} » existe déjà.",
        )


def list_categories(db: Session) -> list[ProductCategory]:
    return product_category_repository.list_categories(db)


def get_category(db: Session, category_id: str) -> ProductCategory:
    category = product_category_repository.get_by_id(db, category_id)

    if category is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Catégorie introuvable.",
        )

    return category


def create_category(
    db: Session, payload: ProductCategoryCreateRequest, actor: User
) -> ProductCategory:
    _ensure_name_is_free(db, payload.name)

    category = ProductCategory(name=payload.name)
    category = product_category_repository.create(db, category)

    audit_service.log(
        db,
        actor,
        "category.created",
        f"Catégorie « {category.name} » créée",
        entity_type="product_category",
        entity_id=category.id,
    )

    return category


def update_category(
    db: Session,
    category: ProductCategory,
    payload: ProductCategoryUpdateRequest,
    actor: User,
) -> ProductCategory:
    _ensure_name_is_free(db, payload.name, current_category_id=category.id)

    old_name = category.name
    category.name = payload.name

    category = product_category_repository.save(db, category)

    if old_name != category.name:
        audit_service.log(
            db,
            actor,
            "category.renamed",
            f"Catégorie « {old_name} » renommée en « {category.name} »",
            entity_type="product_category",
            entity_id=category.id,
        )

    return category


def delete_category(db: Session, category: ProductCategory, actor: User) -> None:
    product_count = product_category_repository.count_products(db, category.id)

    if product_count > 0:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                f"Impossible de supprimer « {category.name} » : "
                f"{product_count} produit(s) y sont rattachés."
            ),
        )

    product_category_repository.delete(db, category)

    audit_service.log(
        db,
        actor,
        "category.deleted",
        f"Catégorie « {category.name} » supprimée",
        entity_type="product_category",
        entity_id=category.id,
    )
