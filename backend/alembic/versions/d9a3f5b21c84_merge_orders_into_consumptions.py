"""merge orders into consumptions

Revision ID: d9a3f5b21c84
Revises: c4e8a1d97b20
Create Date: 2026-11-04 09:00:00.000000

Fusionne les commandes dans les consommations : une seule classe porte le repas,
avec un statut (ORDERED, CONFIRMED, SERVED, CANCELLED), une quantité et un
numéro de commande (`order_ref`) partagé par les lignes commandées ensemble.

- les consommations existantes deviennent SERVED (quantité 1) ; celles qu'une
  commande clôturée avait générées gardent le numéro de cette commande ;
- les commandes PENDING, CONFIRMED et CANCELLED sont converties en une
  consommation par ligne ; les commandes COMPLETED ne le sont pas, car leurs
  consommations existent déjà ;
- les tables `orders` et `order_items` sont supprimées.

Cette migration n'est pas réversible.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'd9a3f5b21c84'
down_revision: Union[str, Sequence[str], None] = 'c4e8a1d97b20'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    # --- 1. nouvelles colonnes de consumptions -----------------------------------
    consumption_status = sa.Enum(
        'ORDERED', 'CONFIRMED', 'SERVED', 'CANCELLED', name='consumption_status'
    )
    consumption_status.create(op.get_bind(), checkfirst=True)

    op.add_column('consumptions', sa.Column(
        'status', sa.Enum('ORDERED', 'CONFIRMED', 'SERVED', 'CANCELLED',
                          name='consumption_status', create_type=False),
        server_default='SERVED', nullable=False))
    op.add_column('consumptions', sa.Column('quantity', sa.Integer(), server_default='1', nullable=False))
    op.add_column('consumptions', sa.Column('order_ref', sa.String(length=36), nullable=True))
    op.add_column('consumptions', sa.Column('confirmed_at', sa.DateTime(timezone=True), nullable=True))
    op.add_column('consumptions', sa.Column('served_at', sa.DateTime(timezone=True), nullable=True))
    op.add_column('consumptions', sa.Column('cancelled_at', sa.DateTime(timezone=True), nullable=True))
    op.add_column('consumptions', sa.Column(
        'updated_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False))
    op.alter_column('consumptions', 'amount', existing_type=sa.Numeric(precision=10, scale=2), nullable=True)

    # --- 2. consommations existantes : servies, rattachées à leur commande ------
    op.execute("UPDATE consumptions SET order_ref = order_id, served_at = created_at")
    op.drop_index(op.f('ix_consumptions_order_id'), table_name='consumptions')
    op.execute("ALTER TABLE consumptions DROP COLUMN order_id CASCADE")

    # --- 3. commandes non servies -> une consommation par ligne -----------------
    op.execute(
        "INSERT INTO consumptions (id, employee_id, product_id, daily_meal_id, consumed_on, "
        "budget_category, amount, note, recorded_by_id, fingerprint_id, created_at, status, "
        "quantity, order_ref, confirmed_at, served_at, cancelled_at, updated_at) "
        "SELECT gen_random_uuid()::text, o.user_id, i.product_id, NULL, o.service_date, "
        "p.budget_category, NULL, o.note, o.user_id, NULL, o.created_at, "
        "CASE o.status WHEN 'PENDING' THEN 'ORDERED' WHEN 'CONFIRMED' THEN 'CONFIRMED' "
        "ELSE 'CANCELLED' END::consumption_status, "
        "i.quantity, o.id, o.confirmed_at, NULL, o.cancelled_at, o.updated_at "
        "FROM orders o JOIN order_items i ON i.order_id = o.id "
        "JOIN products p ON p.id = i.product_id WHERE o.status <> 'COMPLETED'"
    )

    # --- 4. contraintes et index --------------------------------------------------
    op.create_check_constraint('ck_consumptions_quantity_positive', 'consumptions', 'quantity > 0')
    op.create_index(op.f('ix_consumptions_status'), 'consumptions', ['status'], unique=False)
    op.create_index(op.f('ix_consumptions_order_ref'), 'consumptions', ['order_ref'], unique=False)
    op.create_index(
        'uq_consumptions_active_order_item', 'consumptions',
        ['employee_id', 'consumed_on', 'product_id'], unique=True,
        postgresql_where=sa.text("status IN ('ORDERED', 'CONFIRMED')"),
    )

    # --- 5. fin des tables de commandes ------------------------------------------
    op.drop_table('order_items')
    op.drop_table('orders')
    op.execute("DROP TYPE IF EXISTS order_status")
    op.execute("DROP TYPE IF EXISTS order_type")


def downgrade() -> None:
    """Downgrade schema."""
    raise NotImplementedError(
        "Migration irréversible : les commandes sont fusionnées dans les "
        "consommations. Restaurez une sauvegarde."
    )
