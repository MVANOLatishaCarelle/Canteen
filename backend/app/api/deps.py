from typing import Annotated

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.security import decode_access_token
from app.models.role import UserRole
from app.models.user import User
from app.repositories import user_repository


bearer_scheme = HTTPBearer(
    auto_error=False,
    description=(
        "Coller l'access_token renvoyé par POST /api/v1/auth/login "
        "(sans le mot « Bearer »)."
    ),
)

DbSession = Annotated[Session, Depends(get_db)]


def get_current_user(
    db: DbSession,
    credentials: Annotated[
        HTTPAuthorizationCredentials | None,
        Depends(bearer_scheme),
    ],
) -> User:
    credentials_error = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Token invalide ou expiré.",
        headers={"WWW-Authenticate": "Bearer"},
    )

    if credentials is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token manquant : cliquez sur Authorize et collez l'access_token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    payload = decode_access_token(credentials.credentials)

    if payload is None:
        raise credentials_error

    user_id = payload.get("sub")

    if not user_id:
        raise credentials_error

    user = user_repository.get_by_id(db, user_id)

    if user is None:
        raise credentials_error

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Ce compte est désactivé.",
        )

    return user


CurrentUser = Annotated[User, Depends(get_current_user)]


def require_roles(*allowed_roles: UserRole):
    """Dépendance de route : n'autorise que les rôles listés.

    Exemple : dependencies=[Depends(require_roles(UserRole.ADMIN))]
    """

    def checker(current_user: CurrentUser) -> User:
        if current_user.role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=(
                    "Accès réservé aux rôles : "
                    + ", ".join(role.value for role in allowed_roles)
                ),
            )

        return current_user

    return checker


# Raccourcis pour les 3 rôles.
require_admin = require_roles(UserRole.ADMIN)
require_meal_manager = require_roles(UserRole.MEAL_MANAGER, UserRole.ADMIN)
require_employee = require_roles(
    UserRole.EMPLOYEE,
    UserRole.MEAL_MANAGER,
    UserRole.ADMIN,
)
