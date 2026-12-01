from datetime import datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

from app.models.role import UserRole


class EmployeeCreateRequest(BaseModel):
    first_name: str = Field(min_length=2, max_length=100)
    last_name: str = Field(min_length=2, max_length=100)
    employee_code: str = Field(min_length=2, max_length=50)
    department_id: str | None = None
    phone: str | None = Field(default=None, max_length=30)
    email: EmailStr | None = None


class EmployeeUpdateRequest(BaseModel):
    """Mise à jour partielle : seuls les champs envoyés sont modifiés."""

    first_name: str | None = Field(default=None, min_length=2, max_length=100)
    last_name: str | None = Field(default=None, min_length=2, max_length=100)
    employee_code: str | None = Field(default=None, min_length=2, max_length=50)
    department_id: str | None = None
    phone: str | None = Field(default=None, max_length=30)
    email: EmailStr | None = None


class EmployeeStatusUpdateRequest(BaseModel):
    is_active: bool


class EmployeeResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    first_name: str
    last_name: str
    employee_code: str
    department_id: str | None = None
    # Nom du département : les applications mobiles l'affichent tel quel.
    department: str | None
    phone: str | None
    email: str | None
    is_active: bool
    role: UserRole = UserRole.EMPLOYEE
    has_account: bool = False

    @field_validator("department", mode="before")
    @classmethod
    def _department_name(cls, value: object) -> object:
        return getattr(value, "name", value)


class FingerprintEnrollRequest(BaseModel):
    fingerprint_code: str = Field(
        min_length=8,
        max_length=4096,
        description=(
            "Code renvoyé par le lecteur d'empreintes. "
            "Il n'est jamais stocké en clair : seul son SHA-256 est conservé."
        ),
    )
    label: str | None = Field(
        default=None,
        max_length=50,
        description="Doigt enrôlé, ex. « pouce droit ».",
    )


class FingerprintResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    employee_id: str
    label: str | None
    created_at: datetime


class IdentificationRequest(BaseModel):
    fingerprint_code: str = Field(min_length=8, max_length=4096)


class IdentificationResponse(BaseModel):
    employee: EmployeeResponse
    fingerprint_id: str
