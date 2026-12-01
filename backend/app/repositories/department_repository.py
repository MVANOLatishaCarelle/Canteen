from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.department import Department


def get_by_id(db: Session, department_id: str) -> Department | None:
    return db.get(Department, department_id)


def get_by_name(db: Session, name: str) -> Department | None:
    """Recherche insensible à la casse : « rh » et « RH » sont le même département."""
    stmt = select(Department).where(func.lower(Department.name) == name.lower())

    return db.execute(stmt).scalar_one_or_none()


def list_departments(db: Session) -> list[Department]:
    stmt = select(Department).order_by(Department.name)

    return list(db.execute(stmt).scalars())


def create(db: Session, department: Department) -> Department:
    db.add(department)
    db.commit()
    db.refresh(department)

    return department
