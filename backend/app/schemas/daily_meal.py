from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field

from app.models.meal_status import MealStatus
from app.schemas.product import ProductResponse


class DailyMealCreateRequest(BaseModel):
    service_date: date
    description: str | None = Field(default=None, max_length=1000)
    product_ids: list[str] = Field(
        default_factory=list,
        description="Identifiants des produits composant le repas.",
    )


class DailyMealUpdateRequest(BaseModel):
    """Mise à jour partielle : seuls les champs envoyés sont modifiés.

    `product_ids` remplace intégralement la composition du repas.
    """

    service_date: date | None = None
    description: str | None = Field(default=None, max_length=1000)
    product_ids: list[str] | None = None


class DailyMealResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    service_date: date
    description: str | None
    status: MealStatus
    published_at: datetime | None
    products: list[ProductResponse]
    created_at: datetime
    updated_at: datetime
