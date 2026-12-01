from fastapi import APIRouter, Depends

from app.api.deps import CurrentUser, DbSession, require_admin
from app.core.config import settings as app_config
from app.schemas.settings import LunchPriceResponse, LunchPriceUpdateRequest
from app.services import settings_service


router = APIRouter(prefix="/settings", tags=["Settings"])


@router.get(
    "/lunch-price",
    response_model=LunchPriceResponse,
    summary="Prix unique du déjeuner (tous les rôles connectés)",
)
def get_lunch_price(db: DbSession, current_user: CurrentUser) -> LunchPriceResponse:
    """L'employé reçoit tout le menu du jour pour ce prix. `lunch_price` est
    vide tant que l'Admin ne l'a pas défini."""
    return LunchPriceResponse(
        lunch_price=settings_service.get_lunch_price(db),
        currency=app_config.currency,
    )


@router.put(
    "/lunch-price",
    response_model=LunchPriceResponse,
    dependencies=[Depends(require_admin)],
    summary="Définir le prix du déjeuner (ADMIN uniquement)",
)
def update_lunch_price(
    payload: LunchPriceUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> LunchPriceResponse:
    """Le nouveau prix s'applique aux déjeuners enregistrés ensuite : ceux déjà
    servis gardent le montant figé au service."""
    price = settings_service.update_lunch_price(db, payload.lunch_price, actor=current_user)

    return LunchPriceResponse(lunch_price=price, currency=app_config.currency)
