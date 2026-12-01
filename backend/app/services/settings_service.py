from decimal import Decimal

from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.core.config import settings as app_config
from app.models.user import User
from app.repositories import settings_repository
from app.services import audit_service


def get_lunch_price(db: Session) -> Decimal | None:
    return settings_repository.get(db).lunch_price


def require_lunch_price(db: Session) -> Decimal:
    """Le prix du déjeuner, ou une erreur claire s'il n'a pas été défini."""
    price = get_lunch_price(db)

    if price is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=(
                "Le prix du déjeuner n'est pas encore défini : un admin doit le "
                "renseigner dans l'onglet Produits."
            ),
        )

    return price


def update_lunch_price(db: Session, price: Decimal, actor: User) -> Decimal:
    current = settings_repository.get(db)
    old_price = current.lunch_price

    current.lunch_price = price
    current = settings_repository.save(db, current)

    if old_price != current.lunch_price:
        audit_service.log(
            db,
            actor,
            "settings.lunch_price_updated",
            f"Prix du déjeuner modifié : "
            f"{old_price if old_price is not None else 'non défini'} → "
            f"{current.lunch_price} {app_config.currency}",
            entity_type="settings",
            entity_id="lunch_price",
        )

    return current.lunch_price
