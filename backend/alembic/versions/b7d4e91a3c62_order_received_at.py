"""order received_at

Revision ID: b7d4e91a3c62
Revises: f3c9a2d81b57
Create Date: 2026-11-23 16:30:00.000000

L'employé confirme qu'il a bien reçu sa commande une fois distribuée : la
consommation garde son statut « servie » (donc ses effets sur plafonds, dettes
et rapports), et `received_at` porte la date de cette confirmation. Une
commande distribuée dont `received_at` est vide reste « Distribuée » ; une fois
renseigné, son statut exposé devient « Reçue ».

Ajout seul d'une colonne facultative : aucune donnée existante ne change.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'b7d4e91a3c62'
down_revision: Union[str, Sequence[str], None] = 'f3c9a2d81b57'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.add_column(
        "consumptions",
        sa.Column("received_at", sa.DateTime(timezone=True), nullable=True),
    )


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_column("consumptions", "received_at")
