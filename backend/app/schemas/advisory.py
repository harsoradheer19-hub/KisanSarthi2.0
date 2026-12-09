"""Ask Sarthi advisory schemas."""

from typing import List, Optional
from pydantic import BaseModel, Field


class AdvisoryRequest(BaseModel):
    crop: str = Field(..., min_length=2, max_length=60)
    problem: str = Field(..., min_length=2, max_length=100)
    duration: str = Field(..., min_length=2, max_length=60)
    additional_details: str = Field(default="", max_length=200)
    crop_id: Optional[str] = None
    location: Optional[str] = None
    language: Optional[str] = "English"


class RecommendedProductItem(BaseModel):
    id: str
    name: str
    category: str
    brand: str
    seller_name: str
    manufacturer: str
    pack_size: str
    price_inr: float
    recommendation_reason: str
    usage_instructions: str
    precautions: str
    image_key: str


class AdvisoryResponse(BaseModel):
    id: Optional[str] = None
    crop: str
    problem: str
    duration: str
    possible_causes: List[str]
    recommended_actions: List[str]
    precautions: str
    when_to_contact_expert: str
    disclaimer: str
    source_references: List[str]
    recommended_products: List[RecommendedProductItem]
    model_used: str
    created_at: Optional[str] = None
