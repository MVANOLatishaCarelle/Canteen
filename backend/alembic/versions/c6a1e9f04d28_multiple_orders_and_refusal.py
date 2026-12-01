"""multiple orders per day and order refusal

Revision ID: c6a1e9f04d28
Revises: b7d4e91a3c62
Create Date: 2026-12-01 13:30:00.000000

Un employé peut désormais passer plusieurs commandes le même jour : l'index qui
interdisait deux commandes en cours sur le même produit et la même date
disparaît.

Le gestionnaire peut refuser une commande en attente parce qu'elle arrive trop
tard : la consommation passe au statut « annulée » (elle ne compte donc nulle
part) et `refused_at` porte la date du refus. Son statut exposé devient
« Refusée ».

Aucune donnée existante ne change.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'c6a1e9f04d28'
down_revision: Union[str, Sequence[str], None] = 'b7d4e91a3c62'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.add_column(
        "consumptions",
        sa.Column("refused_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.drop_index("uq_consumptions_active_order_item", table_name="consumptions")


def downgrade() -> None:
    """Downgrade schema.

    Échoue si deux commandes en cours portent déjà sur le même produit le même
    jour : il faut alors les clore avant de revenir en arrière.
    """
    op.create_index(
        "uq_consumptions_active_order_item",
        "consumptions",
        ["employee_id", "consumed_on", "product_id"],
        unique=True,
        postgresql_where=sa.text("status IN ('ORDERED', 'CONFIRMED')"),
    )
    op.drop_column("consumptions", "refused_at")
