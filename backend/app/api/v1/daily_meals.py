from datetime import date

from fastapi import APIRouter, Depends, Query, Response, status

from app.api.deps import (
    CurrentUser,
    DbSession,
    require_admin,
    require_meal_manager,
)
from app.models.meal_status import MealStatus
from app.schemas.daily_meal import (
    DailyMealCreateRequest,
    DailyMealResponse,
    DailyMealUpdateRequest,
)
from app.services import daily_meal_service


router = APIRouter(prefix="/daily-meals", tags=["Daily meals"])


# Déclaré avant /{meal_id} : sinon « today » serait pris pour un identifiant.
@router.get(
    "/today",
    response_model=DailyMealResponse,
    summary="Le repas du jour (tous les rôles connectés)",
)
def get_meal_of_the_day(
    db: DbSession,
    current_user: CurrentUser,
) -> DailyMealResponse:
    meal = daily_meal_service.get_meal_of_the_day(db, viewer=current_user)

    return DailyMealResponse.model_validate(meal)


@router.get(
    "",
    response_model=list[DailyMealResponse],
    summary="Lister les repas (tous les rôles connectés)",
)
def list_meals(
    db: DbSession,
    current_user: CurrentUser,
    status_filter: MealStatus | None = Query(
        default=None,
        alias="status",
        description=(
            "Filtre réservé au MEAL_MANAGER et à l'ADMIN : "
            "un EMPLOYEE ne voit que les repas publiés."
        ),
    ),
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
) -> list[DailyMealResponse]:
    meals = daily_meal_service.list_meals(
        db,
        viewer=current_user,
        meal_status=status_filter,
        date_from=date_from,
        date_to=date_to,
        skip=skip,
        limit=limit,
    )

    return [DailyMealResponse.model_validate(meal) for meal in meals]


@router.get(
    "/{meal_id}",
    response_model=DailyMealResponse,
    summary="Détail d'un repas (tous les rôles connectés)",
)
def get_meal(
    meal_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> DailyMealResponse:
    meal = daily_meal_service.get_meal(db, meal_id, viewer=current_user)

    return DailyMealResponse.model_validate(meal)


@router.post(
    "",
    response_model=DailyMealResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_meal_manager)],
    summary="Créer le repas d'une date (MEAL_MANAGER, ADMIN)",
)
def create_meal(
    payload: DailyMealCreateRequest, db: DbSession, current_user: CurrentUser
) -> DailyMealResponse:
    """Le repas est créé en brouillon (`DRAFT`) : les employés ne le voient
    pas tant qu'il n'est pas publié."""
    meal = daily_meal_service.create_meal(db, payload, actor=current_user)

    return DailyMealResponse.model_validate(meal)


@router.patch(
    "/{meal_id}",
    response_model=DailyMealResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Modifier un repas (MEAL_MANAGER, ADMIN)",
)
def update_meal(
    meal_id: str,
    payload: DailyMealUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> DailyMealResponse:
    meal = daily_meal_service.get_meal(db, meal_id, viewer=current_user)
    meal = daily_meal_service.update_meal(db, meal, payload, actor=current_user)

    return DailyMealResponse.model_validate(meal)


@router.post(
    "/{meal_id}/publish",
    response_model=DailyMealResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Publier un repas (MEAL_MANAGER, ADMIN)",
)
def publish_meal(
    meal_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> DailyMealResponse:
    """Rend le repas visible par les employés. Refusé si le repas est vide."""
    meal = daily_meal_service.get_meal(db, meal_id, viewer=current_user)
    meal = daily_meal_service.publish_meal(db, meal, actor=current_user)

    return DailyMealResponse.model_validate(meal)


@router.delete(
    "/{meal_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    dependencies=[Depends(require_admin)],
    summary="Supprimer un repas (ADMIN uniquement)",
)
def delete_meal(
    meal_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> Response:
    meal = daily_meal_service.get_meal(db, meal_id, viewer=current_user)

    daily_meal_service.delete_meal(db, meal, actor=current_user)

    return Response(status_code=status.HTTP_204_NO_CONTENT)
