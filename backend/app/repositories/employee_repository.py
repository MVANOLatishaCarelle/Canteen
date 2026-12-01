from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.models.department import Department
from app.models.user import User
from app.models.fingerprint import Fingerprint


def get_by_id(db: Session, employee_id: str) -> User | None:
    """Un employé est un utilisateur porteur d'un matricule."""
    user = db.get(User, employee_id)

    if user is None or user.employee_code is None:
        return None

    return user


def get_by_code(db: Session, employee_code: str) -> User | None:
    stmt = select(User).where(User.employee_code == employee_code)

    return db.execute(stmt).scalar_one_or_none()


def get_by_email(db: Session, email: str) -> User | None:
    stmt = select(User).where(User.email == email)

    return db.execute(stmt).scalar_one_or_none()


def list_employees(
    db: Session,
    search: str | None = None,
    is_active: bool | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[User]:
    stmt = (
        select(User)
        .where(User.employee_code.is_not(None))
        .order_by(User.last_name, User.first_name)
    )

    if search:
        pattern = f"%{search}%"
        department_matches = (
            select(Department.id).where(Department.name.ilike(pattern)).scalar_subquery()
        )
        stmt = stmt.where(
            or_(
                User.first_name.ilike(pattern),
                User.last_name.ilike(pattern),
                User.employee_code.ilike(pattern),
                User.department_id.in_(department_matches),
                User.email.ilike(pattern),
            )
        )

    if is_active is not None:
        stmt = stmt.where(User.is_active.is_(is_active))

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())


def create(db: Session, employee: User) -> User:
    db.add(employee)
    db.commit()
    db.refresh(employee)

    return employee


def save(db: Session, employee: User) -> User:
    db.commit()
    db.refresh(employee)

    return employee


def list_fingerprints(db: Session, employee_id: str) -> list[Fingerprint]:
    stmt = (
        select(Fingerprint)
        .where(Fingerprint.employee_id == employee_id)
        .order_by(Fingerprint.created_at)
    )

    return list(db.execute(stmt).scalars())


def get_fingerprint(db: Session, fingerprint_id: str) -> Fingerprint | None:
    return db.get(Fingerprint, fingerprint_id)


def get_fingerprint_by_hash(db: Session, template_hash: str) -> Fingerprint | None:
    stmt = select(Fingerprint).where(Fingerprint.template_hash == template_hash)

    return db.execute(stmt).scalar_one_or_none()


def create_fingerprint(db: Session, fingerprint: Fingerprint) -> Fingerprint:
    db.add(fingerprint)
    db.commit()
    db.refresh(fingerprint)

    return fingerprint


def delete_fingerprint(db: Session, fingerprint: Fingerprint) -> None:
    db.delete(fingerprint)
    db.commit()
