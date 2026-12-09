"""Weather and dashboard schemas."""

from typing import Optional
from pydantic import BaseModel


class CurrentWeatherResponse(BaseModel):
    available: bool
    configuration_required: bool = False
    location: str
    temperature_c: Optional[float] = None
    condition: str = ""
    humidity_percent: Optional[int] = None
    rainfall_mm: Optional[float] = None
    wind_speed_ms: Optional[float] = None
    icon_code: str = ""
    message: str = ""
    farming_insight: str = ""
