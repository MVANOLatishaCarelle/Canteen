from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.models.department import Department
from app.models.user import User
from app.repositories import department_repository
from app.schemas.department import DepartmentCreateRequest
from app.services import audit_service


def list_departments(db: Session) -> list[Department]:
    return department_repository.list_departments(db)


def get_department(db: Session, department_id: str) -> Department:
    department = department_repository.get_by_id(db, department_id)

    if department is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Département introuvable.",
        )

    return department


def create_department(
    db: Session, payload: DepartmentCreateRequest, actor: User
) -> Department:
    existing = department_repository.get_by_name(db, payload.name)

    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Le département « {existing.name} » existe déjà.",
        )

    department = department_repository.create(db, Department(name=payload.name))

    audit_service.log(
        db,
        actor,
        "department.created",
        f"Département « {department.name} » créé",
        entity_type="department",
        entity_id=department.id,
    )

    return department
