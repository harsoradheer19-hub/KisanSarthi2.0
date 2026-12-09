"""Agricultural reference datasets, crop recommendations, production analytics, soil, fertilizer, and dataset admin routes."""

from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field

from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient

router = APIRouter(tags=["Agricultural Datasets & Analytics"])


class CropRecommendationQuery(BaseModel):
    nitrogen: Optional[float] = Field(default=None, ge=0, le=500)
    phosphorus: Optional[float] = Field(default=None, ge=0, le=500)
    potassium: Optional[float] = Field(default=None, ge=0, le=500)
    temperature: Optional[float] = Field(default=None, ge=-10, le=60)
    humidity: Optional[float] = Field(default=None, ge=0, le=100)
    soil_ph: Optional[float] = Field(default=None, ge=0, le=14)
    rainfall_mm: Optional[float] = Field(default=None, ge=0, le=10000)
    limit: int = Field(default=5, ge=1, le=20)


@router.post("/api/crop-recommendation")
async def recommend_crops(
    body: CropRecommendationQuery,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "crop_recommendation_data",
        params={"select": "*", "limit": "2500"},
        access_token=user.access_token,
    )
    if not rows:
        return {"recommendations": [], "note": "No benchmark crop recommendation records found."}

    # Distance scoring against curated benchmark entries (no unvalidated ML claim)
    grouped: dict[str, list[float]] = {}
    for r in rows:
        dist = 0.0
        comps = 0
        for field, scale in [
            ("nitrogen", 100.0),
            ("phosphorus", 100.0),
            ("potassium", 100.0),
            ("temperature", 25.0),
            ("humidity", 50.0),
            ("soil_ph", 4.0),
            ("rainfall_mm", 200.0),
        ]:
            target = getattr(body, field)
            val = r.get(field)
            if target is not None and val is not None:
                dist += ((float(val) - float(target)) / scale) ** 2
                comps += 1
        score = dist / max(1, comps)
        grouped.setdefault(r["recommended_crop"], []).append(score)

    ranked = sorted(
        (
            {
                "crop": crop,
                "mean_distance": round(sum(vals) / len(vals), 4),
                "benchmark_samples": len(vals),
            }
            for crop, vals in grouped.items()
        ),
        key=lambda x: x["mean_distance"],
    )[: body.limit]

    return {
        "recommendations": ranked,
        "disclaimer": "Matched against curated benchmark dataset rows (not farm-specific agronomic testing).",
    }


@router.get("/api/crop-recommendation/history")
async def recommendation_history(
    crop: Optional[str] = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"select": "*", "limit": "50"}
    if crop:
        params["recommended_crop"] = f"ilike.{crop.strip()}"
    rows = await supabase.select("crop_recommendation_data", params=params, access_token=user.access_token)
    return {"records": rows}


@router.get("/api/agriculture/production")
async def get_production(
    state: Optional[str] = Query(default=None),
    crop: Optional[str] = Query(default=None),
    year: Optional[int] = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"select": "*", "order": "crop_year.desc", "limit": str(limit)}
    if state:
        params["state"] = f"ilike.%{state.strip()}%"
    if crop:
        params["crop_name"] = f"ilike.%{crop.strip()}%"
    if year is not None:
        params["crop_year"] = f"eq.{year}"
    rows = await supabase.select("india_crop_production", params=params, access_token=user.access_token)
    return {"records": rows}


@router.get("/api/agriculture/production/district")
async def get_production_by_district(
    state: str = Query(...),
    district: str = Query(...),
    crop: Optional[str] = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {
        "state": f"ilike.%{state.strip()}%",
        "district": f"ilike.%{district.strip()}%",
        "select": "*",
        "order": "crop_year.desc",
        "limit": "100",
    }
    if crop:
        params["crop_name"] = f"ilike.%{crop.strip()}%"
    rows = await supabase.select("india_crop_production", params=params, access_token=user.access_token)
    return {"records": rows}


@router.get("/api/agriculture/production/seasonal")
async def get_production_seasonal(
    season: str = Query(...),
    state: Optional[str] = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"season": f"ilike.%{season.strip()}%", "select": "*", "order": "crop_year.desc", "limit": "100"}
    if state:
        params["state"] = f"ilike.%{state.strip()}%"
    rows = await supabase.select("india_crop_production", params=params, access_token=user.access_token)
    return {"records": rows}


@router.get("/api/agriculture/soil")
async def get_soil_data(
    state: Optional[str] = Query(default=None),
    limit: int = Query(default=50, ge=1, le=200),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"select": "*", "limit": str(limit)}
    if state:
        params["state"] = f"ilike.%{state.strip()}%"
    rows = await supabase.select("district_soil_climate", params=params, access_token=user.access_token)
    return {
        "records": rows,
        "disclaimer": "Historical district-level soil averages (ISRIC SoilGrids / NASA POWER), not current plot-level soil test measurements.",
    }


@router.get("/api/agriculture/soil/district")
async def get_soil_by_district(
    district: str = Query(...),
    state: Optional[str] = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"district": f"ilike.%{district.strip()}%", "select": "*", "limit": "50"}
    if state:
        params["state"] = f"ilike.%{state.strip()}%"
    rows = await supabase.select("district_soil_climate", params=params, access_token=user.access_token)
    return {"records": rows}


@router.get("/api/agriculture/fertilizer-reference")
async def get_fertilizer_reference(
    crop: Optional[str] = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"select": "*", "order": "crop_name.asc"}
    if crop:
        params["crop_name"] = f"ilike.%{crop.strip()}%"
    rows = await supabase.select("fertilizer_reference", params=params, access_token=user.access_token)
    return {"references": rows}


@router.get("/api/admin/datasets")
async def list_datasets(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select("agriculture_dataset_sources", params={"select": "*", "order": "id.asc"}, access_token=user.access_token)
    return {"datasets": rows}


@router.get("/api/admin/datasets/logs")
async def list_dataset_logs(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    prof = await supabase.select("profiles", params={"id": f"eq.{user.user_id}", "select": "role"}, access_token=user.access_token)
    if not prof or prof[0].get("role") not in ("admin", "super_admin"):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Administrator role required.")
    rows = await supabase.select("dataset_import_logs", params={"select": "*", "order": "started_at.desc"}, access_token=user.access_token)
    return {"logs": rows}


@router.post("/api/admin/datasets/import")
async def trigger_dataset_import_info(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    prof = await supabase.select("profiles", params={"id": f"eq.{user.user_id}", "select": "role"}, access_token=user.access_token)
    if not prof or prof[0].get("role") not in ("admin", "super_admin"):
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Administrator role required.")
    return {"message": "Datasets are managed via backend/scripts/import_datasets.py with validated import logging."}
