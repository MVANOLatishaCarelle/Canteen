from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.budget_category import BudgetCategory
from app.models.product import Product
from app.models.role import UserRole
from app.models.user import User
from app.repositories import order_repository, product_repository
from app.schemas.product import (
    LUNCH_PRODUCT_HAS_NO_PRICE,
    PRICE_REQUIRED,
    ProductCreateRequest,
    ProductUpdateRequest,
)
from app.services import audit_service, product_category_service


# Rôles autorisés à voir les produits indisponibles (le catalogue complet).
MANAGER_ROLES = (UserRole.MEAL_MANAGER, UserRole.ADMIN)


def _ensure_name_is_free(
    db: Session,
    name: str,
    current_product_id: str | None = None,
) -> None:
    existing = product_repository.get_by_name(db, name)

    if existing is not None and existing.id != current_product_id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Un produit nommé « {name} » existe déjà.",
        )


def _price_label(product: Product) -> str:
    if product.price is None:
        return "inclus au déjeuner"

    return str(product.price)


def _resolve_price(db: Session, product: Product, changes: dict) -> None:
    """Applique la règle du prix au produit modifié : un produit du déjeuner
    n'a pas de prix (le déjeuner a un prix unique), les autres en ont un."""
    budget_category = changes.get("budget_category", product.budget_category)

    if budget_category is BudgetCategory.LUNCH:
        if changes.get("price") is not None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=LUNCH_PRODUCT_HAS_NO_PRICE,
            )

        # Une commande en cours sera servie au prix du produit : il ne peut
        # pas le perdre d'ici là.
        if product.budget_category is not BudgetCategory.LUNCH and (
            order_repository.has_pending_rows_for_product(db, product.id)
        ):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=(
                    f"« {product.name} » figure dans des commandes en cours : "
                    "servez-les ou annulez-les avant de le passer au déjeuner."
                ),
            )

        if product.price is not None:
            changes["price"] = None

        return

    price = changes["price"] if "price" in changes else product.price

    if price is None:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=PRICE_REQUIRED,
        )


def list_products(
    db: Session,
    viewer: User,
    category_id: str | None = None,
    is_available: bool | None = None,
    search: str | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[Product]:
    # Un employé ne voit que ce qu'il peut réellement consommer.
    if viewer.role not in MANAGER_ROLES:
        is_available = True

    return product_repository.list_products(
        db,
        category_id=category_id,
        is_available=is_available,
        search=search,
        skip=skip,
        limit=limit,
    )


def get_product(db: Session, product_id: str, viewer: User) -> Product:
    product = product_repository.get_by_id(db, product_id)

    # Pour un employé, un produit indisponible est traité comme inexistant :
    # on n'expose pas le catalogue caché via l'URL.
    if product is None or (
        not product.is_available and viewer.role not in MANAGER_ROLES
    ):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Produit introuvable.",
        )

    return product


def create_product(db: Session, payload: ProductCreateRequest, actor: User) -> Product:
    _ensure_name_is_free(db, payload.name)
    product_category_service.get_category(db, payload.category_id)

    product = Product(
        name=payload.name,
        description=payload.description,
        category_id=payload.category_id,
        budget_category=payload.budget_category,
        price=payload.price,
        is_available=payload.is_available,
    )

    product = product_repository.create(db, product)

    audit_service.log(
        db,
        actor,
        "product.created",
        f"Produit « {product.name} » créé ({product.category.name}), prix : {_price_label(product)}",
        entity_type="product",
        entity_id=product.id,
    )

    return product


def update_product(
    db: Session,
    product: Product,
    payload: ProductUpdateRequest,
    actor: User,
) -> Product:
    changes = payload.model_dump(exclude_unset=True)

    if "name" in changes:
        _ensure_name_is_free(db, changes["name"], current_product_id=product.id)

    if "category_id" in changes:
        product_category_service.get_category(db, changes["category_id"])

    _resolve_price(db, product, changes)

    old_price_label = _price_label(product)
    old_price = product.price

    for field, value in changes.items():
        setattr(product, field, value)

    product = product_repository.save(db, product)

    if "price" in changes and old_price != product.price:
        audit_service.log(
            db,
            actor,
            "product.price_updated",
            f"Prix « {product.name} » modifié : {old_price_label} → {_price_label(product)}",
            entity_type="product",
            entity_id=product.id,
        )

    other_changes = [field for field in changes if field != "price"]

    if other_changes:
        audit_service.log(
            db,
            actor,
            "product.updated",
            f"Produit « {product.name} » modifié ({', '.join(other_changes)})",
            entity_type="product",
            entity_id=product.id,
        )

    return product


def set_availability(db: Session, product: Product, is_available: bool, actor: User) -> Product:
    product.is_available = is_available

    product = product_repository.save(db, product)

    audit_service.log(
        db,
        actor,
        "product.availability_changed",
        f"Produit « {product.name} » marqué "
        + ("disponible" if is_available else "indisponible"),
        entity_type="product",
        entity_id=product.id,
    )

    return product


def delete_product(db: Session, product: Product, actor: User) -> None:
    name = product.name
    product_id = product.id

    product_repository.delete(db, product)

    audit_service.log(
        db,
        actor,
        "product.deleted",
        f"Produit « {name} » supprimé",
        entity_type="product",
        entity_id=product_id,
    )
