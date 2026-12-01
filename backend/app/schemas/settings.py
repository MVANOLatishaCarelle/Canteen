from decimal import Decimal

from pydantic import BaseModel, Field, field_serializer


class LunchPriceUpdateRequest(BaseModel):
    lunch_price: Decimal = Field(ge=0, max_digits=10, decimal_places=2)


class LunchPriceResponse(BaseModel):
    # Vide tant que l'Admin ne l'a pas renseigné.
    lunch_price: Decimal | None
    currency: str

    @field_serializer("lunch_price")
    def serialize_lunch_price(self, value: Decimal | None) -> float | None:
        return float(value) if value is not None else None
