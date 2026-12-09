"""FastAPI entrypoint for the Kisan Sarthi backend."""

from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import Settings, get_settings
from app.routers import admin, advisory, agriculture, auth, crops, dashboard, expert, image_analysis, store, weather

settings = get_settings()

app = FastAPI(
    title=settings.app_name,
    version="1.0.0",
    description="Backend API for Kisan Sarthi — Har Kisan Ka Sarthi",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(dashboard.router)
app.include_router(crops.router)
app.include_router(advisory.router)
app.include_router(image_analysis.router)
app.include_router(expert.router)
app.include_router(store.router)
app.include_router(weather.router)
app.include_router(agriculture.router)
app.include_router(admin.router)


@app.get("/", tags=["Health"])
async def root(s: Settings = Depends(get_settings)):
    """Root status endpoint."""
    return {"status": "ok", "service": s.app_name, "health": "/health"}


@app.get("/health", tags=["Health"])
async def health_check(s: Settings = Depends(get_settings)):
    """Reports service health and configuration readiness without exposing secrets."""
    return {
        "status": "ok",
        "service": s.app_name,
        "integrations": {
            "supabase": s.is_supabase_configured,
            "groq": s.is_groq_configured,
            "gemini": s.is_gemini_configured,
            "openweathermap": s.is_weather_configured,
        },
    }
