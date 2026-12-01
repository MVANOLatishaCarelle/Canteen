from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.models.role import UserRole
from app.models.user import User


def get_by_id(db: Session, user_id: str) -> User | None:
    return db.get(User, user_id)


def get_by_email(db: Session, email: str) -> User | None:
    stmt = select(User).where(User.email == email)

    return db.execute(stmt).scalar_one_or_none()


def list_users(
    db: Session,
    role: UserRole | None = None,
    is_active: bool | None = None,
    search: str | None = None,
    skip: int = 0,
    limit: int = 50,
) -> list[User]:
    # Un « compte » est un utilisateur qui a un mot de passe (peut se connecter).
    stmt = (
        select(User)
        .where(User.password_hash.is_not(None))
        .order_by(User.created_at.desc())
    )

    if role is not None:
        stmt = stmt.where(User.role == role)

    if is_active is not None:
        stmt = stmt.where(User.is_active.is_(is_active))

    if search:
        stmt = stmt.where(User.email.ilike(f"%{search}%"))

    return list(db.execute(stmt.offset(skip).limit(limit)).scalars())


def count_by_role(db: Session) -> dict[UserRole, int]:
    stmt = select(User.role, func.count(User.id)).group_by(User.role)

    return dict(db.execute(stmt).all())


def count_active_admins(db: Session, exclude_user_id: str | None = None) -> int:
    stmt = select(func.count(User.id)).where(
        User.role == UserRole.ADMIN,
        User.is_active.is_(True),
    )

    if exclude_user_id is not None:
        stmt = stmt.where(User.id != exclude_user_id)

    return db.execute(stmt).scalar_one()


def create(
    db: Session,
    email: str,
    password_hash: str,
    role: UserRole,
) -> User:
    user = User(
        email=email,
        password_hash=password_hash,
        role=role,
    )

    db.add(user)
    db.commit()
    db.refresh(user)

    return user


def activate_account(db: Session, user: User, password_hash: str) -> User:
    user.password_hash = password_hash

    return save(db, user)


def save(db: Session, user: User) -> User:
    db.commit()
    db.refresh(user)

    return user


def set_active(db: Session, user: User, is_active: bool) -> User:
    user.is_active = is_active

    return save(db, user)
