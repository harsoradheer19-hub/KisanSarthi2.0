"""Gemini crop image analysis schemas."""

from typing import List, Optional
from pydantic import BaseModel


class ImageAnalysisResponse(BaseModel):
    id: Optional[str] = None
    crop_name: str
    image_url: str = ""
    observations: List[str]
    possible_symptoms: List[str]
    recommended_next_steps: List[str]
    uncertainty_notice: str
    when_to_contact_expert: str
    model_used: str
    created_at: Optional[str] = None
