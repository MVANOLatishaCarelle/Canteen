from datetime import date, datetime
from decimal import Decimal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_serializer

from app.models.order_status import OrderStatus
from app.models.order_type import OrderType


class OrderItemRequest(BaseModel):
    """Une ligne de commande : un produit et une quantité."""

    product_id: str
    quantity: int = Field(default=1, ge=1, le=20)


class OrderCreateRequest(BaseModel):
    """Une commande contient au moins une ligne de produit. Les produits
    doivent appartenir à la ligne budgétaire du type de commande."""

    order_type: OrderType
    service_date: date
    items: list[OrderItemRequest] = Field(min_length=1, max_length=20)
    note: str | None = Field(default=None, max_length=500)


class OrderUpdateRequest(BaseModel):
    """Mise à jour partielle, possible uniquement tant que la commande
    est au statut PENDING."""

    order_type: OrderType | None = None
    service_date: date | None = None
    items: list[OrderItemRequest] | None = Field(default=None, min_length=1, max_length=20)
    note: str | None = Field(default=None, max_length=500)


class OrderItemResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    product_id: str
    product_name: str
    quantity: int
    unit_price: Decimal
    # Figé une fois la commande distribuée, estimé avant.
    line_amount: Decimal | None = None

    @field_serializer("unit_price")
    def serialize_unit_price(self, value: Decimal) -> float:
        return float(value)

    @field_serializer("line_amount")
    def serialize_line_amount(self, value: Decimal | None) -> float | None:
        return None if value is None else float(value)


class OrderResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    user_id: str
    user_email: EmailStr | None
    user_name: str | None = None
    order_type: OrderType
    status: OrderStatus
    service_date: date
    items: list[OrderItemResponse]
    total_amount: Decimal
    note: str | None
    confirmed_at: datetime | None
    completed_at: datetime | None
    received_at: datetime | None
    cancelled_at: datetime | None
    refused_at: datetime | None = None
    created_at: datetime
    updated_at: datetime

    @field_serializer("total_amount")
    def serialize_total(self, value: Decimal) -> float:
        return float(value)
