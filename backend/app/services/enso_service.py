"""Seasonal ENSO outlook fetched from NOAA Climate Prediction Center (CPC)."""

from datetime import datetime, timedelta, timezone
from typing import Optional
import httpx

from app.core.config import Settings
from app.schemas.crops import EnsoOutlook

_ENSO_CACHE: Optional[tuple[datetime, EnsoOutlook]] = None
_CACHE_TTL = timedelta(hours=6)

SEASON_LABELS = {
    "DJF": "Dec–Feb",
    "JFM": "Jan–Mar",
    "FMA": "Feb–Apr",
    "MAM": "Mar–May",
    "AMJ": "Apr–Jun",
    "MJJ": "May–Jul",
    "JJA": "Jun–Aug",
    "JAS": "Jul–Sep",
    "ASO": "Aug–Oct",
    "SON": "Sep–Nov",
    "OND": "Oct–Dec",
    "NDJ": "Nov–Jan",
}


class EnsoService:
    """Fetches Oceanic Niño Index (ONI) from NOAA CPC as an independent climate source."""

    def __init__(self, settings: Settings):
        self.settings = settings

    async def get_seasonal_outlook(self) -> EnsoOutlook:
        global _ENSO_CACHE
        now = datetime.now(timezone.utc)
        if _ENSO_CACHE and (now - _ENSO_CACHE[0]) < _CACHE_TTL:
            return _ENSO_CACHE[1]

        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                resp = await client.get(self.settings.noaa_enso_url)
            resp.raise_for_status()
            lines = [line.strip() for line in resp.text.splitlines() if line.strip()]
            # Expected columns: SEAS  YR   TOTAL   ANOM
            latest = None
            for line in reversed(lines):
                parts = line.split()
                if len(parts) >= 4 and parts[1].isdigit():
                    try:
                        anom = float(parts[3])
                        latest = (parts[0], parts[1], anom)
                        break
                    except ValueError:
                        continue

            if not latest:
                raise ValueError("Unable to parse NOAA ONI feed")

            seas, year, anom = latest
            if anom >= 0.5:
                status = "El Niño"
                summary = f"Warm-phase ENSO conditions (ONI {anom:+.2f}°C); plan moisture conservation and heat-stress checks."
            elif anom <= -0.5:
                status = "La Niña"
                summary = f"Cool-phase ENSO conditions (ONI {anom:+.2f}°C); monitor regional rainfall and drainage readiness."
            else:
                status = "Neutral"
                summary = "Normal conditions likely this season."

            season_pretty = SEASON_LABELS.get(seas, seas)
            outlook = EnsoOutlook(
                status=status,
                summary=summary,
                source="NOAA CPC",
                updated=f"{season_pretty} {year}",
                oni_value=anom,
                is_live=True,
            )
            _ENSO_CACHE = (now, outlook)
            return outlook
        except Exception:
            return EnsoOutlook(
                status="Unavailable",
                summary="NOAA CPC seasonal ENSO feed could not be reached from this environment.",
                source="NOAA CPC",
                updated="Unavailable",
                oni_value=None,
                is_live=False,
            )
