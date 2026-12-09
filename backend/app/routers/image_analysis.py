"""Gemini-powered crop image analysis & disease reference routes."""

import uuid
from fastapi import APIRouter, Depends, File, Form, HTTPException, Query, UploadFile, status

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.image_analysis import ImageAnalysisResponse
from app.services.gemini_service import GeminiVisionService

router = APIRouter(tags=["Crop Image Analysis & Disease Reference"])

ALLOWED_MIME_TYPES = {"image/jpeg", "image/jpg", "image/png", "image/webp"}
MAX_IMAGE_BYTES = 8 * 1024 * 1024  # 8 MB


@router.post("/api/v1/vision/analyze", response_model=ImageAnalysisResponse)
@router.post("/api/disease/analyze", response_model=ImageAnalysisResponse)
async def analyze_crop_image(
    crop_name: str = Form(..., min_length=2, max_length=60),
    notes: str = Form(default="", max_length=300),
    image: UploadFile = File(...),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    mime_type = (image.content_type or "image/jpeg").lower()
    if mime_type not in ALLOWED_MIME_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"code": "invalid_file_type", "message": "Please upload a JPEG, PNG, or WebP crop image."},
        )

    image_bytes = await image.read()
    if not image_bytes or len(image_bytes) > MAX_IMAGE_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"code": "invalid_file_size", "message": "Image must be non-empty and under 8 MB."},
        )

    gemini_svc = GeminiVisionService(settings)
    analysis = await gemini_svc.analyze_crop_image(
        image_bytes=image_bytes,
        mime_type="image/jpeg" if mime_type == "image/jpg" else mime_type,
        crop_name=crop_name.strip(),
        notes=notes,
    )

    ext = "png" if "png" in mime_type else ("webp" if "webp" in mime_type else "jpg")
    object_path = f"{user.user_id}/{uuid.uuid4().hex}.{ext}"
    stored_path = await supabase.upload_file(
        bucket="farmer-crop-uploads",
        object_path=object_path,
        content=image_bytes,
        content_type=mime_type,
        access_token=user.access_token,
    )
    signed_url = await supabase.create_signed_url(
        bucket="farmer-crop-uploads",
        object_path=object_path,
        expires_in=86400,
        access_token=user.access_token,
    )

    saved = await supabase.insert(
        "image_analyses",
        {
            "farmer_id": user.user_id,
            "crop_name": crop_name.strip(),
            "image_path": stored_path,
            "image_url": signed_url,
            "observations": analysis["observations"],
            "possible_symptoms": analysis["possible_symptoms"],
            "recommended_next_steps": analysis["recommended_next_steps"],
            "uncertainty_notice": analysis["uncertainty_notice"],
            "when_to_contact_expert": analysis["when_to_contact_expert"],
            "ai_provider": "Gemini",
            "model_used": analysis["model_used"],
        },
        access_token=user.access_token,
    )

    return ImageAnalysisResponse(
        id=str(saved.get("id")) if saved.get("id") else None,
        crop_name=crop_name.strip(),
        image_url=signed_url,
        observations=analysis["observations"],
        possible_symptoms=analysis["possible_symptoms"],
        recommended_next_steps=analysis["recommended_next_steps"],
        uncertainty_notice=analysis["uncertainty_notice"],
        when_to_contact_expert=analysis["when_to_contact_expert"],
        model_used=analysis["model_used"],
        created_at=saved.get("created_at"),
    )


@router.get("/api/v1/vision/history")
async def get_vision_history(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "image_analyses",
        params={"farmer_id": f"eq.{user.user_id}", "select": "*", "order": "created_at.desc", "limit": "20"},
        access_token=user.access_token,
    )
    return {"analyses": rows}


@router.get("/api/disease/reference")
async def get_disease_reference(
    crop: str | None = Query(default=None),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"select": "*,crop_disease_images(*)", "order": "crop_name.asc,disease_name.asc"}
    if crop:
        params["crop_name"] = f"ilike.%{crop.strip()}%"
    rows = await supabase.select("crop_disease_reference", params=params, access_token=user.access_token)
    return {"references": rows}
