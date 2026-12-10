"""Ask an Expert request submission and status tracking routes."""

import uuid
from typing import List
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from pydantic import BaseModel

from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.expert import ExpertRequestCreate, ExpertRequestResponse

router = APIRouter(tags=["Ask Expert"])

ALLOWED_MIME_TYPES = {"image/jpeg", "image/jpg", "image/png", "image/webp"}
MAX_IMAGE_BYTES = 8 * 1024 * 1024

STATUS_DISPLAY = {
    "pending": "Pending Review",
    "assigned": "Assigned to Expert",
    "in_progress": "In Review",
    "resolved": "Responded",
    "rejected": "Closed",
}


class ExpertStatusUpdate(BaseModel):
    status: str
    expert_response: str = ""


def _to_response(r: dict, expert_names: dict[str, str] | None = None) -> ExpertRequestResponse:
    raw_status = str(r.get("status") or "pending")
    expert_id = str(r.get("assigned_expert_id") or "")
    assigned_name = (expert_names or {}).get(expert_id, "")
    return ExpertRequestResponse(
        id=str(r["id"]),
        request_code=r["request_code"],
        full_name=r.get("full_name") or "",
        phone=r["phone"],
        email=r.get("email") or "",
        state=r.get("state") or "",
        district=r.get("district") or "",
        village=r.get("village") or "",
        crop_name=r.get("crop_name") or "",
        problem_category=r.get("problem_category") or "",
        description=r.get("problem_description") or "",
        image_urls=r.get("image_urls") or [],
        status=STATUS_DISPLAY.get(raw_status, raw_status),
        expert_notes=r.get("expert_response") or "",
        assigned_expert_name=assigned_name,
        created_at=r.get("created_at"),
        updated_at=r.get("updated_at"),
    )


@router.post("/api/v1/expert/upload-image")
async def upload_expert_image(
    image: UploadFile = File(...),
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    mime_type = (image.content_type or "image/jpeg").lower()
    if mime_type not in ALLOWED_MIME_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"code": "invalid_file_type", "message": "Only JPEG, PNG, or WebP images are supported."},
        )
    content = await image.read()
    if not content or len(content) > MAX_IMAGE_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={"code": "invalid_file_size", "message": "Image must be under 8 MB."},
        )

    ext = "png" if "png" in mime_type else ("webp" if "webp" in mime_type else "jpg")
    object_path = f"{user.user_id}/{uuid.uuid4().hex}.{ext}"
    stored_path = await supabase.upload_file(
        bucket="expert-attachments",
        object_path=object_path,
        content=content,
        content_type=mime_type,
        access_token=user.access_token,
    )
    signed_url = await supabase.create_signed_url(
        bucket="expert-attachments",
        object_path=object_path,
        expires_in=86400,
        access_token=user.access_token,
    )
    return {"path": stored_path, "url": signed_url}


@router.post("/api/v1/expert/requests", response_model=ExpertRequestResponse, status_code=status.HTTP_201_CREATED)
@router.post("/api/expert/request", response_model=ExpertRequestResponse, status_code=status.HTTP_201_CREATED)
async def create_expert_request(
    body: ExpertRequestCreate,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    payload = {
        "farmer_id": user.user_id,
        "full_name": body.full_name.strip(),
        "phone": body.phone.strip(),
        "email": body.email.strip(),
        "state": body.state.strip(),
        "district": body.district.strip(),
        "village": body.village.strip(),
        "crop_name": body.crop_name.strip(),
        "problem_category": body.problem_category.strip(),
        "problem_description": body.description.strip(),
        "image_path": body.image_urls[0] if body.image_urls else None,
        "image_urls": body.image_urls,
        "status": "pending",
    }
    row = await supabase.insert("expert_requests", payload, access_token=user.access_token)
    return _to_response(row)


@router.get("/api/v1/expert/requests", response_model=List[ExpertRequestResponse])
@router.get("/api/expert/requests", response_model=List[ExpertRequestResponse])
async def list_expert_requests(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "expert_requests",
        params={"select": "*", "order": "created_at.desc"},
        access_token=user.access_token,
    )
    expert_ids = sorted({str(r["assigned_expert_id"]) for r in rows if r.get("assigned_expert_id")})
    expert_names: dict[str, str] = {}
    if expert_ids:
        try:
            profs = await supabase.select(
                "profiles",
                params={"select": "id,full_name", "id": f"in.({','.join(expert_ids)})"},
                use_service_role=True,
            )
            expert_names = {str(p["id"]): (p.get("full_name") or "").strip() for p in profs if p.get("id")}
        except Exception:
            expert_names = {}
    return [_to_response(r, expert_names=expert_names) for r in rows]


@router.put("/api/expert/requests/{request_id}/status", response_model=ExpertRequestResponse)
async def update_expert_request_status(
    request_id: int,
    body: ExpertStatusUpdate,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    allowed = {"pending", "assigned", "in_progress", "resolved", "rejected"}
    if body.status not in allowed:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid status.")
    rows = await supabase.update(
        "expert_requests",
        match_params={"id": f"eq.{request_id}"},
        payload={"status": body.status, "expert_response": body.expert_response},
        access_token=user.access_token,
    )
    if not rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Expert request not found or access denied.")
    return _to_response(rows[0])
