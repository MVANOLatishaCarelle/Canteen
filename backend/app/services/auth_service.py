from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.core.security import (
    create_access_token,
    hash_password,
    verify_password,
)
from app.models.role import UserRole
from app.models.user import User
from app.repositories import user_repository
from app.services import audit_service


def register_user(
    db: Session,
    email: str,
    password: str,
    role: UserRole = UserRole.EMPLOYEE,
    actor: User | None = None,
) -> User:
    """`actor=None` signifie une inscription publique (auto-enregistrement) ;
    sinon un ADMIN crée le compte pour quelqu'un d'autre."""
    existing = user_repository.get_by_email(db, email)

    if existing is not None and existing.has_account:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Un compte existe déjà avec cet email.",
        )

    if existing is not None:
        # La personne existe déjà (fiche employé créée par le gestionnaire) mais
        # n'a pas encore de compte : on lui en ouvre un. Un administrateur peut
        # choisir son rôle ; une inscription publique garde le rôle actuel.
        if actor is not None:
            existing.role = role

        user = user_repository.activate_account(
            db, existing, password_hash=hash_password(password)
        )
        description = f"Compte activé pour {user.email}"
    else:
        user = user_repository.create(
            db,
            email=email,
            password_hash=hash_password(password),
            role=role,
        )
        description = f"Compte {user.email} créé ({user.role.value})" + (
            "" if actor is not None else " — inscription publique"
        )

    audit_service.log(
        db,
        actor,
        "user.created" if existing is None else "user.activated",
        description,
        entity_type="user",
        entity_id=user.id,
    )

    return user


def authenticate(db: Session, email: str, password: str) -> User:
    user = user_repository.get_by_email(db, email)

    # Message volontairement identique dans les deux cas : on n'indique pas
    # si c'est l'email ou le mot de passe qui est faux.
    if user is None or not user.has_account or not verify_password(
        password, user.password_hash
    ):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Email ou mot de passe incorrect.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    if not user.is_active:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Ce compte est désactivé.",
        )

    return user


def build_token(user: User) -> str:
    return create_access_token(user_id=user.id, role=user.role.value)
