"""Weather, historical climate, and climate outlook routes."""

import asyncio
from fastapi import APIRouter, Depends, Query

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.crops import EnsoOutlook
from app.schemas.weather import CurrentWeatherResponse
from app.services.climate_data_service import ClimateDataService
from app.services.enso_service import EnsoService
from app.services.weather_service import WeatherService

router = APIRouter(tags=["Weather & Climate"])


@router.get("/api/v1/weather/current", response_model=CurrentWeatherResponse)
@router.get("/api/weather/current", response_model=CurrentWeatherResponse)
async def get_current_weather(
    location: str = Query(default="Mumbai, IN"),
    settings: Settings = Depends(get_settings),
):
    return await WeatherService(settings).get_current_weather(location)


@router.get("/api/v1/weather/enso", response_model=EnsoOutlook)
async def get_enso_outlook(
    settings: Settings = Depends(get_settings),
):
    return await EnsoService(settings).get_seasonal_outlook()


@router.get("/api/v1/weather/climate-summary")
async def get_climate_summary(
    state: str = Query(default="Maharashtra"),
    days: int = Query(default=30, ge=7, le=90),
):
    return ClimateDataService().get_climate_summary(state, days=days)


@router.get("/api/v1/weather/outlook")
async def get_weather_outlook(
    location: str = Query(default="Mumbai, IN"),
    state: str = Query(default="Maharashtra"),
    settings: Settings = Depends(get_settings),
):
    ws = WeatherService(settings)
    current, trend_res, enso = await asyncio.gather(
        ws.get_current_weather(location),
        ws.get_weather_trend(location, days=5),
        EnsoService(settings).get_seasonal_outlook(),
    )
    forecast_points, forecast_note = trend_res
    climate = ClimateDataService().get_climate_summary(state, days=30)
    return {
        "current": current.model_dump(),
        "forecast": [pt.model_dump() for pt in forecast_points],
        "forecast_note": forecast_note,
        "enso": enso.model_dump(),
        "climate_summary": climate,
    }


@router.get("/api/weather/history")
async def get_weather_history(
    state: str | None = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"select": "*", "order": "observed_at.desc", "limit": "50"}
    if state:
        params["state"] = f"ilike.%{state.strip()}%"
    rows = await supabase.select("weather_observations", params=params, access_token=user.access_token)
    return {"observations": rows}
