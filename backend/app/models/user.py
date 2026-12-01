import uuid
from datetime import datetime

from sqlalchemy import Boolean, DateTime, Enum, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base
from app.models.department import Department
from app.models.role import UserRole


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(
        String(36),
        primary_key=True,
        default=lambda: str(uuid.uuid4()),
    )

    # Un utilisateur sans compte (email et mot de passe vides) est une personne
    # du réfectoire qui mange avec son empreinte sans se connecter à l'application.
    email: Mapped[str | None] = mapped_column(
        String(255),
        unique=True,
        nullable=True,
        index=True,
    )

    password_hash: Mapped[str | None] = mapped_column(String(255), nullable=True)

    # Fiche « employé du réfectoire » : renseignée pour les personnes qui mangent.
    first_name: Mapped[str | None] = mapped_column(String(100), nullable=True)
    last_name: Mapped[str | None] = mapped_column(String(100), nullable=True)
    employee_code: Mapped[str | None] = mapped_column(
        String(50),
        unique=True,
        nullable=True,
        index=True,
    )
    department_id: Mapped[str | None] = mapped_column(
        String(36),
        ForeignKey("departments.id", ondelete="SET NULL"),
        nullable=True,
        index=True,
    )
    # « selectin » charge les départements par une requête à part : une jointure
    # automatique casserait les requêtes qui groupent par utilisateur (rapports).
    department: Mapped[Department | None] = relationship(lazy="selectin")
    phone: Mapped[str | None] = mapped_column(String(30), nullable=True)

    role: Mapped[UserRole] = mapped_column(
        Enum(UserRole, name="user_role"),
        nullable=False,
        default=UserRole.EMPLOYEE,
        server_default=UserRole.EMPLOYEE.value,
    )

    is_active: Mapped[bool] = mapped_column(
        Boolean,
        nullable=False,
        default=True,
        server_default="true",
    )

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False,
    )

    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        onupdate=func.now(),
        nullable=False,
    )

    @property
    def has_account(self) -> bool:
        """Vrai si la personne peut se connecter à l'application."""
        return self.password_hash is not None

    @property
    def full_name(self) -> str:
        parts = [part for part in (self.first_name, self.last_name) if part]

        return " ".join(parts) or (self.email or "")

    def __repr__(self) -> str:
        return f"<User {self.email or self.employee_code} ({self.role.value})>"
