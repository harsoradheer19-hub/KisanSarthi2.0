"""Admin & Expert role verification and administration dashboard routes."""

from datetime import datetime, timezone
from typing import Optional
import httpx
import psycopg2
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.services.climate_data_service import ClimateDataService
from app.services.enso_service import EnsoService

router = APIRouter(prefix="/api/admin", tags=["Admin Panel"])

ALLOWED_ADMIN_ROLES = {"super_admin", "admin", "expert"}
ASSIGNABLE_ROLES = {"expert", "admin", "super_admin"}


async def _require_admin_panel_user(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
) -> tuple[AuthenticatedUser, dict]:
    rows = await supabase.select(
        "profiles",
        params={"id": f"eq.{user.user_id}", "select": "id,full_name,email,phone,role,preferred_language"},
        access_token=user.access_token,
    )
    if not rows:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail={"code": "access_denied", "message": "Administrator or expert profile not found."},
        )
    profile = rows[0]
    role = str(profile.get("role") or "farmer").lower()
    if role not in ALLOWED_ADMIN_ROLES:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail={
                "code": "access_denied",
                "role": role,
                "message": "Access denied. This portal is restricted to authorized administrators and agricultural experts.",
            },
        )
    return user, profile


class AdminExpertUpdate(BaseModel):
    status: str
    expert_response: Optional[str] = None
    assigned_expert_id: Optional[str] = None


class UserRoleUpdate(BaseModel):
    role: str


class UserBanUpdate(BaseModel):
    is_banned: bool
    reason: str = ""


@router.get("/me")
async def get_admin_session(
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
):
    _, profile = auth_ctx
    role = str(profile.get("role") or "").lower()
    return {
        "id": profile["id"],
        "full_name": profile.get("full_name") or "Administrator",
        "email": profile.get("email") or "",
        "role": role,
        "is_super_admin": role == "super_admin",
        "is_admin": role in ("admin", "super_admin"),
        "is_expert": role == "expert",
    }


@router.get("/overview")
async def get_admin_overview(
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    user, profile = auth_ctx
    role = str(profile.get("role") or "").lower()

    requests = await supabase.select(
        "expert_requests",
        params={"select": "id,status"},
        access_token=user.access_token,
    )
    products = await supabase.select(
        "agricultural_products",
        params={"select": "id,is_active"},
        access_token=user.access_token,
    )
    datasets = await supabase.select(
        "agriculture_dataset_sources",
        params={"select": "id,dataset_name,imported_at"},
        access_token=user.access_token,
    )

    farmers_count = None
    crops_count = None
    advisories_count = None
    if role in ("admin", "super_admin"):
        profs = await supabase.select("profiles", params={"select": "id,role"}, access_token=user.access_token)
        farmers_count = sum(1 for p in profs if p.get("role") == "farmer")
        fc = await supabase.select("farmer_crops", params={"select": "id"}, access_token=user.access_token)
        crops_count = len(fc)
        adv = await supabase.select("farming_advisories", params={"select": "id"}, access_token=user.access_token)
        advisories_count = len(adv)

    return {
        "role": role,
        "farmers_count": farmers_count,
        "farmer_crops_count": crops_count,
        "advisories_count": advisories_count,
        "expert_requests_total": len(requests),
        "expert_requests_pending": sum(1 for r in requests if r.get("status") == "pending"),
        "products_count": len(products),
        "datasets_count": len(datasets),
    }


@router.get("/analytics")
async def get_admin_analytics(
    state: str = Query(default="Maharashtra"),
    crop: str = Query(default="Cotton"),
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    user, profile = auth_ctx
    role = str(profile.get("role") or "").lower()

    advisories = await supabase.select(
        "farming_advisories",
        params={"select": "id,crop_name,problem_category,ai_provider,created_at", "limit": "500"},
        access_token=user.access_token,
        use_service_role=bool(settings.supabase_service_role_key) if role in ("admin", "super_admin") else False,
    ) if role in ("admin", "super_admin") else []

    expert_reqs = await supabase.select(
        "expert_requests",
        params={"select": "id,crop_name,problem_category,status,state", "limit": "500"},
        access_token=user.access_token,
    )

    farmer_crops = await supabase.select(
        "farmer_crops",
        params={"select": "id,custom_crop_name,state,status,crops(crop_name)", "limit": "500"},
        access_token=user.access_token,
    ) if role in ("admin", "super_admin") else []

    def _tally(items, key_fn):
        counts: dict[str, int] = {}
        for item in items:
            k = key_fn(item) or "Other"
            counts[k] = counts.get(k, 0) + 1
        return sorted(
            [{"label": k, "count": v} for k, v in counts.items()],
            key=lambda x: x["count"],
            reverse=True,
        )[:8]

    advisories_by_crop = _tally(advisories, lambda x: x.get("crop_name"))
    advisories_by_problem = _tally(advisories, lambda x: x.get("problem_category"))
    requests_by_status = _tally(expert_reqs, lambda x: x.get("status"))
    crops_by_name = _tally(
        farmer_crops,
        lambda x: x.get("custom_crop_name")
        or ((x.get("crops") or {}).get("crop_name") if isinstance(x.get("crops"), dict) else None),
    )

    # Historical crop production summary for selected state + crop (from india_crop_production)
    prod_rows = await supabase.select(
        "india_crop_production",
        params={
            "state": f"ilike.%{state.strip()}%",
            "crop_name": f"ilike.%{crop.strip()}%",
            "select": "crop_year,area,production,season",
            "order": "crop_year.asc",
            "limit": "500",
        },
        access_token=user.access_token,
    )
    yearly_map: dict[int, dict] = {}
    for r in prod_rows:
        yr = r.get("crop_year")
        if yr is None:
            continue
        bucket = yearly_map.setdefault(int(yr), {"year": int(yr), "area": 0.0, "production": 0.0, "records": 0})
        bucket["area"] += float(r.get("area") or 0)
        bucket["production"] += float(r.get("production") or 0)
        bucket["records"] += 1
    production_trend = [yearly_map[y] for y in sorted(yearly_map.keys())][-10:]

    climate_summary = ClimateDataService().get_climate_summary(state, days=30)
    enso = await EnsoService(settings).get_seasonal_outlook()

    return {
        "selected_state": state,
        "selected_crop": crop,
        "totals": {
            "advisories": len(advisories),
            "expert_requests": len(expert_reqs),
            "farmer_crops": len(farmer_crops),
        },
        "advisories_by_crop": advisories_by_crop,
        "advisories_by_problem": advisories_by_problem,
        "requests_by_status": requests_by_status,
        "farmer_crops_breakdown": crops_by_name,
        "production_trend": production_trend,
        "climate_summary": climate_summary,
        "enso_outlook": enso.model_dump(),
    }


@router.get("/expert-requests")
async def list_admin_expert_requests(
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    user, profile = auth_ctx
    role = str(profile.get("role") or "").lower()
    use_sr = bool(settings.supabase_service_role_key) if role in ("admin", "super_admin") else False

    rows = await supabase.select(
        "expert_requests",
        params={"select": "*", "order": "created_at.desc", "limit": "100"},
        access_token=user.access_token,
        use_service_role=use_sr,
    )

    experts_list = []
    expert_name_map: dict[str, str] = {}
    if settings.supabase_service_role_key or role in ("admin", "super_admin"):
        staff = await supabase.select(
            "profiles",
            params={
                "role": "in.(expert,admin,super_admin)",
                "select": "id,full_name,email,role",
                "order": "full_name.asc",
            },
            access_token=user.access_token,
            use_service_role=bool(settings.supabase_service_role_key),
        )
        for st in staff:
            label = f"{st.get('full_name') or st.get('email') or 'Expert'} ({st.get('role')})"
            expert_name_map[str(st["id"])] = label
            experts_list.append(
                {
                    "id": str(st["id"]),
                    "full_name": st.get("full_name") or st.get("email") or "Expert",
                    "role": st.get("role"),
                    "label": label,
                }
            )

    # Ensure attached private images have fresh signed URLs and assigned expert names
    for r in rows:
        urls = list(r.get("image_urls") or [])
        if not urls and r.get("image_path"):
            urls = [r["image_path"]]
        r["image_urls"] = urls
        assigned_id = r.get("assigned_expert_id")
        r["assigned_expert_name"] = expert_name_map.get(str(assigned_id), "") if assigned_id else ""

    return {"requests": rows, "experts": experts_list}


@router.patch("/expert-requests/{request_id}")
async def update_admin_expert_request(
    request_id: int,
    body: AdminExpertUpdate,
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    user, profile = auth_ctx
    role = str(profile.get("role") or "").lower()
    allowed_statuses = {"pending", "assigned", "in_progress", "resolved", "rejected"}
    if body.status not in allowed_statuses:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid request status.")

    payload: dict = {"status": body.status}
    if body.expert_response is not None:
        payload["expert_response"] = body.expert_response.strip()
    if body.assigned_expert_id is not None and role in ("admin", "super_admin"):
        payload["assigned_expert_id"] = body.assigned_expert_id or None

    rows = await supabase.update(
        "expert_requests",
        match_params={"id": f"eq.{request_id}"},
        payload=payload,
        access_token=user.access_token,
        use_service_role=bool(settings.supabase_service_role_key) if role in ("admin", "super_admin") else False,
    )
    if not rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Request not found or permission denied.")

    updated_req = rows[0]

    # Notify farmer of status update (and assigned expert when newly assigned)
    if settings.supabase_service_role_key:
        try:
            farmer_id = updated_req.get("farmer_id")
            req_code = updated_req.get("request_code") or f"#{request_id}"
            if farmer_id:
                await supabase.insert(
                    "notifications",
                    {
                        "user_id": farmer_id,
                        "title": f"Expert Request {req_code} Updated",
                        "message": f"Your request status is now: {body.status.replace('_', ' ').title()}.",
                        "notification_type": "expert_request",
                        "related_record_id": request_id,
                    },
                    use_service_role=True,
                )
            if body.assigned_expert_id and body.assigned_expert_id != user.user_id:
                await supabase.insert(
                    "notifications",
                    {
                        "user_id": body.assigned_expert_id,
                        "title": f"Assigned Expert Request {req_code}",
                        "message": f"You have been assigned {updated_req.get('crop_name') or 'crop'} request {req_code}.",
                        "notification_type": "expert_assignment",
                        "related_record_id": request_id,
                    },
                    use_service_role=True,
                )
        except Exception:
            pass

    return updated_req


@router.get("/farmers")
async def list_admin_farmers(
    search: Optional[str] = Query(default=None),
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    user, profile = auth_ctx
    if profile.get("role") not in ("admin", "super_admin"):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Administrator role required.")
    params = {
        "select": "id,full_name,phone,email,role,preferred_language,is_banned,banned_at,banned_reason,created_at,farmer_profiles(state,district,village)",
        "order": "created_at.desc",
        "limit": "200",
    }
    if search and search.strip():
        q = search.strip().replace(",", " ")
        params["or"] = f"(full_name.ilike.*{q}*,email.ilike.*{q}*,phone.ilike.*{q}*)"
    rows = await supabase.select(
        "profiles",
        params=params,
        access_token=user.access_token,
    )
    power_rank = {"super_admin": 0, "admin": 1, "expert": 2, "farmer": 3}
    rows.sort(key=lambda r: power_rank.get(str(r.get("role") or "farmer").lower(), 99))
    return {"users": rows}


@router.patch("/users/{target_user_id}/role")
async def update_user_role(
    target_user_id: str,
    body: UserRoleUpdate,
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    user, profile = auth_ctx
    if str(profile.get("role") or "").lower() != "super_admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only Super Admin can edit user roles.",
        )

    new_role = body.role.strip().lower()
    if new_role not in ASSIGNABLE_ROLES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Invalid role. Allowed values: {', '.join(sorted(ASSIGNABLE_ROLES))}.",
        )

    if target_user_id == user.user_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="You cannot change your own role.",
        )

    existing = await supabase.select(
        "profiles",
        params={"id": f"eq.{target_user_id}", "select": "id,role"},
        access_token=user.access_token,
    )
    if not existing:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")
    old_role = str(existing[0].get("role") or "farmer").lower()
    if old_role == "farmer":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Farmer roles cannot be edited. Role editing applies only to Admin and Expert accounts.",
        )

    updated = await supabase.update(
        "profiles",
        match_params={"id": f"eq.{target_user_id}"},
        payload={"role": new_role},
        access_token=user.access_token,
        use_service_role=bool(settings.supabase_service_role_key),
    )
    if not updated:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    # Keep Supabase Auth app_metadata.role synchronized when service role is configured
    if settings.supabase_service_role_key:
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                await client.put(
                    f"{settings.supabase_url.rstrip('/')}/auth/v1/admin/users/{target_user_id}",
                    headers={
                        "apikey": settings.supabase_service_role_key,
                        "Authorization": f"Bearer {settings.supabase_service_role_key}",
                        "Content-Type": "application/json",
                    },
                    json={"app_metadata": {"role": new_role}},
                )
        except Exception:
            pass

    # Record admin audit log without sensitive PII
    try:
        await supabase.insert(
            "admin_audit_logs",
            {
                "admin_id": user.user_id,
                "action": "update_user_role",
                "table_name": "profiles",
                "record_id": target_user_id,
                "details": {"old_role": old_role, "new_role": new_role},
            },
            access_token=user.access_token,
        )
    except Exception:
        pass

    return updated[0]


@router.patch("/users/{target_user_id}/ban")
async def ban_or_unban_user(
    target_user_id: str,
    body: UserBanUpdate,
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    user, profile = auth_ctx
    if str(profile.get("role") or "").lower() != "super_admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Only Super Admin can ban users or uplift a ban.",
        )

    if target_user_id == user.user_id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="You cannot ban your own Super Admin account.",
        )

    existing = await supabase.select(
        "profiles",
        params={"id": f"eq.{target_user_id}", "select": "id,role,is_banned"},
        access_token=user.access_token,
        use_service_role=bool(settings.supabase_service_role_key),
    )
    if not existing:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    clean_reason = body.reason.strip()
    now_iso = datetime.now(timezone.utc).isoformat()
    payload = {
        "is_banned": body.is_banned,
        "banned_at": now_iso if body.is_banned else None,
        "banned_reason": (clean_reason or "Suspended by Super Admin") if body.is_banned else None,
        "banned_by": user.user_id if body.is_banned else None,
    }

    updated = await supabase.update(
        "profiles",
        match_params={"id": f"eq.{target_user_id}"},
        payload=payload,
        access_token=user.access_token,
        use_service_role=bool(settings.supabase_service_role_key),
    )
    if not updated:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

    # Enforce permanent ban/unban at Supabase GoTrue auth.users layer over HTTPS
    if settings.supabase_service_role_key:
        try:
            await supabase.admin_update_user(
                target_user_id,
                {"ban_duration": "876000h" if body.is_banned else "none"},
            )
        except Exception:
            pass
    elif settings.database_url:
        try:
            conn = psycopg2.connect(settings.database_url, sslmode="require")
            try:
                cur = conn.cursor()
                if body.is_banned:
                    cur.execute(
                        "UPDATE auth.users SET banned_until = TIMESTAMPTZ '2999-12-31 23:59:59+00' WHERE id = %s",
                        (target_user_id,),
                    )
                else:
                    cur.execute(
                        "UPDATE auth.users SET banned_until = NULL WHERE id = %s",
                        (target_user_id,),
                    )
                conn.commit()
            finally:
                conn.close()
        except Exception:
            pass

    try:
        await supabase.insert(
            "admin_audit_logs",
            {
                "admin_id": user.user_id,
                "action": "ban_user" if body.is_banned else "uplift_ban",
                "table_name": "profiles",
                "record_id": target_user_id,
                "details": {"is_banned": body.is_banned, "reason": clean_reason if body.is_banned else ""},
            },
            access_token=user.access_token,
            use_service_role=bool(settings.supabase_service_role_key),
        )
    except Exception:
        pass

    return updated[0]


@router.get("/audit-logs")
async def list_admin_audit_logs(
    auth_ctx: tuple[AuthenticatedUser, dict] = Depends(_require_admin_panel_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    user, profile = auth_ctx
    if profile.get("role") not in ("admin", "super_admin"):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Administrator role required.")
    rows = await supabase.select(
        "admin_audit_logs",
        params={"select": "*", "order": "created_at.desc", "limit": "100"},
        access_token=user.access_token,
    )
    return {"logs": rows}
