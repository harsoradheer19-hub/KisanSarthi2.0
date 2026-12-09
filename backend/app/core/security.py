"""Authentication dependencies for FastAPI routes."""

from dataclasses import dataclass
from typing import Optional
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.config import Settings, get_settings
from app.core.supabase_client import SupabaseClient

bearer_scheme = HTTPBearer(auto_error=False)


@dataclass
class AuthenticatedUser:
    user_id: str
    email: str
    phone: str
    access_token: str
    raw_user: dict


def get_supabase(settings: Settings = Depends(get_settings)) -> SupabaseClient:
    return SupabaseClient(settings)


async def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
) -> AuthenticatedUser:
    if not credentials or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail={"code": "unauthorized", "message": "Authentication token required."},
        )
    token = credentials.credentials
    user_data = await supabase.get_auth_user(token)
    user_id = user_data.get("id")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail={"code": "invalid_token", "message": "Invalid or expired authentication token."},
        )

    # Enforce permanent ban check immediately across all authenticated endpoints
    try:
        prof_rows = await supabase.select(
            "profiles",
            params={"id": f"eq.{user_id}", "select": "is_banned,banned_reason"},
            access_token=token,
            use_service_role=bool(settings.supabase_service_role_key),
        )
        if prof_rows and prof_rows[0].get("is_banned") is True:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail={
                    "code": "account_banned",
                    "message": "Your account has been permanently suspended by a Super Admin.",
                },
            )
    except HTTPException:
        raise
    except Exception:
        pass

    return AuthenticatedUser(
        user_id=user_id,
        email=user_data.get("email") or "",
        phone=user_data.get("phone") or "",
        access_token=token,
        raw_user=user_data,
    )


async def get_optional_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(bearer_scheme),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
) -> Optional[AuthenticatedUser]:
    if not credentials or not credentials.credentials:
        return None
    try:
        return await get_current_user(credentials, supabase, settings)
    except HTTPException:
        return None
