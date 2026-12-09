"""Farmer dashboard summary endpoint."""

from fastapi import APIRouter, Depends

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.services.weather_service import WeatherService

router = APIRouter(prefix="/api/v1/dashboard", tags=["Dashboard"])


@router.get("")
async def get_dashboard(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    profiles = await supabase.select(
        "profiles",
        params={"id": f"eq.{user.user_id}", "select": "*"},
        access_token=user.access_token,
    )
    farmer_profiles = await supabase.select(
        "farmer_profiles",
        params={"id": f"eq.{user.user_id}", "select": "*"},
        access_token=user.access_token,
    )
    profile = profiles[0] if profiles else {}
    fp = farmer_profiles[0] if farmer_profiles else {}
    full_name = profile.get("full_name") or (user.raw_user.get("user_metadata") or {}).get("full_name") or "Farmer"
    first_name = full_name.strip().split()[0]

    district = fp.get("district") or ""
    state = fp.get("state") or ""
    location_str = ", ".join([p for p in [district, state] if p]) or "Mumbai, Maharashtra"

    weather_svc = WeatherService(settings)
    weather = await weather_svc.get_current_weather(district or location_str)
    if weather.available and district and state:
        weather.location = f"{district}, {state}"

    crops = await supabase.select(
        "farmer_crops",
        params={"farmer_id": f"eq.{user.user_id}", "select": "id,custom_crop_name,status", "order": "created_at.desc"},
        access_token=user.access_token,
    )
    advisories = await supabase.select(
        "farming_advisories",
        params={
            "farmer_id": f"eq.{user.user_id}",
            "select": "id,crop_name,problem_category,created_at",
            "order": "created_at.desc",
            "limit": "3",
        },
        access_token=user.access_token,
    )

    return {
        "greeting": f"Namaste, {first_name}!",
        "farmer_name": full_name,
        "location": location_str,
        "weather": weather.model_dump(),
        "todays_insight": weather.farming_insight or "Check soil moisture before your next irrigation.",
        "crop_count": len(crops),
        "active_crop_count": sum(1 for c in crops if c.get("status") == "active"),
        "recent_advisories": advisories,
    }
