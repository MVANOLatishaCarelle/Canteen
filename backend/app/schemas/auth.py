from pydantic import BaseModel, ConfigDict, EmailStr, Field

from app.models.role import UserRole


class RegisterRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=72)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class UserCreateRequest(BaseModel):
    """Création d'un compte par un ADMIN : le rôle est choisi explicitement."""

    email: EmailStr
    password: str = Field(min_length=8, max_length=72)
    role: UserRole = UserRole.EMPLOYEE


class UserUpdateRequest(BaseModel):
    """Édition par un ADMIN : email et/ou rôle. Champs omis = inchangés."""

    email: EmailStr | None = None
    role: UserRole | None = None


class UserStatusUpdateRequest(BaseModel):
    is_active: bool


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    email: EmailStr | None
    role: UserRole
    is_active: bool
    first_name: str | None = None
    last_name: str | None = None
    employee_code: str | None = None


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse
