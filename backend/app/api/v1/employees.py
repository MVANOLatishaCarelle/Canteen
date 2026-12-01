from fastapi import APIRouter, Depends, Query, Response, status

from app.api.deps import CurrentUser, DbSession, require_meal_manager
from app.schemas.employee import (
    EmployeeCreateRequest,
    EmployeeResponse,
    EmployeeStatusUpdateRequest,
    EmployeeUpdateRequest,
    FingerprintEnrollRequest,
    FingerprintResponse,
)
from app.services import employee_service


router = APIRouter(
    prefix="/employees",
    tags=["Employees & fingerprints"],
    dependencies=[Depends(require_meal_manager)],
)


@router.get(
    "",
    response_model=list[EmployeeResponse],
    summary="Lister les employés (MEAL_MANAGER, ADMIN)",
)
def list_employees(
    db: DbSession,
    search: str | None = Query(
        default=None, description="Nom, prénom, matricule, département ou email"
    ),
    is_active: bool | None = None,
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
) -> list[EmployeeResponse]:
    employees = employee_service.list_employees(
        db, search=search, is_active=is_active, skip=skip, limit=limit
    )

    return [EmployeeResponse.model_validate(employee) for employee in employees]


@router.post(
    "",
    response_model=EmployeeResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Enregistrer un employé (MEAL_MANAGER, ADMIN)",
)
def create_employee(
    payload: EmployeeCreateRequest, db: DbSession, current_user: CurrentUser
) -> EmployeeResponse:
    employee = employee_service.create_employee(db, payload, actor=current_user)

    return EmployeeResponse.model_validate(employee)


@router.get(
    "/{employee_id}",
    response_model=EmployeeResponse,
    summary="Détail d'un employé (MEAL_MANAGER, ADMIN)",
)
def get_employee(employee_id: str, db: DbSession) -> EmployeeResponse:
    employee = employee_service.get_employee(db, employee_id)

    return EmployeeResponse.model_validate(employee)


@router.patch(
    "/{employee_id}",
    response_model=EmployeeResponse,
    summary="Modifier un employé (MEAL_MANAGER, ADMIN)",
)
def update_employee(
    employee_id: str,
    payload: EmployeeUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> EmployeeResponse:
    employee = employee_service.get_employee(db, employee_id)
    employee = employee_service.update_employee(db, employee, payload, actor=current_user)

    return EmployeeResponse.model_validate(employee)


@router.patch(
    "/{employee_id}/status",
    response_model=EmployeeResponse,
    summary="Activer / désactiver un employé (MEAL_MANAGER, ADMIN)",
)
def update_employee_status(
    employee_id: str,
    payload: EmployeeStatusUpdateRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> EmployeeResponse:
    employee = employee_service.get_employee(db, employee_id)
    employee = employee_service.set_employee_active(
        db, employee, payload.is_active, actor=current_user
    )

    return EmployeeResponse.model_validate(employee)


@router.get(
    "/{employee_id}/fingerprints",
    response_model=list[FingerprintResponse],
    summary="Empreintes enrôlées d'un employé (MEAL_MANAGER, ADMIN)",
)
def list_fingerprints(employee_id: str, db: DbSession) -> list[FingerprintResponse]:
    employee = employee_service.get_employee(db, employee_id)
    fingerprints = employee_service.list_fingerprints(db, employee)

    return [FingerprintResponse.model_validate(item) for item in fingerprints]


@router.post(
    "/{employee_id}/fingerprints",
    response_model=FingerprintResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Enrôler une empreinte (MEAL_MANAGER, ADMIN)",
)
def enroll_fingerprint(
    employee_id: str,
    payload: FingerprintEnrollRequest,
    db: DbSession,
    current_user: CurrentUser,
) -> FingerprintResponse:
    """Le code du lecteur est haché en SHA-256 : ni la réponse ni la base
    ne contiennent la donnée biométrique."""
    employee = employee_service.get_employee(db, employee_id)
    fingerprint = employee_service.enroll_fingerprint(db, employee, payload, actor=current_user)

    return FingerprintResponse.model_validate(fingerprint)


@router.delete(
    "/{employee_id}/fingerprints/{fingerprint_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Retirer une empreinte (MEAL_MANAGER, ADMIN)",
)
def delete_fingerprint(
    employee_id: str,
    fingerprint_id: str,
    db: DbSession,
    current_user: CurrentUser,
) -> Response:
    employee = employee_service.get_employee(db, employee_id)

    employee_service.delete_fingerprint(db, employee, fingerprint_id, actor=current_user)

    return Response(status_code=status.HTTP_204_NO_CONTENT)
