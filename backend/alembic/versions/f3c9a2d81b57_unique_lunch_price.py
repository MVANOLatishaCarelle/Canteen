"""unique lunch price

Revision ID: f3c9a2d81b57
Revises: e5b7c2f04a19
Create Date: 2026-11-23 10:00:00.000000

Le déjeuner a désormais un prix unique : l'employé reçoit tout le menu du jour
pour ce prix.

- nouvelle table `app_settings` (une seule ligne) qui porte `lunch_price`,
  laissé vide : l'Admin le renseigne depuis l'onglet Produits ;
- les produits de la ligne déjeuner perdent leur prix (`products.price` devient
  facultatif, et obligatoire hors déjeuner) ;
- un déjeuner servi devient une ligne de consommation sans produit
  (`consumptions.product_id` devient facultatif, pour le déjeuner seulement).

Les consommations déjà enregistrées ne changent pas : leur montant reste celui
figé au service.

Le downgrade remet un prix à 0 aux produits du déjeuner (l'ancien prix est
perdu) et échoue si des déjeuners au prix unique ont déjà été enregistrés.
"""
from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision: str = 'f3c9a2d81b57'
down_revision: Union[str, Sequence[str], None] = 'e5b7c2f04a19'
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    """Upgrade schema."""
    # --- 1. réglages : le prix unique du déjeuner --------------------------------
    op.create_table(
        "app_settings",
        sa.Column("id", sa.Integer(), autoincrement=False, nullable=False),
        sa.Column("lunch_price", sa.Numeric(precision=10, scale=2), nullable=True),
        sa.Column("updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False),
        sa.CheckConstraint("id = 1", name="ck_app_settings_single_row"),
        sa.CheckConstraint("lunch_price >= 0", name="ck_app_settings_lunch_price_positive"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.execute("INSERT INTO app_settings (id, lunch_price) VALUES (1, NULL)")

    # --- 2. produits du déjeuner : plus de prix propre ---------------------------
    op.alter_column("products", "price", existing_type=sa.Numeric(precision=10, scale=2), nullable=True)
    op.execute("UPDATE products SET price = NULL WHERE budget_category = 'LUNCH'")
    op.create_check_constraint(
        "ck_products_price_by_budget_line",
        "products",
        "(budget_category = 'LUNCH') = (price IS NULL)",
    )

    # --- 3. un déjeuner servi : une ligne sans produit ---------------------------
    op.alter_column("consumptions", "product_id", existing_type=sa.String(length=36), nullable=True)
    op.create_check_constraint(
        "ck_consumptions_product_or_lunch",
        "consumptions",
        "product_id IS NOT NULL OR budget_category = 'LUNCH'",
    )


def downgrade() -> None:
    """Downgrade schema."""
    lunch_rows = op.get_bind().execute(
        sa.text("SELECT count(*) FROM consumptions WHERE product_id IS NULL")
    ).scalar_one()

    if lunch_rows:
        raise RuntimeError(
            f"{lunch_rows} déjeuner(s) au prix unique enregistré(s) sans produit : "
            "impossible de revenir au schéma précédent sans les supprimer."
        )

    op.drop_constraint("ck_consumptions_product_or_lunch", "consumptions", type_="check")
    op.alter_column("consumptions", "product_id", existing_type=sa.String(length=36), nullable=False)

    op.drop_constraint("ck_products_price_by_budget_line", "products", type_="check")
    op.execute("UPDATE products SET price = 0 WHERE price IS NULL")
    op.alter_column("products", "price", existing_type=sa.Numeric(precision=10, scale=2), nullable=False)

    op.drop_table("app_settings")
