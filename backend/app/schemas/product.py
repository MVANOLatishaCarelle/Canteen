from datetime import datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, Field, field_serializer, model_validator

from app.models.budget_category import BudgetCategory
from app.schemas.product_category import ProductCategoryResponse


# Messages partagés avec le service, qui applique la même règle aux mises à jour.
LUNCH_PRODUCT_HAS_NO_PRICE = (
    "Un produit du déjeuner n'a pas de prix : il est inclus dans le prix du déjeuner."
)
PRICE_REQUIRED = "Indiquez le prix de ce produit."


class ProductCreateRequest(BaseModel):
    name: str = Field(min_length=2, max_length=150)
    description: str | None = Field(default=None, max_length=1000)
    category_id: str
    budget_category: BudgetCategory = Field(
        default=BudgetCategory.LUNCH,
        description="Ligne budgétaire sur laquelle ce produit s'impute.",
    )
    price: Decimal | None = Field(
        default=None,
        ge=0,
        max_digits=10,
        decimal_places=2,
        description=(
            "Obligatoire pour le petit-déjeuner et l'avocat ; à laisser vide pour "
            "le déjeuner, facturé au prix unique du déjeuner."
        ),
    )
    is_available: bool = True

    @model_validator(mode="after")
    def check_price(self) -> "ProductCreateRequest":
        if self.budget_category is BudgetCategory.LUNCH and self.price is not None:
            raise ValueError(LUNCH_PRODUCT_HAS_NO_PRICE)

        if self.budget_category is not BudgetCategory.LUNCH and self.price is None:
            raise ValueError(PRICE_REQUIRED)

        return self


class ProductUpdateRequest(BaseModel):
    """Mise à jour partielle : seuls les champs envoyés sont modifiés.

    Passer un produit sur la ligne déjeuner efface son prix ; le sortir du
    déjeuner exige d'envoyer un `price` dans la même requête."""

    name: str | None = Field(default=None, min_length=2, max_length=150)
    description: str | None = Field(default=None, max_length=1000)
    category_id: str | None = None
    budget_category: BudgetCategory | None = None
    price: Decimal | None = Field(default=None, ge=0, max_digits=10, decimal_places=2)
    is_available: bool | None = None


class ProductAvailabilityUpdateRequest(BaseModel):
    is_available: bool


class ProductResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    description: str | None
    category: ProductCategoryResponse
    budget_category: BudgetCategory
    # Vide pour un produit du déjeuner (inclus dans le prix du déjeuner).
    price: Decimal | None
    is_available: bool
    created_at: datetime
    updated_at: datetime

    @field_serializer("price")
    def serialize_price(self, price: Decimal | None) -> float | None:
        # Sans ça, Pydantic sérialise les Decimal en chaîne ("1500.00").
        return float(price) if price is not None else None
