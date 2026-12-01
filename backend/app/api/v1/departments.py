from fastapi import APIRouter, Depends, status

from app.api.deps import CurrentUser, DbSession, require_admin, require_meal_manager
from app.schemas.department import DepartmentCreateRequest, DepartmentResponse
from app.services import department_service


router = APIRouter(prefix="/departments", tags=["Departments"])


@router.get(
    "",
    response_model=list[DepartmentResponse],
    dependencies=[Depends(require_meal_manager)],
    summary="Lister les départements (MEAL_MANAGER, ADMIN)",
)
def list_departments(db: DbSession) -> list[DepartmentResponse]:
    departments = department_service.list_departments(db)

    return [DepartmentResponse.model_validate(item) for item in departments]


@router.post(
    "",
    response_model=DepartmentResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_admin)],
    summary="Créer un département (ADMIN uniquement)",
)
def create_department(
    payload: DepartmentCreateRequest, db: DbSession, current_user: CurrentUser
) -> DepartmentResponse:
    department = department_service.create_department(db, payload, actor=current_user)

    return DepartmentResponse.model_validate(department)
