from fastapi import APIRouter, Depends, Query, status

from app.api.deps import CurrentUser, DbSession, require_admin, require_meal_manager
from app.models.role import UserRole
from app.schemas.auth import (
    UserCreateRequest,
    UserResponse,
    UserStatusUpdateRequest,
    UserUpdateRequest,
)
from app.services import auth_service, user_service


router = APIRouter(prefix="/users", tags=["Users"])


@router.get(
    "",
    response_model=list[UserResponse],
    dependencies=[Depends(require_meal_manager)],
    summary="Lister les comptes (ADMIN, MEAL_MANAGER)",
)
def list_users(
    db: DbSession,
    role: UserRole | None = None,
    is_active: bool | None = None,
    search: str | None = Query(default=None, description="Recherche sur l'email"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
) -> list[UserResponse]:
    users = user_service.list_users(
        db,
        role=role,
        is_active=is_active,
        search=search,
        skip=skip,
        limit=limit,
    )

    return [UserResponse.model_validate(user) for user in users]


@router.post(
    "",
    response_model=UserResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_admin)],
    summary="Créer un compte avec un rôle choisi (ADMIN)",
)
def create_user(
    payload: UserCreateRequest, db: DbSession, current_user: CurrentUser
) -> UserResponse:
    user = auth_service.register_user(
        db,
        email=payload.email,
        password=payload.password,
        role=payload.role,
        actor=current_user,
    )

    return UserResponse.model_validate(user)


@router.get(
    "/{user_id}",
    response_model=UserResponse,
    dependencies=[Depends(require_meal_manager)],
    summary="Détail d'un compte (ADMIN, MEAL_MANAGER)",
)
def get_user(user_id: str, db: DbSession) -> UserResponse:
    user = user_service.get_user(db, user_id)

    return UserResponse.model_validate(user)


@router.patch(
    "/{user_id}",
    response_model=UserResponse,
    dependencies=[Depends(require_admin)],
    summary="Modifier un compte — email et/ou rôle (ADMIN)",
)
def update_user(
    user_id: str,
    payload: UserUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> UserResponse:
    user = user_service.get_user(db, user_id)
    user = user_service.update_user(db, user, payload, current_user=current_user)

    return UserResponse.model_validate(user)


@router.patch(
    "/{user_id}/status",
    response_model=UserResponse,
    dependencies=[Depends(require_admin)],
    summary="Activer / désactiver un compte (ADMIN)",
)
def update_status(
    user_id: str,
    payload: UserStatusUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> UserResponse:
    user = user_service.get_user(db, user_id)
    user = user_service.set_active(
        db, user, payload.is_active, current_user=current_user
    )

    return UserResponse.model_validate(user)
