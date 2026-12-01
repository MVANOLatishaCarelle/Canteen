"""create monthly budgets

Revision ID: 5d66013d95ef
Revises: 218ae9adb3e3
Create Date: 2026-08-28 19:20:56.974013

"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


# revision identifiers, used by Alembic.
revision: str = '5d66013d95ef'
down_revision: Union[str, Sequence[str], None] = '218ae9adb3e3'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    # Le type ENUM est partagé par products et consumptions : on le crée une
    # seule fois, puis on le réutilise sans le recréer (create_type=False).
    budget_category = postgresql.ENUM(
        "BREAKFAST", "LUNCH", "AVOCADO", name="budget_category"
    )
    budget_category.create(op.get_bind(), checkfirst=True)

    reused = postgresql.ENUM(
        "BREAKFAST", "LUNCH", "AVOCADO", name="budget_category", create_type=False
    )

    op.create_table('monthly_budgets',
    sa.Column('id', sa.String(length=36), nullable=False),
    sa.Column('employee_id', sa.Integer(), nullable=False),
    sa.Column('year', sa.Integer(), nullable=False),
    sa.Column('month', sa.Integer(), nullable=False),
    sa.Column('breakfast_limit', sa.Numeric(precision=12, scale=2), nullable=False),
    sa.Column('lunch_limit', sa.Numeric(precision=12, scale=2), nullable=False),
    sa.Column('avocado_limit', sa.Numeric(precision=12, scale=2), nullable=False),
    sa.Column('global_limit', sa.Numeric(precision=12, scale=2), nullable=True),
    sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
    sa.CheckConstraint('breakfast_limit >= 0 AND lunch_limit >= 0 AND avocado_limit >= 0', name='ck_monthly_budgets_limits_positive'),
    sa.CheckConstraint('month BETWEEN 1 AND 12', name='ck_monthly_budgets_month'),
    sa.ForeignKeyConstraint(['employee_id'], ['employees.id'], ondelete='CASCADE'),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('employee_id', 'year', 'month', name='uq_monthly_budgets_employee_period')
    )
    op.create_index(op.f('ix_monthly_budgets_employee_id'), 'monthly_budgets', ['employee_id'], unique=False)
    op.create_index(op.f('ix_monthly_budgets_month'), 'monthly_budgets', ['month'], unique=False)
    op.create_index(op.f('ix_monthly_budgets_year'), 'monthly_budgets', ['year'], unique=False)

    # products : imputation par défaut sur LUNCH, puis reprise des boissons,
    # snacks et desserts sur BREAKFAST.
    op.add_column('products', sa.Column('budget_category', reused, server_default='LUNCH', nullable=False))
    op.execute(
        "UPDATE products SET budget_category = 'BREAKFAST' "
        "WHERE category IN ('DRINK', 'SNACK', 'DESSERT')"
    )
    op.create_index(op.f('ix_products_budget_category'), 'products', ['budget_category'], unique=False)

    # consumptions : colonne ajoutée en nullable, reprise depuis le produit
    # consommé, puis passage en NOT NULL.
    op.add_column('consumptions', sa.Column('budget_category', reused, nullable=True))
    op.execute(
        "UPDATE consumptions c SET budget_category = p.budget_category "
        "FROM products p WHERE p.id = c.product_id"
    )
    op.alter_column('consumptions', 'budget_category', nullable=False)
    op.create_index(op.f('ix_consumptions_budget_category'), 'consumptions', ['budget_category'], unique=False)


def downgrade() -> None:
    """Downgrade schema."""
    op.drop_index(op.f('ix_products_budget_category'), table_name='products')
    op.drop_column('products', 'budget_category')
    op.drop_index(op.f('ix_consumptions_budget_category'), table_name='consumptions')
    op.drop_column('consumptions', 'budget_category')
    op.drop_index(op.f('ix_monthly_budgets_year'), table_name='monthly_budgets')
    op.drop_index(op.f('ix_monthly_budgets_month'), table_name='monthly_budgets')
    op.drop_index(op.f('ix_monthly_budgets_employee_id'), table_name='monthly_budgets')
    op.drop_table('monthly_budgets')
    sa.Enum(name='budget_category').drop(op.get_bind(), checkfirst=True)
