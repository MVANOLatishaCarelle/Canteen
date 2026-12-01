"""merge employees into users, add order items and consumption order link

Revision ID: c4e8a1d97b20
Revises: a73de4368279
Create Date: 2026-11-02 09:00:00.000000

Fusionne la table `employees` dans `users` (une seule classe, différenciée par
le rôle), ajoute les lignes de commande (`order_items`) et le lien
`consumptions.order_id`.

Les employés existants deviennent des utilisateurs : si un compte porte déjà le
même e-mail, la fiche est rattachée à ce compte ; sinon un utilisateur sans
compte (sans mot de passe) est créé. Les clés étrangères `employee_id` de
`fingerprints`, `monthly_budgets` et `consumptions` pointent ensuite vers
`users.id`.

Cette migration n'est pas réversible : l'identifiant entier des employés est
perdu à la fusion.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'c4e8a1d97b20'
down_revision: Union[str, Sequence[str], None] = 'a73de4368279'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def _retarget(table: str, nullable_fk_name: str, ondelete: str, extra_unique: tuple | None = None) -> None:
    """Remplace `table.employee_id` (int -> employees.id) par une colonne
    string -> users.id, en conservant les liens grâce à employees.user_uuid."""
    op.add_column(table, sa.Column('employee_uid', sa.String(length=36), nullable=True))
    op.execute(
        f"UPDATE {table} t SET employee_uid = e.user_uuid "
        f"FROM employees e WHERE e.id = t.employee_id"
    )
    # Supprime aussi les index et contraintes qui portaient sur l'ancienne colonne.
    op.execute(f"ALTER TABLE {table} DROP COLUMN employee_id CASCADE")
    op.alter_column(table, 'employee_uid', new_column_name='employee_id', nullable=False)
    op.create_foreign_key(
        nullable_fk_name, table, 'users', ['employee_id'], ['id'], ondelete=ondelete
    )
    op.create_index(op.f(f'ix_{table}_employee_id'), table, ['employee_id'], unique=False)
    if extra_unique:
        op.create_unique_constraint(*extra_unique)


def upgrade() -> None:
    """Upgrade schema."""
    # --- 1. users : compte facultatif + fiche employé -------------------------
    op.alter_column('users', 'email', existing_type=sa.String(length=255), nullable=True)
    op.alter_column('users', 'password_hash', existing_type=sa.String(length=255), nullable=True)
    op.add_column('users', sa.Column('first_name', sa.String(length=100), nullable=True))
    op.add_column('users', sa.Column('last_name', sa.String(length=100), nullable=True))
    op.add_column('users', sa.Column('employee_code', sa.String(length=50), nullable=True))
    op.add_column('users', sa.Column('department', sa.String(length=100), nullable=True))
    op.add_column('users', sa.Column('phone', sa.String(length=30), nullable=True))
    op.create_index(op.f('ix_users_employee_code'), 'users', ['employee_code'], unique=True)

    # --- 2. employees -> users ---------------------------------------------------
    op.add_column('employees', sa.Column('user_uuid', sa.String(length=36), nullable=True))

    # 2a. rattacher la fiche à un compte existant de même e-mail
    op.execute(
        "UPDATE employees e SET user_uuid = u.id FROM users u "
        "WHERE e.email IS NOT NULL AND lower(u.email) = lower(e.email)"
    )
    op.execute(
        "UPDATE users u SET first_name = e.first_name, last_name = e.last_name, "
        "employee_code = e.employee_code, department = e.department, phone = e.phone "
        "FROM employees e WHERE e.user_uuid = u.id"
    )

    # 2b. créer un utilisateur sans compte pour chaque autre employé
    op.execute("UPDATE employees SET user_uuid = gen_random_uuid()::text WHERE user_uuid IS NULL")
    op.execute(
        "INSERT INTO users (id, email, password_hash, role, is_active, first_name, last_name, "
        "employee_code, department, phone) "
        "SELECT e.user_uuid, e.email, NULL, 'EMPLOYEE', e.is_active, e.first_name, e.last_name, "
        "e.employee_code, e.department, e.phone "
        "FROM employees e WHERE NOT EXISTS (SELECT 1 FROM users u WHERE u.id = e.user_uuid)"
    )

    # --- 3. clés étrangères vers users ------------------------------------------
    _retarget('fingerprints', 'fk_fingerprints_employee_id_users', 'CASCADE')
    _retarget(
        'monthly_budgets', 'fk_monthly_budgets_employee_id_users', 'CASCADE',
        ('uq_monthly_budgets_employee_period', 'monthly_budgets', ['employee_id', 'year', 'month']),
    )
    _retarget('consumptions', 'fk_consumptions_employee_id_users', 'RESTRICT')

    op.drop_table('employees')

    # --- 4. commandes avec lignes de produits -----------------------------------
    op.create_table(
        'order_items',
        sa.Column('id', sa.String(length=36), nullable=False),
        sa.Column('order_id', sa.String(length=36), nullable=False),
        sa.Column('product_id', sa.String(length=36), nullable=False),
        sa.Column('quantity', sa.Integer(), nullable=False),
        sa.CheckConstraint('quantity > 0', name='ck_order_items_quantity_positive'),
        sa.ForeignKeyConstraint(['order_id'], ['orders.id'], ondelete='CASCADE'),
        sa.ForeignKeyConstraint(['product_id'], ['products.id'], ondelete='RESTRICT'),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('order_id', 'product_id', name='uq_order_items_order_product'),
    )
    op.create_index(op.f('ix_order_items_order_id'), 'order_items', ['order_id'], unique=False)
    op.create_index(op.f('ix_order_items_product_id'), 'order_items', ['product_id'], unique=False)

    # La quantité est désormais portée par chaque ligne. Les commandes déjà
    # existantes n'ont pas de produit : elles restent sans ligne.
    op.execute("ALTER TABLE orders DROP CONSTRAINT IF EXISTS ck_orders_quantity_positive")
    op.drop_column('orders', 'quantity')

    # --- 5. lien consommation -> commande ---------------------------------------
    op.add_column('consumptions', sa.Column('order_id', sa.String(length=36), nullable=True))
    op.create_foreign_key(
        'fk_consumptions_order_id_orders', 'consumptions', 'orders', ['order_id'], ['id'],
        ondelete='SET NULL',
    )
    op.create_index(op.f('ix_consumptions_order_id'), 'consumptions', ['order_id'], unique=False)


def downgrade() -> None:
    """Downgrade schema."""
    raise NotImplementedError(
        "Migration irréversible : la fusion des employés dans les utilisateurs "
        "supprime l'identifiant entier des employés. Restaurez une sauvegarde."
    )
