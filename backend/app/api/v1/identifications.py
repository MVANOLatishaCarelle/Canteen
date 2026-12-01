from fastapi import APIRouter, Depends

from app.api.deps import DbSession, require_meal_manager
from app.schemas.employee import (
    EmployeeResponse,
    IdentificationRequest,
    IdentificationResponse,
)
from app.services import employee_service


router = APIRouter(
    prefix="/identifications",
    tags=["Identification"],
    dependencies=[Depends(require_meal_manager)],
)


@router.post(
    "",
    response_model=IdentificationResponse,
    summary="Identifier un employé par son empreinte (MEAL_MANAGER, ADMIN)",
)
def identify(payload: IdentificationRequest, db: DbSession) -> IdentificationResponse:
    """Étape intermédiaire du comptoir : le lecteur envoie le code lu,
    l'API répond quel employé se présente."""
    fingerprint = employee_service.identify(db, payload.fingerprint_code)

    return IdentificationResponse(
        employee=EmployeeResponse.model_validate(fingerprint.employee),
        fingerprint_id=fingerprint.id,
    )
