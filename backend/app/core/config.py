"""Application configuration loaded from environment variables."""

from functools import lru_cache
from pathlib import Path
from typing import List
from pydantic_settings import BaseSettings, SettingsConfigDict

_ENV_FILE = Path(__file__).resolve().parents[2] / ".env"


class Settings(BaseSettings):
    """Server-side configuration for Kisan Sarthi."""

    app_name: str = "Kisan Sarthi API"
    app_env: str = "development"
    cors_origins: str = "*"

    # Supabase
    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_service_role_key: str = ""
    database_url: str = ""

    # AI & Weather APIs (Server-side only)
    groq_api_key: str = ""
    groq_model: str = "openai/gpt-oss-120b"

    gemini_api_key: str = ""
    gemini_model: str = "gemini-3.5-flash-lite"

    openweathermap_api_key: str = ""
    openweathermap_units: str = "metric"

    noaa_enso_url: str = "https://www.cpc.ncep.noaa.gov/data/indices/oni.ascii.txt"

    model_config = SettingsConfigDict(
        env_file=str(_ENV_FILE),
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @property
    def cors_origin_list(self) -> List[str]:
        if self.cors_origins.strip() == "*":
            return ["*"]
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @staticmethod
    def _is_real_value(value: str) -> bool:
        v = (value or "").strip()
        if not v:
            return False
        placeholders = ("your-", "replace-", "changeme", "example")
        return not any(v.lower().startswith(p) for p in placeholders)

    @property
    def is_supabase_configured(self) -> bool:
        return self._is_real_value(self.supabase_url) and self._is_real_value(self.supabase_anon_key)

    @property
    def is_groq_configured(self) -> bool:
        return self._is_real_value(self.groq_api_key)

    @property
    def is_gemini_configured(self) -> bool:
        return self._is_real_value(self.gemini_api_key)

    @property
    def is_weather_configured(self) -> bool:
        return self._is_real_value(self.openweathermap_api_key)


@lru_cache
def get_settings() -> Settings:
    return Settings()
