"""product categories table and employee fields

Revision ID: 16ce1fdc753d
Revises: 5d66013d95ef
Create Date: 2026-09-14 18:59:41.390434

"""
import uuid
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql


# revision identifiers, used by Alembic.
revision: str = '16ce1fdc753d'
down_revision: Union[str, Sequence[str], None] = '5d66013d95ef'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


# La catégorie produit devient une table gérée par l'Admin au lieu d'un enum
# figé : ce mapping ne sert qu'à répartir les produits existants au moment
# de la migration.
CATEGORY_NAME_BY_ENUM_VALUE = {
    "MAIN_COURSE": "Plat principal",
    "SIDE_DISH": "Accompagnement",
    "DESSERT": "Dessert",
    "DRINK": "Boisson",
    "SNACK": "Collation",
}


def upgrade() -> None:
    """Upgrade schema."""
    bind = op.get_bind()

    op.create_table(
        "product_categories",
        sa.Column("id", sa.String(length=36), nullable=False),
        sa.Column("name", sa.String(length=100), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_product_categories_name"), "product_categories", ["name"], unique=True
    )

    category_table = sa.table(
        "product_categories",
        sa.column("id", sa.String),
        sa.column("name", sa.String),
    )

    category_ids: dict[str, str] = {}

    for enum_value, name in CATEGORY_NAME_BY_ENUM_VALUE.items():
        category_id = str(uuid.uuid4())
        category_ids[enum_value] = category_id
        bind.execute(category_table.insert().values(id=category_id, name=name))

    op.add_column(
        "products", sa.Column("category_id", sa.String(length=36), nullable=True)
    )

    # `category` reste un enum Postgres à ce stade : on le compare en texte
    # via un cast explicite plutôt que de le redéclarer avec son vrai type.
    products_table = sa.table(
        "products",
        sa.column("category", sa.Text),
        sa.column("category_id", sa.String),
    )

    for enum_value, category_id in category_ids.items():
        bind.execute(
            products_table.update()
            .where(sa.cast(products_table.c.category, sa.Text) == enum_value)
            .values(category_id=category_id)
        )

    op.alter_column("products", "category_id", nullable=False)
    op.create_index(
        op.f("ix_products_category_id"), "products", ["category_id"], unique=False
    )
    op.create_foreign_key(
        "fk_products_category_id_product_categories",
        "products",
        "product_categories",
        ["category_id"],
        ["id"],
        ondelete="RESTRICT",
    )

    op.drop_index(op.f("ix_products_category"), table_name="products")
    op.drop_column("products", "category")
    # Le type ENUM Postgres n'est pas supprimé automatiquement.
    sa.Enum(name="product_category").drop(bind, checkfirst=True)

    op.add_column("employees", sa.Column("department", sa.String(length=100), nullable=True))
    op.add_column("employees", sa.Column("phone", sa.String(length=30), nullable=True))
    op.add_column("employees", sa.Column("email", sa.String(length=255), nullable=True))
    op.add_column(
        "employees",
        sa.Column("is_active", sa.Boolean(), server_default="true", nullable=False),
    )
    op.create_index(op.f("ix_employees_email"), "employees", ["email"], unique=True)


def downgrade() -> None:
    """Downgrade schema."""
    bind = op.get_bind()

    op.drop_index(op.f("ix_employees_email"), table_name="employees")
    op.drop_column("employees", "is_active")
    op.drop_column("employees", "email")
    op.drop_column("employees", "phone")
    op.drop_column("employees", "department")

    product_category_enum = postgresql.ENUM(
        "MAIN_COURSE", "SIDE_DISH", "DESSERT", "DRINK", "SNACK", name="product_category"
    )
    product_category_enum.create(bind, checkfirst=True)

    op.add_column("products", sa.Column("category", product_category_enum, nullable=True))

    categories_table = sa.table(
        "product_categories",
        sa.column("id", sa.String),
        sa.column("name", sa.String),
    )

    name_to_enum = {v: k for k, v in CATEGORY_NAME_BY_ENUM_VALUE.items()}

    # Best-effort : une catégorie créée ou renommée après coup par l'Admin
    # n'a pas d'équivalent enum, les produits qui s'y rattachent restent NULL.
    rows = bind.execute(sa.select(categories_table.c.id, categories_table.c.name))

    for category_id, name in rows:
        enum_value = name_to_enum.get(name)

        if enum_value is None:
            continue

        bind.execute(
            sa.text(
                "UPDATE products SET category = CAST(:enum_value AS product_category) "
                "WHERE category_id = :category_id"
            ),
            {"enum_value": enum_value, "category_id": category_id},
        )

    op.create_index(op.f("ix_products_category"), "products", ["category"], unique=False)

    op.drop_constraint(
        "fk_products_category_id_product_categories", "products", type_="foreignkey"
    )
    op.drop_index(op.f("ix_products_category_id"), table_name="products")
    op.drop_column("products", "category_id")

    op.drop_index(op.f("ix_product_categories_name"), table_name="product_categories")
    op.drop_table("product_categories")
