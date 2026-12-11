from typing import Annotated
from uuid import UUID

from pydantic import BaseModel, Field


class UserProfileOut(BaseModel):
    display_name: str
    username: str
    avatar_type: str
    avatar_ref: str
    optional_phone: str | None
    email: str | None
    email_verified: bool = False
    registration_country: str | None
    phone_public: bool
    language: str
    design_theme: str
    current_mode: str


class UserOut(BaseModel):
    id: UUID
    nexus_id: str
    telegram_id: str | None
    status: str
    is_official: bool = False
    legal_documents_current: bool = False
    vpn_enabled: bool = False
    profile: UserProfileOut | None


class PublicUserProfileOut(BaseModel):
    display_name: str
    username: str
    avatar_type: str
    avatar_ref: str
    optional_phone: str | None = None


class PublicUserOut(BaseModel):
    id: UUID
    nexus_id: str
    is_official: bool = False
    profile: PublicUserProfileOut | None


class PhoneContactMatchInput(BaseModel):
    contact_id: str = Field(min_length=1, max_length=128)
    phone_numbers: list[Annotated[str, Field(min_length=1, max_length=64)]] = Field(
        min_length=1,
        max_length=16,
    )


class PhoneContactMatchRequest(BaseModel):
    contacts: list[PhoneContactMatchInput] = Field(min_length=1, max_length=200)


class PhoneContactMatchOut(BaseModel):
    contact_id: str
    user: PublicUserOut


class ProfileUpdateRequest(BaseModel):
    display_name: str | None = None
    username: str | None = Field(default=None, min_length=3, max_length=32)
    email: str | None = Field(default=None, max_length=255)
    optional_phone: str | None = Field(default=None, max_length=32)
    phone_public: bool | None = None
    language: str | None = None
    design_theme: str | None = None
    avatar_type: str | None = Field(default=None, max_length=32)
    avatar_ref: str | None = Field(default=None, max_length=255)


class UsernameCheckRequest(BaseModel):
    username: str = Field(min_length=3, max_length=32)


class UsernameCheckResponse(BaseModel):
    username: str
    available: bool


class UsernameUpdateRequest(BaseModel):
    username: str = Field(min_length=3, max_length=32)
