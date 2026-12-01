from datetime import date

from fastapi import APIRouter, Depends, Query

from app.api.deps import DbSession, require_admin
from app.schemas.audit_log import AuditLogResponse
from app.services import audit_service


router = APIRouter(
    prefix="/audit-logs",
    tags=["Audit"],
    dependencies=[Depends(require_admin)],
)


@router.get(
    "",
    response_model=list[AuditLogResponse],
    summary="Historique des actions sur la console (ADMIN uniquement)",
)
def list_audit_logs(
    db: DbSession,
    actor_id: str | None = None,
    action: str | None = Query(
        default=None, description="Préfixe, ex. « employee » ou « product.price »"
    ),
    entity_type: str | None = None,
    search: str | None = Query(default=None, description="Recherche libre"),
    date_from: date | None = None,
    date_to: date | None = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
) -> list[AuditLogResponse]:
    logs = audit_service.list_logs(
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

    return [AuditLogResponse.model_validate(entry) for entry in logs]
