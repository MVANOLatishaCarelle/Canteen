import uuid
from datetime import datetime

from sqlalchemy import DateTime, ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column, relationship
from sqlalchemy.sql import func

from app.core.database import Base
from app.models.user import User


class Fingerprint(Base):
    """Empreinte enrôlée d'un employé.

    `template_hash` est le SHA-256 du code renvoyé par le lecteur : la donnée
    biométrique elle-même ne transite ni ne se stocke en clair.
    """

    __tablename__ = "fingerprints"

    id: Mapped[str] = mapped_column(
        String(36),
        primary_key=True,
        default=lambda: str(uuid.uuid4()),
    )

    employee_id: Mapped[str] = mapped_column(
        String(36),
        ForeignKey("users.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )

    # Deux employés ne peuvent pas partager la même empreinte.
    template_hash: Mapped[str] = mapped_column(
        String(64),
        unique=True,
        nullable=False,
        index=True,
    )

    label: Mapped[str | None] = mapped_column(String(50), nullable=True)

    employee: Mapped[User] = relationship(lazy="selectin")

    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        server_default=func.now(),
        nullable=False,
    )

    def __repr__(self) -> str:
        return f"<Fingerprint employee={self.employee_id} label={self.label}>"
