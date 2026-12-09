"""Local climate reference service backed by climate.db and IMD 2025 gridded NetCDF."""

from datetime import date, datetime, timedelta
from functools import lru_cache
from pathlib import Path
import sqlite3
import unicodedata
from typing import Dict, List, Optional, Tuple
import numpy as np
from scipy.io import netcdf_file

DATA_DIR = Path(__file__).resolve().parents[2] / "data"
CLIMATE_DB_PATH = DATA_DIR / "climate.db"
IMD_NC_PATH = DATA_DIR / "RFone_imd_rf_1x1_2025.nc"

STATE_TO_REGION: Dict[str, str] = {
    "maharashtra": "West",
    "gujarat": "West",
    "rajasthan": "West",
    "goa": "West",
    "punjab": "North",
    "haryana": "North",
    "uttar pradesh": "North",
    "uttarakhand": "North",
    "himachal pradesh": "North",
    "jammu and kashmir": "North",
    "delhi": "North",
    "chandigarh": "North",
    "ladakh": "North",
    "madhya pradesh": "Central",
    "chhattisgarh": "Central",
    "karnataka": "South",
    "telangana": "South",
    "andhra pradesh": "South",
    "tamil nadu": "South",
    "kerala": "South",
    "puducherry": "South",
    "bihar": "East",
    "west bengal": "East",
    "odisha": "East",
    "jharkhand": "East",
    "assam": "East",
}

STATE_CENTROIDS: Dict[str, Tuple[float, float]] = {
    "maharashtra": (19.5, 75.5),
    "gujarat": (22.5, 71.5),
    "rajasthan": (26.5, 73.5),
    "madhya pradesh": (23.5, 78.5),
    "punjab": (30.5, 75.5),
    "haryana": (29.5, 76.5),
    "uttar pradesh": (26.5, 80.5),
    "karnataka": (15.5, 75.5),
    "telangana": (17.5, 79.5),
    "andhra pradesh": (15.5, 79.5),
    "tamil nadu": (11.5, 78.5),
    "bihar": (25.5, 85.5),
    "west bengal": (23.5, 87.5),
    "odisha": (20.5, 84.5),
    "kerala": (10.5, 76.5),
}


def _strip_accents(text: str) -> str:
    nfkd = unicodedata.normalize("NFKD", text or "")
    return "".join(ch for ch in nfkd if not unicodedata.combining(ch)).strip().lower()


@lru_cache(maxsize=1)
def _load_state_lookup() -> Dict[str, str]:
    if not CLIMATE_DB_PATH.exists():
        return {}
    conn = sqlite3.connect(f"file:{CLIMATE_DB_PATH}?mode=ro", uri=True)
    try:
        rows = conn.execute("SELECT DISTINCT state FROM rainfall_lpa").fetchall()
        return {_strip_accents(r[0]): r[0] for r in rows}
    finally:
        conn.close()


@lru_cache(maxsize=1)
def _load_imd_2025_grid() -> Optional[Tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray]]:
    if not IMD_NC_PATH.exists():
        return None
    with netcdf_file(str(IMD_NC_PATH), "r", mmap=False) as nc:
        lats = np.array(nc.variables["LATITUDE"][:], dtype=float)
        lons = np.array(nc.variables["LONGITUDE"][:], dtype=float)
        times = np.array(nc.variables["TIME"][:], dtype=float)
        rain = np.array(nc.variables["RAINFALL"][:], dtype=float)
    return lats, lons, times, rain


class ClimateDataService:
    """Provides historical Indian rainfall, LPA normals, IMD 2025 grid data, and regional NDVI."""

    def resolve_state(self, location_or_state: str) -> Optional[str]:
        lookup = _load_state_lookup()
        if not lookup:
            return None
        cleaned = _strip_accents(location_or_state)
        if cleaned in lookup:
            return lookup[cleaned]
        for key, canonical in lookup.items():
            if key in cleaned:
                return canonical
        return None

    def get_monthly_lpa_mm(self, state_or_location: str, month: Optional[int] = None) -> Optional[float]:
        if not CLIMATE_DB_PATH.exists():
            return None
        db_state = self.resolve_state(state_or_location)
        if not db_state:
            return None
        target_month = month or date.today().month
        conn = sqlite3.connect(f"file:{CLIMATE_DB_PATH}?mode=ro", uri=True)
        try:
            row = conn.execute(
                "SELECT lpa_mm FROM rainfall_lpa WHERE state = ? AND month = ?",
                (db_state, target_month),
            ).fetchone()
            return round(float(row[0]), 1) if row else None
        finally:
            conn.close()

    def get_historical_weekly_rainfall(self, state_or_location: str, days: int = 30) -> List[dict]:
        """Returns latest available weekly historical rainfall points from climate.db."""
        if not CLIMATE_DB_PATH.exists():
            return []
        db_state = self.resolve_state(state_or_location)
        if not db_state:
            return []
        limit = max(4, min(14, round(days / 7)))
        conn = sqlite3.connect(f"file:{CLIMATE_DB_PATH}?mode=ro", uri=True)
        try:
            rows = conn.execute(
                """
                SELECT start_date, rainfall_mm
                FROM weekly_rainfall
                WHERE state = ?
                ORDER BY start_date DESC
                LIMIT ?
                """,
                (db_state, limit),
            ).fetchall()
            points = []
            for start_str, rf in reversed(rows):
                dt = datetime.strptime(start_str, "%Y-%m-%d")
                points.append({"label": dt.strftime("%b %d"), "date": start_str, "rainfall_mm": round(float(rf), 1)})
            return points
        finally:
            conn.close()

    def get_latest_ndvi(self, state_or_location: str) -> Optional[dict]:
        if not CLIMATE_DB_PATH.exists():
            return None
        norm = _strip_accents(state_or_location)
        region = "West"
        for k, reg in STATE_TO_REGION.items():
            if k in norm:
                region = reg
                break
        conn = sqlite3.connect(f"file:{CLIMATE_DB_PATH}?mode=ro", uri=True)
        try:
            row = conn.execute(
                """
                SELECT region, composite_start, composite_end, mean_ndvi, ndvi_anomaly
                FROM ndvi_regional
                WHERE region = ?
                ORDER BY composite_end DESC
                LIMIT 1
                """,
                (region,),
            ).fetchone()
            if not row:
                return None
            return {
                "region": row[0],
                "composite_start": row[1],
                "composite_end": row[2],
                "mean_ndvi": round(float(row[3]), 3),
                "ndvi_anomaly": round(float(row[4]), 3) if row[4] is not None else None,
            }
        finally:
            conn.close()

    def get_imd_2025_summary(self, state_or_location: str) -> Optional[dict]:
        grid = _load_imd_2025_grid()
        if grid is None:
            return None
        lats, lons, times, rain = grid
        norm = _strip_accents(state_or_location)
        lat_target, lon_target = (19.5, 75.5)
        for st, coords in STATE_CENTROIDS.items():
            if st in norm:
                lat_target, lon_target = coords
                break

        lat_idx = int(np.argmin(np.abs(lats - lat_target)))
        lon_idx = int(np.argmin(np.abs(lons - lon_target)))
        series = rain[:, lat_idx, lon_idx]
        valid = series[series >= 0]
        if valid.size == 0:
            return None

        base = datetime(1900, 12, 31)
        start_dt = (base + timedelta(days=float(times[0]))).strftime("%Y-%m-%d")
        end_dt = (base + timedelta(days=float(times[-1]))).strftime("%Y-%m-%d")

        return {
            "grid_lat": float(lats[lat_idx]),
            "grid_lon": float(lons[lon_idx]),
            "year": 2025,
            "date_range": f"{start_dt} to {end_dt}",
            "annual_total_mm": round(float(np.sum(valid)), 1),
            "rainy_days_count": int(np.sum(valid >= 2.5)),
            "max_daily_mm": round(float(np.max(valid)), 1),
            "source": "IMD 1°x1° Gridded Rainfall (2025)",
        }

    def get_climate_summary(self, state_or_location: str, days: int = 30) -> dict:
        db_state = self.resolve_state(state_or_location) or state_or_location
        return {
            "state": db_state,
            "current_month_lpa_mm": self.get_monthly_lpa_mm(state_or_location),
            "weekly_rainfall_history": self.get_historical_weekly_rainfall(state_or_location, days=days),
            "regional_ndvi": self.get_latest_ndvi(state_or_location),
            "imd_2025_grid": self.get_imd_2025_summary(state_or_location),
        }
