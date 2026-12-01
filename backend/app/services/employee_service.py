from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from app.core.security import hash_fingerprint
from app.models.fingerprint import Fingerprint
from app.models.role import UserRole
from app.models.user import User
from app.repositories import department_repository, employee_repository
from app.schemas.employee import (
    EmployeeCreateRequest,
    EmployeeUpdateRequest,
    FingerprintEnrollRequest,
)
from app.services import audit_service


def _ensure_department_exists(db: Session, department_id: str | None) -> None:
    if department_id is None:
        return

    if department_repository.get_by_id(db, department_id) is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Département introuvable.",
        )


def list_employees(
    db: Session,
    search: str | None = None,
    is_active: bool | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[User]:
    return employee_repository.list_employees(
        db, search=search, is_active=is_active, skip=skip, limit=limit
    )


def get_employee(db: Session, employee_id: str) -> User:
    employee = employee_repository.get_by_id(db, employee_id)

    if employee is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Employé introuvable.",
        )

    return employee


def _ensure_code_is_free(
    db: Session, employee_code: str, current_employee_id: str | None = None
) -> None:
    existing = employee_repository.get_by_code(db, employee_code)

    if existing is not None and existing.id != current_employee_id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Le matricule « {employee_code} » est déjà utilisé.",
        )


def _ensure_email_is_free(
    db: Session, email: str, current_employee_id: str | None = None
) -> None:
    existing = employee_repository.get_by_email(db, email)

    if existing is not None and existing.id != current_employee_id:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"L'email « {email} » est déjà utilisé par un autre employé.",
        )


def create_employee(
    db: Session, payload: EmployeeCreateRequest, actor: User
) -> User:
    _ensure_code_is_free(db, payload.employee_code)
    _ensure_department_exists(db, payload.department_id)

    existing = employee_repository.get_by_email(db, payload.email) if payload.email else None

    if existing is not None and existing.employee_code is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"L'email « {payload.email} » est déjà utilisé par un autre employé.",
        )

    if existing is not None:
        # Un compte existe déjà avec cet e-mail : on y rattache la fiche employé.
        employee = existing
        employee.first_name = payload.first_name
        employee.last_name = payload.last_name
        employee.employee_code = payload.employee_code
        employee.department_id = payload.department_id
        employee.phone = payload.phone
        employee = employee_repository.save(db, employee)
    else:
        # Sans e-mail ni mot de passe : la personne mange avec son empreinte
        # sans avoir de compte pour se connecter.
        employee = User(
            first_name=payload.first_name,
            last_name=payload.last_name,
            employee_code=payload.employee_code,
            department_id=payload.department_id,
            phone=payload.phone,
            email=payload.email,
            password_hash=None,
            role=UserRole.EMPLOYEE,
        )

        employee = employee_repository.create(db, employee)

    audit_service.log(
        db,
        actor,
        "employee.created",
        f"Employé {employee.first_name} {employee.last_name} "
        f"({employee.employee_code}) créé",
        entity_type="employee",
        entity_id=str(employee.id),
    )

    return employee


def update_employee(
    db: Session, employee: User, payload: EmployeeUpdateRequest, actor: User
) -> User:
    changes = payload.model_dump(exclude_unset=True)

    if "employee_code" in changes:
        _ensure_code_is_free(db, changes["employee_code"], current_employee_id=employee.id)

    if changes.get("email"):
        _ensure_email_is_free(db, changes["email"], current_employee_id=employee.id)

    if "department_id" in changes:
        _ensure_department_exists(db, changes["department_id"])

    for field, value in changes.items():
        setattr(employee, field, value)

    employee = employee_repository.save(db, employee)

    if changes:
        audit_service.log(
            db,
            actor,
            "employee.updated",
            f"Employé {employee.first_name} {employee.last_name} modifié "
            f"({', '.join(changes.keys())})",
            entity_type="employee",
            entity_id=str(employee.id),
        )

    return employee


def set_employee_active(
    db: Session, employee: User, is_active: bool, actor: User
) -> User:
    employee.is_active = is_active

    employee = employee_repository.save(db, employee)

    audit_service.log(
        db,
        actor,
        "employee.status_changed",
        f"Employé {employee.first_name} {employee.last_name} "
        + ("réactivé" if is_active else "désactivé"),
        entity_type="employee",
        entity_id=str(employee.id),
    )

    return employee


def list_fingerprints(db: Session, employee: User) -> list[Fingerprint]:
    return employee_repository.list_fingerprints(db, employee.id)


def enroll_fingerprint(
    db: Session,
    employee: User,
    payload: FingerprintEnrollRequest,
    actor: User,
) -> Fingerprint:
    template_hash = hash_fingerprint(payload.fingerprint_code)

    existing = employee_repository.get_fingerprint_by_hash(db, template_hash)

    if existing is not None:
        owner = (
            "cet employé"
            if existing.employee_id == employee.id
            else f"l'employé #{existing.employee_id}"
        )

        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail=f"Cette empreinte est déjà enrôlée pour {owner}.",
        )

    fingerprint = Fingerprint(
        employee_id=employee.id,
        template_hash=template_hash,
        label=payload.label,
    )

    fingerprint = employee_repository.create_fingerprint(db, fingerprint)

    audit_service.log(
        db,
        actor,
        "employee.fingerprint_enrolled",
        f"Empreinte enrôlée pour {employee.first_name} {employee.last_name}"
        + (f" ({payload.label})" if payload.label else ""),
        entity_type="employee",
        entity_id=str(employee.id),
    )

    return fingerprint


def identify(db: Session, fingerprint_code: str) -> Fingerprint:
    """Étape « Identification » : empreinte lue → employé reconnu."""
    template_hash = hash_fingerprint(fingerprint_code)

    fingerprint = employee_repository.get_fingerprint_by_hash(db, template_hash)

    if fingerprint is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Empreinte non reconnue : aucun employé ne correspond.",
        )

    return fingerprint


def delete_fingerprint(
    db: Session, employee: User, fingerprint_id: str, actor: User
) -> None:
    fingerprint = employee_repository.get_fingerprint(db, fingerprint_id)

    if fingerprint is None or fingerprint.employee_id != employee.id:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Empreinte introuvable pour cet employé.",
        )

    employee_repository.delete_fingerprint(db, fingerprint)

    audit_service.log(
        db,
        actor,
        "employee.fingerprint_removed",
        f"Empreinte retirée pour {employee.first_name} {employee.last_name}",
        entity_type="employee",
        entity_id=str(employee.id),
    )
