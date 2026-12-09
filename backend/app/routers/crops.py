"""Crop master catalog, farmer registered crops, and crop analytics endpoints."""

from datetime import timedelta
from typing import List
from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.crops import (
    CropAnalyticsResponse,
    CropCreateRequest,
    CropItem,
    CropUpdateRequest,
    WeatherTrendPoint,
)
from app.services.climate_data_service import ClimateDataService
from app.services.crop_reference import (
    build_crop_item,
    evaluate_temperature_suitability,
    get_crop_reference,
)
from app.services.enso_service import EnsoService
from app.services.weather_service import WeatherService

router = APIRouter(tags=["Your Crop"])

STATUS_TO_DB = {"Growing": "active", "Harvested": "completed", "Planned": "planned"}
STATUS_FROM_DB = {"active": "Growing", "completed": "Harvested", "planned": "Planned", "archived": "Harvested"}


def _adapt_farmer_crop_row(row: dict) -> dict:
    crop_meta = row.get("crops") if isinstance(row.get("crops"), dict) else {}
    crop_name = row.get("custom_crop_name") or crop_meta.get("crop_name") or "Crop"
    state = row.get("state") or ""
    district = row.get("district") or ""
    village = row.get("village") or ""
    location = ", ".join([p for p in [district or village, state] if p]) or "India"
    default_dur, _, _, _ = get_crop_reference(crop_name)
    dur = crop_meta.get("crop_duration_days") or default_dur
    if row.get("sowing_date") and row.get("expected_harvest_date"):
        try:
            from datetime import date
            s = date.fromisoformat(str(row["sowing_date"]))
            h = date.fromisoformat(str(row["expected_harvest_date"]))
            diff = (h - s).days
            if diff > 0:
                dur = diff
        except Exception:
            pass
    return {
        "id": str(row["id"]),
        "crop_name": crop_name,
        "location": location,
        "state": state,
        "district": district,
        "sowing_date": row["sowing_date"],
        "expected_duration_days": dur,
        "status": STATUS_FROM_DB.get(row.get("status", "active"), "Growing"),
        "notes": row.get("notes") or "",
    }


@router.get("/api/crops")
async def list_master_crops(
    supabase: SupabaseClient = Depends(get_supabase),
):
    return await supabase.select(
        "crops",
        params={"is_active": "eq.true", "select": "*", "order": "crop_name.asc"},
    )


@router.get("/api/v1/crops", response_model=List[CropItem])
@router.get("/api/farmer/crops", response_model=List[CropItem])
async def list_crops(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "farmer_crops",
        params={"farmer_id": f"eq.{user.user_id}", "select": "*,crops(crop_name,crop_duration_days)", "order": "created_at.desc"},
        access_token=user.access_token,
    )
    return [build_crop_item(_adapt_farmer_crop_row(r)) for r in rows]


@router.post("/api/v1/crops", response_model=CropItem, status_code=status.HTTP_201_CREATED)
@router.post("/api/farmer/crops", response_model=CropItem, status_code=status.HTTP_201_CREATED)
async def create_crop(
    body: CropCreateRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    default_duration, _, _, _ = get_crop_reference(body.crop_name)
    dur = body.expected_duration_days or default_duration
    harvest_dt = body.sowing_date + timedelta(days=dur)

    crop_matches = await supabase.select(
        "crops",
        params={"crop_name": f"ilike.{body.crop_name.strip()}", "select": "id,crop_name"},
        access_token=user.access_token,
    )
    crop_id = crop_matches[0]["id"] if crop_matches else None

    payload = {
        "farmer_id": user.user_id,
        "crop_id": crop_id,
        "custom_crop_name": body.crop_name.strip(),
        "state": body.state.strip() or (body.location.split(",")[-1].strip() if "," in body.location else ""),
        "district": body.district.strip() or body.location.split(",")[0].strip(),
        "sowing_date": body.sowing_date.isoformat(),
        "expected_harvest_date": harvest_dt.isoformat(),
        "growth_stage": "vegetative" if body.status == "Growing" else ("completed" if body.status == "Harvested" else "preparation"),
        "status": STATUS_TO_DB.get(body.status, "active"),
        "notes": body.notes.strip(),
    }
    row = await supabase.insert("farmer_crops", payload, access_token=user.access_token)
    return build_crop_item(_adapt_farmer_crop_row(row))


@router.patch("/api/v1/crops/{crop_id}", response_model=CropItem)
@router.put("/api/farmer/crops/{crop_id}", response_model=CropItem)
async def update_crop(
    crop_id: str,
    body: CropUpdateRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    payload = {}
    if body.location is not None:
        parts = [p.strip() for p in body.location.split(",")]
        payload["district"] = parts[0]
        if len(parts) > 1:
            payload["state"] = parts[-1]
    if body.sowing_date is not None:
        payload["sowing_date"] = body.sowing_date.isoformat()
    if body.status is not None:
        payload["status"] = STATUS_TO_DB.get(body.status, "active")
    if body.notes is not None:
        payload["notes"] = body.notes
    if not payload:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="No fields to update.")

    rows = await supabase.update(
        "farmer_crops",
        match_params={"id": f"eq.{crop_id}", "farmer_id": f"eq.{user.user_id}"},
        payload=payload,
        access_token=user.access_token,
    )
    if not rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Crop not found.")
    return build_crop_item(_adapt_farmer_crop_row(rows[0]))


@router.delete("/api/v1/crops/{crop_id}", status_code=status.HTTP_204_NO_CONTENT)
@router.delete("/api/farmer/crops/{crop_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_crop(
    crop_id: str,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    await supabase.delete(
        "farmer_crops",
        match_params={"id": f"eq.{crop_id}", "farmer_id": f"eq.{user.user_id}"},
        access_token=user.access_token,
    )


@router.get("/api/v1/crops/activity")
async def get_recent_crop_activity(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    advisories = await supabase.select(
        "farming_advisories",
        params={
            "farmer_id": f"eq.{user.user_id}",
            "select": "id,farmer_crop_id,crop_name,problem_category,created_at",
            "order": "created_at.desc",
            "limit": "10",
        },
        access_token=user.access_token,
    )
    mapped = [
        {
            "id": a["id"],
            "crop_id": a.get("farmer_crop_id"),
            "crop_name": a.get("crop_name"),
            "problem_type": a.get("problem_category") or "Advisory",
            "created_at": a.get("created_at"),
        }
        for a in advisories
    ]
    return {"activities": mapped}


@router.get("/api/v1/crops/{crop_id}/analytics", response_model=CropAnalyticsResponse)
async def get_crop_analytics(
    crop_id: str,
    days: int = Query(default=7, ge=7, le=90),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    rows = await supabase.select(
        "farmer_crops",
        params={"id": f"eq.{crop_id}", "farmer_id": f"eq.{user.user_id}", "select": "*,crops(crop_name,crop_duration_days)"},
        access_token=user.access_token,
    )
    if not rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Crop not found.")

    crop = build_crop_item(_adapt_farmer_crop_row(rows[0]))
    weather_query = crop.district or crop.location.split(",")[0].strip() or "Mumbai"
    weather_svc = WeatherService(settings)
    current_weather = await weather_svc.get_current_weather(weather_query)
    trend_points, trend_note = await weather_svc.get_weather_trend(weather_query, days=days)

    temp_suitability = evaluate_temperature_suitability(crop.crop_name, current_weather.temperature_c)
    enso = await EnsoService(settings).get_seasonal_outlook()

    climate_svc = ClimateDataService()
    climate_ref = climate_svc.get_climate_summary(crop.state or crop.location, days=days)
    if days > 7 and climate_ref.get("weekly_rainfall_history"):
        base_temp = current_weather.temperature_c if current_weather.temperature_c is not None else 0.0
        base_hum = float(current_weather.humidity_percent) if current_weather.humidity_percent is not None else 0.0
        trend_points = [
            WeatherTrendPoint(
                label=pt["label"],
                temperature_c=base_temp,
                humidity_percent=base_hum,
                rainfall_mm=pt["rainfall_mm"],
            )
            for pt in climate_ref["weekly_rainfall_history"]
        ]
        trend_note = (
            f"Historical {days}-day weekly rainfall trend from IMD/climate.db for {climate_ref['state']}; "
            "live temperature & humidity shown from current OpenWeatherMap reading."
        )

    advisories = await supabase.select(
        "farming_advisories",
        params={
            "farmer_id": f"eq.{user.user_id}",
            "crop_name": f"eq.{crop.crop_name}",
            "select": "id,crop_name,problem_category,problem_duration,created_at",
            "order": "created_at.desc",
            "limit": "5",
        },
        access_token=user.access_token,
    )
    mapped_adv = [
        {
            "id": a["id"],
            "crop_name": a.get("crop_name"),
            "problem_type": a.get("problem_category") or "Advisory",
            "duration": a.get("problem_duration") or "",
            "created_at": a.get("created_at"),
        }
        for a in advisories
    ]

    return CropAnalyticsResponse(
        crop=crop,
        progress_disclaimer="Estimated growth progress and stage calculated from sowing date and reference crop duration (not a biological field measurement).",
        weather_timeframe_days=days,
        weather_available=current_weather.available,
        weather_status_message=current_weather.message,
        current_temp_c=current_weather.temperature_c,
        current_humidity_percent=current_weather.humidity_percent,
        current_rainfall_mm=current_weather.rainfall_mm,
        weather_location=crop.district or crop.location,
        weather_trend=trend_points,
        weather_data_note=trend_note,
        temperature_suitability=temp_suitability,
        enso_outlook=enso,
        climate_reference=climate_ref,
        recent_advisories=mapped_adv,
    )
