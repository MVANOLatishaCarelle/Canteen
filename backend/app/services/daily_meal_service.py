from datetime import date, datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.daily_meal import DailyMeal
from app.models.meal_status import MealStatus
from app.models.product import Product
from app.models.role import UserRole
from app.models.user import User
from app.repositories import daily_meal_repository
from app.schemas.daily_meal import DailyMealCreateRequest, DailyMealUpdateRequest
from app.services import audit_service


# Rôles autorisés à voir les repas encore en brouillon.
MANAGER_ROLES = (UserRole.MEAL_MANAGER, UserRole.ADMIN)


def _can_see_drafts(viewer: User) -> bool:
    return viewer.role in MANAGER_ROLES


def _resolve_products(db: Session, product_ids: list[str]) -> list[Product]:
    """Charge les produits demandés et refuse tout identifiant inconnu."""
    unique_ids = list(dict.fromkeys(product_ids))
    products = daily_meal_repository.get_products_by_ids(db, unique_ids)

    found_ids = {product.id for product in products}
    missing = [pid for pid in unique_ids if pid not in found_ids]

    if missing:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Produit(s) introuvable(s) : {', '.join(missing)}",
        )

    return products


def _ensure_date_is_free(
    db: Session,
    service_date: date,
    current_meal_id: str | None = None,
) -> None:
    existing = daily_meal_repository.get_by_date(db, service_date)

    if existing is not None and existing.id != current_meal_id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Un repas est déjà enregistré pour le {service_date}.",
        )


def list_meals(
    db: Session,
    viewer: User,
    meal_status: MealStatus | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[DailyMeal]:
    # Un employé ne voit que les repas publiés.
    if not _can_see_drafts(viewer):
        meal_status = MealStatus.PUBLISHED

    return daily_meal_repository.list_meals(
        db,
        status=meal_status,
        date_from=date_from,
        date_to=date_to,
        skip=skip,
        limit=limit,
    )


def get_meal(db: Session, meal_id: str, viewer: User) -> DailyMeal:
    meal = daily_meal_repository.get_by_id(db, meal_id)

    if meal is None or (
        meal.status is not MealStatus.PUBLISHED and not _can_see_drafts(viewer)
    ):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Repas introuvable.",
        )

    return meal


def get_meal_of_the_day(db: Session, viewer: User) -> DailyMeal:
    today = date.today()
    meal = daily_meal_repository.get_by_date(db, today)

    if meal is None or (
        meal.status is not MealStatus.PUBLISHED and not _can_see_drafts(viewer)
    ):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Aucun repas publié pour aujourd'hui ({today}).",
        )

    return meal


def create_meal(db: Session, payload: DailyMealCreateRequest, actor: User) -> DailyMeal:
    _ensure_date_is_free(db, payload.service_date)

    meal = DailyMeal(
        service_date=payload.service_date,
        description=payload.description,
        products=_resolve_products(db, payload.product_ids),
    )

    meal = daily_meal_repository.create(db, meal)

    audit_service.log(
        db,
        actor,
        "meal.created",
        f"Repas du {meal.service_date} créé",
        entity_type="daily_meal",
        entity_id=meal.id,
    )

    return meal


def update_meal(
    db: Session,
    meal: DailyMeal,
    payload: DailyMealUpdateRequest,
    actor: User,
) -> DailyMeal:
    changes = payload.model_dump(exclude_unset=True)

    if "service_date" in changes:
        _ensure_date_is_free(db, changes["service_date"], current_meal_id=meal.id)
        meal.service_date = changes["service_date"]

    if "description" in changes:
        meal.description = changes["description"]

    if "product_ids" in changes:
        meal.products = _resolve_products(db, changes["product_ids"])

    meal = daily_meal_repository.save(db, meal)

    if changes:
        audit_service.log(
            db,
            actor,
            "meal.updated",
            f"Repas du {meal.service_date} modifié",
            entity_type="daily_meal",
            entity_id=meal.id,
        )

    return meal


def publish_meal(db: Session, meal: DailyMeal, actor: User) -> DailyMeal:
    if meal.status is MealStatus.PUBLISHED:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Ce repas est déjà publié.",
        )

    if not meal.products:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Impossible de publier un repas sans aucun produit.",
        )

    meal.status = MealStatus.PUBLISHED
    meal.published_at = datetime.now(timezone.utc)

    meal = daily_meal_repository.save(db, meal)

    audit_service.log(
        db,
        actor,
        "meal.published",
        f"Menu du {meal.service_date} publié",
        entity_type="daily_meal",
        entity_id=meal.id,
    )

    return meal


def delete_meal(db: Session, meal: DailyMeal, actor: User) -> None:
    service_date = meal.service_date
    meal_id = meal.id

    daily_meal_repository.delete(db, meal)

    audit_service.log(
        db,
        actor,
        "meal.deleted",
        f"Repas du {service_date} supprimé",
        entity_type="daily_meal",
        entity_id=meal_id,
    )
