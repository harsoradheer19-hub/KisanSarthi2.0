"""Authentication and farmer profile schemas."""

from typing import Optional
from pydantic import BaseModel, Field, model_validator


class SignupRequest(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=120)
    phone: str = Field(..., min_length=10, max_length=16)
    email: Optional[str] = Field(default=None, max_length=160)
    password: str = Field(..., min_length=6, max_length=128)
    state: str = Field(..., min_length=2, max_length=80)
    district: str = Field(..., min_length=2, max_length=80)
    village: str = Field(default="", max_length=120)
    preferred_language: str = Field(default="English", max_length=40)


class LoginRequest(BaseModel):
    identifier: str = Field(..., min_length=3, max_length=160, description="Phone number or email")
    password: str = Field(..., min_length=1, max_length=128)


class OtpSendRequest(BaseModel):
    phone: str = Field(..., min_length=10, max_length=16)


class OtpVerifyRequest(BaseModel):
    phone: str = Field(..., min_length=10, max_length=16)
    token: str = Field(..., min_length=4, max_length=10)


class ForgotPasswordRequest(BaseModel):
    email: str = Field(..., min_length=5, max_length=160)


class ProfileUpdateRequest(BaseModel):
    full_name: Optional[str] = Field(default=None, min_length=2, max_length=120)
    phone: Optional[str] = Field(default=None, min_length=10, max_length=16)
    email: Optional[str] = Field(default=None, max_length=160)
    state: Optional[str] = Field(default=None, max_length=80)
    district: Optional[str] = Field(default=None, max_length=80)
    village: Optional[str] = Field(default=None, max_length=120)
    preferred_language: Optional[str] = Field(default=None, max_length=40)
    notifications_enabled: Optional[bool] = None

    @model_validator(mode="after")
    def check_at_least_one(self) -> "ProfileUpdateRequest":
        if all(getattr(self, field) is None for field in self.model_fields):
            raise ValueError("Provide at least one profile field to update.")
        return self


class ProfileResponse(BaseModel):
    id: str
    full_name: str
    phone: str
    email: str = ""
    state: str = ""
    district: str = ""
    village: str = ""
    preferred_language: str = "English"
    notifications_enabled: bool = True


class AuthResponse(BaseModel):
    access_token: str
    refresh_token: str = ""
    token_type: str = "bearer"
    expires_in: int = 3600
    profile: ProfileResponse
