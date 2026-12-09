"""Crop management and analytics schemas."""

from datetime import date
from typing import List, Optional
from pydantic import BaseModel, Field


class CropCreateRequest(BaseModel):
    crop_name: str = Field(..., min_length=2, max_length=60)
    location: str = Field(..., min_length=2, max_length=120)
    state: str = Field(default="", max_length=80)
    district: str = Field(default="", max_length=80)
    sowing_date: date
    expected_duration_days: Optional[int] = Field(default=None, ge=30, le=730)
    status: str = Field(default="Growing", pattern="^(Growing|Harvested|Planned)$")
    notes: str = Field(default="", max_length=500)


class CropUpdateRequest(BaseModel):
    location: Optional[str] = Field(default=None, min_length=2, max_length=120)
    sowing_date: Optional[date] = None
    expected_duration_days: Optional[int] = Field(default=None, ge=30, le=730)
    status: Optional[str] = Field(default=None, pattern="^(Growing|Harvested|Planned)$")
    notes: Optional[str] = Field(default=None, max_length=500)


class CropItem(BaseModel):
    id: str
    crop_name: str
    location: str
    state: str = ""
    district: str = ""
    sowing_date: date
    expected_harvest_date: date
    expected_duration_days: int
    crop_age_days: int
    estimated_progress_percent: int
    estimated_growth_stage: str
    status: str
    notes: str = ""
    is_estimated: bool = True


class WeatherTrendPoint(BaseModel):
    label: str
    temperature_c: float
    humidity_percent: float
    rainfall_mm: float


class TemperatureSuitability(BaseModel):
    current_temp_c: Optional[float] = None
    suitable_min_c: float
    suitable_max_c: float
    status: str  # Within Range | Below Optimal | Above Optimal | Unavailable
    note: str


class EnsoOutlook(BaseModel):
    status: str  # Neutral | El Niño | La Niña | Unavailable
    summary: str
    source: str
    updated: str
    oni_value: Optional[float] = None
    is_live: bool = False


class CropAnalyticsResponse(BaseModel):
    crop: CropItem
    progress_disclaimer: str
    weather_timeframe_days: int
    weather_available: bool
    weather_status_message: str = ""
    current_temp_c: Optional[float] = None
    current_humidity_percent: Optional[float] = None
    current_rainfall_mm: Optional[float] = None
    weather_location: str
    weather_trend: List[WeatherTrendPoint]
    weather_data_note: str
    temperature_suitability: TemperatureSuitability
    enso_outlook: EnsoOutlook
    climate_reference: Optional[dict] = None
    recent_advisories: List[dict]
