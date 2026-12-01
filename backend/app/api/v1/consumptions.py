from datetime import date

from fastapi import APIRouter, Depends, Query, status

from app.api.deps import CurrentUser, DbSession, require_meal_manager
from app.models.budget_category import BudgetCategory
from app.schemas.consumption import (
    ConsumptionCreateRequest,
    ConsumptionResponse,
    LunchConsumptionCreateRequest,
)
from app.services import consumption_service


router = APIRouter(
    prefix="/consumptions",
    tags=["Consumptions"],
    dependencies=[Depends(require_meal_manager)],
)


@router.post(
    "",
    response_model=ConsumptionResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Enregistrer une consommation (MEAL_MANAGER, ADMIN)",
)
def record_consumption(
    payload: ConsumptionCreateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> ConsumptionResponse:
    """L'employé est désigné soit par `employee_id`, soit par le
    `fingerprint_code` lu au comptoir. `consumed_on` vaut le jour même par
    défaut, et `amount` le prix courant du produit."""
    consumption = consumption_service.record_consumption(
        db, payload, recorded_by=current_user
    )

    return ConsumptionResponse.model_validate(consumption)


@router.post(
    "/lunch",
    response_model=ConsumptionResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Enregistrer un déjeuner (MEAL_MANAGER, ADMIN)",
)
def record_lunch(
    payload: LunchConsumptionCreateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> ConsumptionResponse:
    """L'employé reçoit tout le menu du jour `consumed_on` (aujourd'hui par
    défaut) : une seule ligne, au prix unique du déjeuner. Refusé s'il n'y a
    pas de menu ce jour-là, si le prix du déjeuner n'est pas défini, ou si
    l'employé a déjà déjeuné."""
    consumption = consumption_service.record_lunch(db, payload, recorded_by=current_user)

    return ConsumptionResponse.model_validate(consumption)


@router.get(
    "",
    response_model=list[ConsumptionResponse],
    summary="Consulter le registre des consommations (MEAL_MANAGER, ADMIN)",
)
def list_consumptions(
    db: DbSession,
    employee_id: str | None = None,
    product_id: str | None = None,
    daily_meal_id: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=1000),
    budget_category: BudgetCategory | None = None,
) -> list[ConsumptionResponse]:
    consumptions = consumption_service.list_consumptions(
        db,
        employee_id=employee_id,
        product_id=product_id,
        daily_meal_id=daily_meal_id,
        date_from=date_from,
        date_to=date_to,
        skip=skip,
        limit=limit,
        budget_category=budget_category,
    )

    return [ConsumptionResponse.model_validate(item) for item in consumptions]


# Déclaré avant /{consumption_id} : sinon « summary » passerait pour un id.
@router.get(
    "/summary",
    summary="Total consommé sur un filtre (MEAL_MANAGER, ADMIN)",
)
def summarize(
    db: DbSession,
    employee_id: str | None = None,
    product_id: str | None = None,
    daily_meal_id: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
) -> dict:
    """Ce que le registre papier ne donnait qu'à la calculatrice :
    nombre de consommations et montant total."""
    return consumption_service.summarize(
        db,
        employee_id=employee_id,
        product_id=product_id,
        daily_meal_id=daily_meal_id,
        date_from=date_from,
        date_to=date_to,
    )


@router.get(
    "/{consumption_id}",
    response_model=ConsumptionResponse,
    summary="Détail d'une consommation (MEAL_MANAGER, ADMIN)",
)
def get_consumption(consumption_id: str, db: DbSession) -> ConsumptionResponse:
    consumption = consumption_service.get_consumption(db, consumption_id)

    return ConsumptionResponse.model_validate(consumption)
