"""departments table

Revision ID: e5b7c2f04a19
Revises: d9a3f5b21c84
Create Date: 2026-11-20 18:30:00.000000

Le département devient une table à part (`departments`) au lieu d'un texte
libre sur l'utilisateur :

- chaque valeur distincte de `users.department` devient un département ;
- `users.department_id` pointe vers ce département ;
- la colonne texte `users.department` est supprimée.

La migration est réversible : le downgrade recopie le nom du département dans
la colonne texte.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'e5b7c2f04a19'
down_revision: Union[str, Sequence[str], None] = 'd9a3f5b21c84'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    op.create_table(
        "departments",
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("name", sa.String(length=100), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(op.f("ix_departments_name"), "departments", ["name"], unique=True)

    op.execute(
        """
        INSERT INTO departments (id, name)
        SELECT gen_random_uuid()::text, name
        FROM (
            SELECT DISTINCT btrim(department) AS name
            FROM users
            WHERE department IS NOT NULL AND btrim(department) <> ''
        ) AS existing
        """
    )

    op.add_column("users", sa.Column("department_id", sa.String(length=36), nullable=True))
    op.create_index(op.f("ix_users_department_id"), "users", ["department_id"], unique=False)
    op.create_foreign_key(
        "fk_users_department_id_departments",
        "users",
        "departments",
        ["department_id"],
        ["id"],
        ondelete="SET NULL",
    )

    op.execute(
        """
        UPDATE users
        SET department_id = departments.id
        FROM departments
        WHERE btrim(users.department) = departments.name
        """
    )

    op.drop_column("users", "department")


def downgrade() -> None:
    """Downgrade schema."""
    op.add_column("users", sa.Column("department", sa.String(length=100), nullable=True))

    op.execute(
        """
        UPDATE users
        SET department = departments.name
        FROM departments
        WHERE users.department_id = departments.id
        """
    )

    op.drop_constraint("fk_users_department_id_departments", "users", type_="foreignkey")
    op.drop_index(op.f("ix_users_department_id"), table_name="users")
    op.drop_column("users", "department_id")

    op.drop_index(op.f("ix_departments_name"), table_name="departments")
    op.drop_table("departments")
