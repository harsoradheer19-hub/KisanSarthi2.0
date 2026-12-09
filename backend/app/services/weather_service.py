"""OpenWeatherMap live weather and forecast service."""

from datetime import datetime
from typing import Dict, List, Tuple
import httpx

from app.core.config import Settings
from app.schemas.crops import WeatherTrendPoint
from app.schemas.weather import CurrentWeatherResponse


class WeatherService:
    """Fetches real-time weather and multi-day forecast from OpenWeatherMap."""

    BASE_URL = "https://api.openweathermap.org/data/2.5"

    def __init__(self, settings: Settings):
        self.settings = settings

    async def get_current_weather(self, location: str) -> CurrentWeatherResponse:
        clean_location = (location or "Mumbai, IN").strip()
        if not self.settings.is_weather_configured:
            return CurrentWeatherResponse(
                available=False,
                configuration_required=True,
                location=clean_location,
                message="OpenWeatherMap API key is not configured on the backend.",
                farming_insight="Check soil moisture before your next irrigation.",
            )

        query = clean_location if "," in clean_location else f"{clean_location},IN"
        params = {
            "q": query,
            "appid": self.settings.openweathermap_api_key,
            "units": self.settings.openweathermap_units,
        }
        try:
            async with httpx.AsyncClient(timeout=12.0) as client:
                resp = await client.get(f"{self.BASE_URL}/weather", params=params)
            if resp.status_code != 200:
                return CurrentWeatherResponse(
                    available=False,
                    configuration_required=False,
                    location=clean_location,
                    message=f"Could not fetch weather for '{clean_location}' (status {resp.status_code}).",
                    farming_insight="Check soil moisture before your next irrigation.",
                )
            data = resp.json()
            main = data.get("main", {})
            weather_list = data.get("weather") or [{}]
            wind = data.get("wind", {})
            rain = data.get("rain", {})
            temp_c = float(main.get("temp")) if main.get("temp") is not None else None
            humidity = int(main.get("humidity")) if main.get("humidity") is not None else None
            rain_mm = float(rain.get("1h") or rain.get("3h") or 0.0)
            condition = str(weather_list[0].get("description") or weather_list[0].get("main") or "Clear").title()
            city_name = data.get("name") or clean_location

            return CurrentWeatherResponse(
                available=True,
                configuration_required=False,
                location=city_name if "," in clean_location else f"{city_name}",
                temperature_c=round(temp_c, 1) if temp_c is not None else None,
                condition=condition,
                humidity_percent=humidity,
                rainfall_mm=round(rain_mm, 1),
                wind_speed_ms=float(wind.get("speed")) if wind.get("speed") is not None else None,
                icon_code=str(weather_list[0].get("icon") or ""),
                message="",
                farming_insight=self._derive_farming_insight(temp_c, humidity, rain_mm),
            )
        except Exception as exc:
            return CurrentWeatherResponse(
                available=False,
                configuration_required=False,
                location=clean_location,
                message=f"Weather service temporarily unreachable: {exc}",
                farming_insight="Check soil moisture before your next irrigation.",
            )

    async def get_weather_trend(self, location: str, days: int = 7) -> Tuple[List[WeatherTrendPoint], str]:
        """Fetches forecast trend points from OpenWeatherMap 5-day/3-hour API."""
        if not self.settings.is_weather_configured:
            return [], "Configure OPENWEATHERMAP_API_KEY to load live temperature, humidity, and rainfall trends."

        clean_location = (location or "Mumbai, IN").strip()
        query = clean_location if "," in clean_location else f"{clean_location},IN"
        params = {
            "q": query,
            "appid": self.settings.openweathermap_api_key,
            "units": self.settings.openweathermap_units,
        }
        try:
            async with httpx.AsyncClient(timeout=12.0) as client:
                resp = await client.get(f"{self.BASE_URL}/forecast", params=params)
            if resp.status_code != 200:
                return [], "Live forecast trend unavailable for this location."

            data = resp.json()
            buckets: Dict[str, List[dict]] = {}
            for item in data.get("list", []):
                dt_txt = item.get("dt_txt", "")
                day_key = dt_txt.split(" ")[0]
                if day_key:
                    buckets.setdefault(day_key, []).append(item)

            points: List[WeatherTrendPoint] = []
            for day_key in sorted(buckets.keys())[: min(days, 7)]:
                entries = buckets[day_key]
                avg_temp = sum(e["main"]["temp"] for e in entries) / len(entries)
                avg_hum = sum(e["main"]["humidity"] for e in entries) / len(entries)
                total_rain = sum(float(e.get("rain", {}).get("3h", 0.0)) for e in entries)
                dt_obj = datetime.strptime(day_key, "%Y-%m-%d")
                points.append(
                    WeatherTrendPoint(
                        label=dt_obj.strftime("%b %d"),
                        temperature_c=round(avg_temp, 1),
                        humidity_percent=round(avg_hum, 1),
                        rainfall_mm=round(total_rain, 1),
                    )
                )
            note = (
                "Live 5-day forecast summary from OpenWeatherMap."
                if days <= 7
                else "OpenWeatherMap free tier provides up to 5-day forecast trends; extended 30/90-day history requires historical weather subscription."
            )
            return points, note
        except Exception:
            return [], "Unable to retrieve OpenWeatherMap forecast trend right now."

    @staticmethod
    def _derive_farming_insight(temp_c: float | None, humidity: int | None, rain_mm: float) -> str:
        if rain_mm >= 5.0:
            return "Rainfall detected — pause irrigation and inspect field drainage to avoid waterlogging."
        if humidity is not None and humidity >= 80:
            return "High humidity today — inspect lower leaves for early fungal spots and ensure good airflow."
        if temp_c is not None and temp_c >= 36:
            return "Warm conditions today — irrigate during early morning or evening to reduce evaporation loss."
        return "Check soil moisture before your next irrigation."
