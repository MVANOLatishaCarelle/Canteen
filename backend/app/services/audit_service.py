from datetime import date

from sqlalchemy.orm import Session

from app.models.audit_log import AuditLog
from app.models.user import User
from app.repositories import audit_log_repository


def log(
    db: Session,
    actor: User | None,
    action: str,
    description: str,
    entity_type: str | None = None,
    entity_id: str | None = None,
) -> AuditLog:
    """Enregistre une ligne d'audit. `actor=None` signifie une action système
    (ex. un job planifié) plutôt qu'un utilisateur authentifié."""
    entry = AuditLog(
        actor_id=actor.id if actor is not None else None,
        actor_label=actor.email if actor is not None else "Système",
        actor_role=actor.role.value if actor is not None else None,
        action=action,
        description=description,
        entity_type=entity_type,
        entity_id=entity_id,
    )

    return audit_log_repository.create(db, entry)


def list_logs(
    db: Session,
    actor_id: str | None = None,
    action: str | None = None,
    entity_type: str | None = None,
    search: str | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[AuditLog]:
    return audit_log_repository.list_logs(
        db,
        actor_id=actor_id,
        action=action,
        entity_type=entity_type,
        search=search,
        date_from=date_from,
        date_to=date_to,
        skip=skip,
        limit=limit,
    )
