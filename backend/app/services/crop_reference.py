"""Agronomic reference data for crop cycle estimates and temperature suitability.

All growth stages, durations, and temperature ranges are reference estimates,
not direct field or biological measurements.
"""

from datetime import date, timedelta
from typing import Dict, Tuple
from app.schemas.crops import CropItem, TemperatureSuitability

# (default_duration_days, suitable_min_c, suitable_max_c, vegetative_label)
CROP_REFERENCE_TABLE: Dict[str, Tuple[int, float, float, str]] = {
    "cotton": (150, 20.0, 32.0, "Vegetative"),
    "rice": (130, 20.0, 35.0, "Tillering"),
    "wheat": (125, 12.0, 25.0, "Tillering"),
    "sugarcane": (330, 20.0, 34.0, "Vegetative"),
    "soybean": (105, 20.0, 30.0, "Vegetative"),
    "tomato": (95, 18.0, 29.0, "Early Growth"),
    "onion": (120, 13.0, 28.0, "Vegetative"),
    "groundnut": (115, 22.0, 32.0, "Pegging / Vegetative"),
    "maize": (110, 18.0, 32.0, "Vegetative"),
}


def get_crop_reference(crop_name: str) -> Tuple[int, float, float, str]:
    key = crop_name.strip().lower()
    return CROP_REFERENCE_TABLE.get(key, (120, 18.0, 32.0, "Vegetative"))


def estimate_growth_stage(progress_pct: int, vegetative_label: str, status: str) -> str:
    if status == "Harvested":
        return "Harvested"
    if status == "Planned" or progress_pct <= 0:
        return "Pre-Sowing / Planned"
    if progress_pct < 15:
        return "Germination"
    if progress_pct < 35:
        return "Early Growth"
    if progress_pct < 65:
        return vegetative_label
    if progress_pct < 88:
        return "Flowering / Fruiting"
    return "Maturity / Harvest Ready"


def build_crop_item(row: dict) -> CropItem:
    crop_name = row["crop_name"]
    default_duration, _, _, veg_label = get_crop_reference(crop_name)
    sowing_raw = row["sowing_date"]
    sowing_dt = date.fromisoformat(sowing_raw) if isinstance(sowing_raw, str) else sowing_raw
    duration_days = int(row.get("expected_duration_days") or default_duration)
    status = row.get("status") or "Growing"

    today = date.today()
    age_days = max(0, (today - sowing_dt).days)
    progress = 100 if status == "Harvested" else min(100, max(0, round((age_days / duration_days) * 100)))
    harvest_dt = sowing_dt + timedelta(days=duration_days)
    stage = estimate_growth_stage(progress, veg_label, status)

    return CropItem(
        id=str(row["id"]),
        crop_name=crop_name,
        location=row.get("location") or "",
        state=row.get("state") or "",
        district=row.get("district") or "",
        sowing_date=sowing_dt,
        expected_harvest_date=harvest_dt,
        expected_duration_days=duration_days,
        crop_age_days=age_days,
        estimated_progress_percent=progress,
        estimated_growth_stage=stage,
        status=status,
        notes=row.get("notes") or "",
        is_estimated=True,
    )


def evaluate_temperature_suitability(crop_name: str, current_temp_c: float | None) -> TemperatureSuitability:
    _, min_c, max_c, _ = get_crop_reference(crop_name)
    if current_temp_c is None:
        return TemperatureSuitability(
            current_temp_c=None,
            suitable_min_c=min_c,
            suitable_max_c=max_c,
            status="Unavailable",
            note="Live temperature unavailable. Reference range shown for planning.",
        )
    if current_temp_c < min_c:
        status_text = "Below Optimal"
        note = f"Current temperature ({current_temp_c:.0f}°C) is below the reference range ({min_c:.0f}°C–{max_c:.0f}°C) for {crop_name}."
    elif current_temp_c > max_c:
        status_text = "Above Optimal"
        note = f"Current temperature ({current_temp_c:.0f}°C) exceeds the reference range ({min_c:.0f}°C–{max_c:.0f}°C) for {crop_name}; monitor soil moisture."
    else:
        status_text = "Within Range"
        note = "Temperature suitability is evaluated using crop-specific reference ranges."

    return TemperatureSuitability(
        current_temp_c=round(current_temp_c, 1),
        suitable_min_c=min_c,
        suitable_max_c=max_c,
        status=status_text,
        note=note,
    )
