from datetime import date, datetime, time, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.audit_log import AuditLog


def create(db: Session, entry: AuditLog) -> AuditLog:
    db.add(entry)
    db.commit()
    db.refresh(entry)

    return entry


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
    stmt = select(AuditLog).order_by(AuditLog.created_at.desc())

    if actor_id is not None:
        stmt = stmt.where(AuditLog.actor_id == actor_id)

    if action is not None:
        stmt = stmt.where(AuditLog.action.ilike(f"{action}%"))

    if entity_type is not None:
        stmt = stmt.where(AuditLog.entity_type == entity_type)

    if search:
        pattern = f"%{search}%"
        stmt = stmt.where(
            AuditLog.description.ilike(pattern) | AuditLog.actor_label.ilike(pattern)
        )

    if date_from is not None:
        stmt = stmt.where(
            AuditLog.created_at >= datetime.combine(date_from, time.min, tzinfo=timezone.utc)
        )

    if date_to is not None:
        stmt = stmt.where(
            AuditLog.created_at <= datetime.combine(date_to, time.max, tzinfo=timezone.utc)
        )

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())
