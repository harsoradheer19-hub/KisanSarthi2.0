"""Authentication and farmer profile routes (aligned with profiles + farmer_profiles)."""

import json
import re
from typing import Any, Dict
import psycopg2
from fastapi import APIRouter, Depends, HTTPException, status

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.auth import (
    AuthResponse,
    ForgotPasswordRequest,
    LoginRequest,
    OtpSendRequest,
    OtpVerifyRequest,
    ProfileResponse,
    ProfileUpdateRequest,
    SignupRequest,
)

router = APIRouter(tags=["Authentication"])

LANG_TO_CODE = {
    "en": "en",
    "english": "en",
    "mr": "mr",
    "marathi": "mr",
    "hi": "hi",
    "hindi": "hi",
    "gu": "gu",
    "gujarati": "gu",
    "ta": "ta",
    "tamil": "ta",
    "kn": "kn",
    "kannada": "kn",
}
CODE_TO_DISPLAY = {
    "en": "English",
    "mr": "Marathi",
    "hi": "Hindi",
    "gu": "Gujarati",
    "ta": "Tamil",
    "kn": "Kannada",
}


def _to_lang_code(val: str | None) -> str:
    return LANG_TO_CODE.get((val or "en").strip().lower(), "en")


def _normalize_phone(phone: str) -> str:
    digits = re.sub(r"\D", "", phone or "")
    if len(digits) == 10:
        return f"+91{digits}"
    if digits.startswith("91") and len(digits) == 12:
        return f"+{digits}"
    if phone.startswith("+"):
        return phone.strip()
    return f"+{digits}" if digits else ""


def _profile_from_rows(
    prof: Dict[str, Any],
    farmer: Dict[str, Any] | None = None,
    fallback_user: Dict[str, Any] | None = None,
) -> ProfileResponse:
    meta = (fallback_user or {}).get("user_metadata") or {}
    fp = farmer or {}
    lang_code = _to_lang_code(prof.get("preferred_language") or meta.get("preferred_language"))
    return ProfileResponse(
        id=str(prof.get("id") or (fallback_user or {}).get("id") or ""),
        full_name=prof.get("full_name") or meta.get("full_name") or "Farmer",
        phone=prof.get("phone") or meta.get("phone") or (fallback_user or {}).get("phone") or "",
        email=prof.get("email") or (fallback_user or {}).get("email") or meta.get("email") or "",
        state=fp.get("state") or meta.get("state") or "",
        district=fp.get("district") or meta.get("district") or "",
        village=fp.get("village") or meta.get("village") or "",
        preferred_language=CODE_TO_DISPLAY.get(lang_code, "English"),
        notifications_enabled=bool(prof.get("notifications_enabled", True)),
    )


async def _fetch_or_create_profile(
    supabase: SupabaseClient,
    user_id: str,
    access_token: str,
    user_obj: Dict[str, Any],
) -> ProfileResponse:
    rows = await supabase.select(
        "profiles",
        params={"id": f"eq.{user_id}", "select": "*"},
        access_token=access_token,
    )
    meta = user_obj.get("user_metadata") or {}
    if rows:
        prof = rows[0]
        if prof.get("is_banned") is True:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail={
                    "code": "account_banned",
                    "message": "Your account has been permanently suspended by a Super Admin.",
                },
            )
    else:
        prof = await supabase.insert(
            "profiles",
            {
                "id": user_id,
                "full_name": meta.get("full_name") or "Farmer",
                "phone": meta.get("phone") or user_obj.get("phone") or "",
                "email": user_obj.get("email") or meta.get("email") or "",
                "preferred_language": _to_lang_code(meta.get("preferred_language")),
            },
            access_token=access_token,
        )

    f_rows = await supabase.select(
        "farmer_profiles",
        params={"id": f"eq.{user_id}", "select": "*"},
        access_token=access_token,
    )
    if f_rows:
        fp = f_rows[0]
    else:
        fp = await supabase.insert(
            "farmer_profiles",
            {
                "id": user_id,
                "state": meta.get("state") or "",
                "district": meta.get("district") or "",
                "village": meta.get("village") or "",
            },
            access_token=access_token,
        )
    return _profile_from_rows(prof, fp, user_obj)


@router.post("/api/v1/auth/signup", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
async def signup(
    body: SignupRequest,
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    normalized_phone = _normalize_phone(body.phone)
    phone_digits = re.sub(r"\D", "", normalized_phone)
    explicit_email = (body.email or "").strip()
    auth_email = explicit_email or f"farmer.{phone_digits}@kisansarthi.org"

    user_meta = {
        "full_name": body.full_name.strip(),
        "phone": normalized_phone,
        "email": explicit_email,
        "state": body.state.strip(),
        "district": body.district.strip(),
        "village": body.village.strip(),
        "preferred_language": _to_lang_code(body.preferred_language),
    }

    # Create confirmed farmer auth user via Supabase Admin API over HTTPS when service role key is configured
    if settings.supabase_service_role_key:
        existing_phone = await supabase.select(
            "profiles",
            params={"phone": f"eq.{normalized_phone}", "select": "id"},
            use_service_role=True,
        )
        if existing_phone:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail={"code": "account_exists", "message": "An account with this mobile number already exists. Please login."},
            )
        if explicit_email:
            existing_email = await supabase.select(
                "profiles",
                params={"email": f"eq.{explicit_email}", "select": "id"},
                use_service_role=True,
            )
            if existing_email:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail={"code": "account_exists", "message": "An account with this email already exists. Please login."},
                )
        try:
            await supabase.admin_create_user(
                {
                    "email": auth_email,
                    "password": body.password,
                    "email_confirm": True,
                    "user_metadata": user_meta,
                }
            )
        except HTTPException as exc:
            detail_msg = str((exc.detail or {}).get("message", "") if isinstance(exc.detail, dict) else exc.detail).lower()
            if "already" in detail_msg or "exists" in detail_msg or "registered" in detail_msg:
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail={"code": "account_exists", "message": "An account with this mobile number or email already exists. Please login."},
                )
            raise
        res = await supabase.sign_in_with_password({"email": auth_email, "password": body.password})
    elif not explicit_email and settings.database_url:
        conn = psycopg2.connect(settings.database_url, sslmode="require")
        try:
            cur = conn.cursor()
            cur.execute(
                "SELECT id FROM auth.users WHERE email = %s OR phone = %s",
                (auth_email, normalized_phone),
            )
            if cur.fetchone():
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail={"code": "account_exists", "message": "An account with this mobile number already exists. Please login."},
                )
            cur.execute(
                """
                INSERT INTO auth.users (
                    instance_id, id, aud, role, email, encrypted_password,
                    email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                    created_at, updated_at, confirmation_token, recovery_token,
                    email_change, email_change_token_new, email_change_token_current,
                    email_change_confirm_status, phone_change, phone_change_token,
                    reauthentication_token, is_sso_user, is_anonymous
                ) VALUES (
                    '00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated', 'authenticated',
                    %s, extensions.crypt(%s, extensions.gen_salt('bf')),
                    NOW(), '{"provider":"email","providers":["email"]}'::jsonb, %s::jsonb,
                    NOW(), NOW(), '', '', '', '', '', 0, '', '', '', FALSE, FALSE
                )
                RETURNING id
                """,
                (auth_email, body.password, json.dumps(user_meta)),
            )
            uid = str(cur.fetchone()[0])
            cur.execute(
                """
                INSERT INTO auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
                VALUES (gen_random_uuid(), %s, %s, jsonb_build_object('sub', %s::text, 'email', %s), 'email', NOW(), NOW(), NOW())
                """,
                (uid, uid, uid, auth_email),
            )
            conn.commit()
        finally:
            conn.close()

        res = await supabase.sign_in_with_password({"email": auth_email, "password": body.password})
    else:
        signup_payload = {
            "email": auth_email,
            "password": body.password,
            "data": user_meta,
        }
        res = await supabase.sign_up(signup_payload)

    access_token = res.get("access_token") or ""
    user_obj = res.get("user") or {}
    user_id = user_obj.get("id") or ""

    if not access_token:
        raise HTTPException(
            status_code=status.HTTP_202_ACCEPTED,
            detail={
                "code": "verification_required",
                "message": "Account created. Please check your email to verify your account before logging in.",
            },
        )

    profile = await _fetch_or_create_profile(supabase, user_id, access_token, user_obj)
    return AuthResponse(
        access_token=access_token,
        refresh_token=res.get("refresh_token") or "",
        expires_in=int(res.get("expires_in") or 3600),
        profile=profile,
    )


@router.post("/api/v1/auth/login", response_model=AuthResponse)
async def login(
    body: LoginRequest,
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    identifier = body.identifier.strip()
    if "@" in identifier:
        auth_payload = {"email": identifier, "password": body.password}
    else:
        normalized_phone = _normalize_phone(identifier)
        resolved_email = None
        if settings.supabase_service_role_key:
            matches = await supabase.select(
                "profiles",
                params={"phone": f"eq.{normalized_phone}", "select": "email"},
                use_service_role=True,
            )
            if matches and matches[0].get("email"):
                resolved_email = matches[0]["email"]
        if resolved_email:
            auth_payload = {"email": resolved_email, "password": body.password}
        else:
            phone_digits = re.sub(r"\D", "", normalized_phone)
            synthetic_email = f"farmer.{phone_digits}@kisansarthi.org"
            auth_payload = {"email": synthetic_email, "password": body.password}

    res = await supabase.sign_in_with_password(auth_payload)
    access_token = res.get("access_token") or ""
    user_obj = res.get("user") or {}
    user_id = user_obj.get("id") or ""
    if not access_token or not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail={"code": "invalid_credentials", "message": "Invalid credentials."},
        )

    profile = await _fetch_or_create_profile(supabase, user_id, access_token, user_obj)
    return AuthResponse(
        access_token=access_token,
        refresh_token=res.get("refresh_token") or "",
        expires_in=int(res.get("expires_in") or 3600),
        profile=profile,
    )


@router.post("/api/v1/auth/otp/send")
async def send_otp(
    body: OtpSendRequest,
    supabase: SupabaseClient = Depends(get_supabase),
):
    phone = _normalize_phone(body.phone)
    await supabase.send_otp({"phone": phone})
    return {"sent": True, "phone": phone, "message": f"OTP sent to {phone}."}


@router.post("/api/v1/auth/otp/verify", response_model=AuthResponse)
async def verify_otp(
    body: OtpVerifyRequest,
    supabase: SupabaseClient = Depends(get_supabase),
):
    phone = _normalize_phone(body.phone)
    res = await supabase.verify_otp({"phone": phone, "token": body.token.strip(), "type": "sms"})
    access_token = res.get("access_token") or ""
    user_obj = res.get("user") or {}
    user_id = user_obj.get("id") or ""
    if not access_token or not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail={"code": "otp_invalid", "message": "Invalid or expired OTP."},
        )
    profile = await _fetch_or_create_profile(supabase, user_id, access_token, user_obj)
    return AuthResponse(
        access_token=access_token,
        refresh_token=res.get("refresh_token") or "",
        expires_in=int(res.get("expires_in") or 3600),
        profile=profile,
    )


@router.post("/api/v1/auth/forgot-password")
async def forgot_password(
    body: ForgotPasswordRequest,
    supabase: SupabaseClient = Depends(get_supabase),
):
    await supabase.recover_password(body.email.strip())
    return {"sent": True, "message": "If this email is registered, a password reset link has been sent."}


@router.get("/api/v1/auth/me", response_model=ProfileResponse)
@router.get("/api/auth/profile", response_model=ProfileResponse)
async def get_me(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    return await _fetch_or_create_profile(supabase, user.user_id, user.access_token, user.raw_user)


@router.patch("/api/v1/auth/profile", response_model=ProfileResponse)
@router.put("/api/auth/profile", response_model=ProfileResponse)
@router.post("/api/auth/profile", response_model=ProfileResponse)
async def update_profile(
    body: ProfileUpdateRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    raw = {k: v for k, v in body.model_dump().items() if v is not None}
    prof_fields = {}
    farmer_fields = {}
    for k, v in raw.items():
        if k in ("full_name", "email", "notifications_enabled"):
            prof_fields[k] = v
        elif k == "phone":
            prof_fields["phone"] = _normalize_phone(v)
        elif k == "preferred_language":
            prof_fields["preferred_language"] = _to_lang_code(v)
        elif k in ("state", "district", "village"):
            farmer_fields[k] = v

    if prof_fields:
        await supabase.update(
            "profiles",
            match_params={"id": f"eq.{user.user_id}"},
            payload=prof_fields,
            access_token=user.access_token,
        )
    if farmer_fields:
        existing_fp = await supabase.select(
            "farmer_profiles",
            params={"id": f"eq.{user.user_id}", "select": "id"},
            access_token=user.access_token,
        )
        if existing_fp:
            await supabase.update(
                "farmer_profiles",
                match_params={"id": f"eq.{user.user_id}"},
                payload=farmer_fields,
                access_token=user.access_token,
            )
        else:
            farmer_fields["id"] = user.user_id
            await supabase.insert("farmer_profiles", farmer_fields, access_token=user.access_token)

    return await _fetch_or_create_profile(supabase, user.user_id, user.access_token, user.raw_user)
