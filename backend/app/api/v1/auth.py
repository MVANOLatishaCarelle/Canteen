from fastapi import APIRouter, status

from app.api.deps import CurrentUser, DbSession
from app.schemas.auth import (
    LoginRequest,
    RegisterRequest,
    TokenResponse,
    UserResponse,
)
from app.services import auth_service


router = APIRouter(prefix="/auth", tags=["Auth"])


@router.post(
    "/register",
    response_model=UserResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Créer un compte (rôle EMPLOYEE)",
)
def register(payload: RegisterRequest, db: DbSession) -> UserResponse:
    """Inscription publique. Le rôle est toujours EMPLOYEE.

    Seul un ADMIN peut créer un MEAL_MANAGER ou un ADMIN
    (voir POST /api/v1/users).
    """
    user = auth_service.register_user(
        db,
        email=payload.email,
        password=payload.password,
    )

    return UserResponse.model_validate(user)


@router.post(
    "/login",
    response_model=TokenResponse,
    summary="Connexion (JSON) et récupération du token",
)
def login(payload: LoginRequest, db: DbSession) -> TokenResponse:
    user = auth_service.authenticate(db, payload.email, payload.password)

    return TokenResponse(
        access_token=auth_service.build_token(user),
        user=UserResponse.model_validate(user),
    )


@router.get(
    "/me",
    response_model=UserResponse,
    summary="Profil de l'utilisateur connecté",
)
def me(current_user: CurrentUser) -> UserResponse:
    return UserResponse.model_validate(current_user)
