"""Live integration smoke-check script for Kisan Sarthi (reads backend/.env)."""

import asyncio
import httpx

from app.core.config import get_settings
from app.services.enso_service import EnsoService
from app.services.gemini_service import GeminiVisionService
from app.services.groq_service import GroqAdvisoryService
from app.services.weather_service import WeatherService

# Minimal 1x1 valid PNG bytes for Gemini connectivity check
TINY_PNG = (
    b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01"
    b"\x08\x02\x00\x00\x00\x90wS\xde\x00\x00\x00\x0cIDATx\x9cc\xf8\xcf\xc0"
    b"\x00\x00\x03\x01\x01\x00\xc9\xfe\x92\xef\x00\x00\x00\x00IEND\xaeB`\x82"
)


async def main() -> None:
    s = get_settings()
    print("Config flags:", {
        "supabase": s.is_supabase_configured,
        "groq": s.is_groq_configured,
        "gemini": s.is_gemini_configured,
        "openweathermap": s.is_weather_configured,
    })

    # 1. Supabase REST check
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            r = await client.get(
                f"{s.supabase_url.rstrip('/')}/rest/v1/agri_products?select=id,name&limit=3",
                headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {s.supabase_anon_key}"},
            )
        print("Supabase agri_products:", r.status_code, r.text[:200])
    except Exception as exc:
        print("Supabase check error:", exc)

    # 2. OpenWeatherMap check
    try:
        w = await WeatherService(s).get_current_weather("Nashik")
        print("OpenWeatherMap:", {"available": w.available, "temp_c": w.temperature_c, "cond": w.condition, "msg": w.message})
    except Exception as exc:
        print("OpenWeatherMap error:", exc)

    # 3. NOAA ENSO check
    try:
        enso = await EnsoService(s).get_seasonal_outlook()
        print("NOAA ENSO:", enso.model_dump())
    except Exception as exc:
        print("NOAA ENSO error:", exc)

    # 4. Groq check
    try:
        g = await GroqAdvisoryService(s).generate_advisory(
            crop="Cotton",
            problem="Yellowing Leaves",
            duration="4-7 Days",
            additional_details="Lower leaves yellowing",
        )
        print("Groq:", {"model": g["model_used"], "causes_count": len(g["possible_causes"]), "actions_count": len(g["recommended_actions"])})
    except Exception as exc:
        print("Groq error:", exc)

    # 5. Gemini check
    try:
        gem = await GeminiVisionService(s).analyze_crop_image(
            image_bytes=TINY_PNG,
            mime_type="image/png",
            crop_name="Cotton",
        )
        print("Gemini:", {"model": gem["model_used"], "observations_count": len(gem["observations"])})
    except Exception as exc:
        print("Gemini error:", exc)


if __name__ == "__main__":
    asyncio.run(main())
