from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.role import UserRole
from app.models.user import User
from app.repositories import user_repository
from app.schemas.auth import UserUpdateRequest
from app.services import audit_service


def get_user(db: Session, user_id: str) -> User:
    user = user_repository.get_by_id(db, user_id)

    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Utilisateur introuvable.",
        )

    return user


def list_users(
    db: Session,
    role: UserRole | None = None,
    is_active: bool | None = None,
    search: str | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[User]:
    return user_repository.list_users(
        db, role=role, is_active=is_active, search=search, skip=skip, limit=limit
    )


def role_counts(db: Session) -> dict[UserRole, int]:
    counts = user_repository.count_by_role(db)

    return {role: counts.get(role, 0) for role in UserRole}


def update_user(
    db: Session,
    user: User,
    payload: UserUpdateRequest,
    current_user: User,
) -> User:
    changes = payload.model_dump(exclude_unset=True)

    if "email" in changes and changes["email"] != user.email:
        existing = user_repository.get_by_email(db, changes["email"])

        if existing is not None and existing.id != user.id:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Un compte existe déjà avec cet email.",
            )

        user.email = changes["email"]

    if "role" in changes and changes["role"] != user.role:
        if user.id == current_user.id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Vous ne pouvez pas changer votre propre rôle.",
            )

        # Un ADMIN qu'on rétrograde ne doit pas être le dernier restant.
        if (
            user.role is UserRole.ADMIN
            and changes["role"] is not UserRole.ADMIN
            and user_repository.count_active_admins(db, exclude_user_id=user.id) == 0
        ):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Impossible de retirer le dernier administrateur actif.",
            )

        user.role = changes["role"]

    user = user_repository.save(db, user)

    if changes:
        audit_service.log(
            db,
            current_user,
            "user.updated",
            f"Compte {user.email} modifié ({', '.join(changes.keys())})",
            entity_type="user",
            entity_id=user.id,
        )

    return user


def set_active(db: Session, user: User, is_active: bool, current_user: User) -> User:
    if user.id == current_user.id and not is_active:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Vous ne pouvez pas désactiver votre propre compte.",
        )

    if (
        not is_active
        and user.role is UserRole.ADMIN
        and user_repository.count_active_admins(db, exclude_user_id=user.id) == 0
    ):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Impossible de désactiver le dernier administrateur actif.",
        )

    user = user_repository.set_active(db, user, is_active)

    audit_service.log(
        db,
        current_user,
        "user.status_changed",
        f"Compte {user.email} " + ("réactivé" if is_active else "désactivé"),
        entity_type="user",
        entity_id=user.id,
    )

    return user
