from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class ProductCategoryCreateRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)


class ProductCategoryUpdateRequest(BaseModel):
    name: str = Field(min_length=2, max_length=100)


class ProductCategoryResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    name: str
    created_at: datetime
    updated_at: datetime
