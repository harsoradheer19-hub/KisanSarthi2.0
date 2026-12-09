"""Ask Sarthi Groq-powered farming advisory routes (aligned with farming_advisories)."""

from typing import List
from fastapi import APIRouter, Depends, HTTPException, status

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.advisory import AdvisoryRequest, AdvisoryResponse, RecommendedProductItem
from app.services.groq_service import GroqAdvisoryService

router = APIRouter(tags=["Ask Sarthi"])


async def _find_relevant_products(
    supabase: SupabaseClient,
    crop: str,
    problem: str,
    access_token: str,
) -> List[RecommendedProductItem]:
    try:
        products = await supabase.select(
            "agricultural_products",
            params={"is_active": "eq.true", "select": "*"},
            access_token=access_token,
        )
    except Exception:
        return []

    crop_low = crop.strip().lower()
    prob_low = problem.strip().lower()
    scored = []
    for p in products:
        crops_list = [str(c).lower() for c in (p.get("applicable_crops") or [])]
        tags_list = [str(t).lower() for t in (p.get("problem_tags") or [])]
        score = 0
        if crop_low in crops_list:
            score += 2
        if prob_low in tags_list:
            score += 3
        if score > 0:
            scored.append((score, p))

    scored.sort(key=lambda item: item[0], reverse=True)
    return [
        RecommendedProductItem(
            id=str(p["id"]),
            name=p["product_name"],
            category=str(p["product_category"]).title(),
            brand=p.get("brand_name") or "",
            seller_name=p.get("seller_name") or "",
            manufacturer=p.get("manufacturer") or "",
            pack_size=p.get("pack_size") or "",
            price_inr=float(p.get("price") or 0),
            recommendation_reason=p.get("description") or "May support crop recovery alongside agronomic checks.",
            usage_instructions=p.get("usage_instructions") or "",
            precautions=p.get("safety_precautions") or "",
            image_key=p.get("slug") or "generic",
        )
        for _, p in scored[:4]
    ]


@router.post("/api/v1/advisory/ask", response_model=AdvisoryResponse)
@router.post("/api/advisory", response_model=AdvisoryResponse)
async def ask_sarthi(
    body: AdvisoryRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
    settings: Settings = Depends(get_settings),
):
    groq_svc = GroqAdvisoryService(settings)
    ai_result = await groq_svc.generate_advisory(
        crop=body.crop.strip(),
        problem=body.problem.strip(),
        duration=body.duration.strip(),
        additional_details=body.additional_details.strip(),
        location=(body.location or "").strip(),
        language=(body.language or "English").strip(),
    )

    disclaimer = "These are possible causes based on your inputs and agricultural references, not a confirmed diagnosis."
    farmer_crop_id = int(body.crop_id) if (body.crop_id and str(body.crop_id).isdigit()) else None

    record_payload = {
        "farmer_id": user.user_id,
        "farmer_crop_id": farmer_crop_id,
        "crop_name": body.crop.strip(),
        "problem_category": body.problem.strip(),
        "problem_description": body.problem.strip(),
        "problem_duration": body.duration.strip(),
        "additional_details": body.additional_details.strip(),
        "input_language": body.language or "English",
        "ai_provider": "Groq",
        "advisory_status": "completed",
        "possible_causes": ai_result["possible_causes"],
        "recommended_actions": ai_result["recommended_actions"],
        "precautions": [ai_result["precautions"]],
        "expert_escalation_required": True,
        "source_references": ai_result["source_references"],
    }
    saved = await supabase.insert("farming_advisories", record_payload, access_token=user.access_token)
    products = await _find_relevant_products(supabase, body.crop, body.problem, user.access_token)

    return AdvisoryResponse(
        id=str(saved.get("id")) if saved.get("id") else None,
        crop=body.crop.strip(),
        problem=body.problem.strip(),
        duration=body.duration.strip(),
        possible_causes=ai_result["possible_causes"],
        recommended_actions=ai_result["recommended_actions"],
        precautions=ai_result["precautions"],
        when_to_contact_expert=ai_result["when_to_contact_expert"],
        disclaimer=disclaimer,
        source_references=ai_result["source_references"],
        recommended_products=products,
        model_used=ai_result["model_used"],
        created_at=saved.get("created_at"),
    )


@router.get("/api/v1/advisory/history")
@router.get("/api/advisory/history")
async def get_advisory_history(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "farming_advisories",
        params={"farmer_id": f"eq.{user.user_id}", "select": "*", "order": "created_at.desc", "limit": "20"},
        access_token=user.access_token,
    )
    return {"advisories": rows}


@router.get("/api/advisory/{advisory_id}")
async def get_advisory_by_id(
    advisory_id: int,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "farming_advisories",
        params={"id": f"eq.{advisory_id}", "farmer_id": f"eq.{user.user_id}", "select": "*"},
        access_token=user.access_token,
    )
    if not rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Advisory not found.")
    return rows[0]
