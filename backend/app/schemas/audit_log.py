from datetime import datetime

from pydantic import BaseModel, ConfigDict


class AuditLogResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    actor_label: str
    actor_role: str | None
    action: str
    description: str
    entity_type: str | None
    entity_id: str | None
    created_at: datetime
