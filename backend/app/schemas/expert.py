"""Ask an Expert request schemas."""

from typing import List, Optional
from pydantic import BaseModel, Field


class ExpertRequestCreate(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=120)
    phone: str = Field(..., min_length=10, max_length=16)
    email: str = Field(default="", max_length=160)
    state: str = Field(default="", max_length=80)
    district: str = Field(default="", max_length=80)
    village: str = Field(default="", max_length=120)
    crop_name: str = Field(..., min_length=2, max_length=80)
    problem_category: str = Field(..., min_length=2, max_length=100)
    description: str = Field(..., min_length=10, max_length=500)
    image_urls: List[str] = Field(default_factory=list)


class ExpertRequestResponse(BaseModel):
    id: str
    request_code: str
    full_name: str
    phone: str
    email: str = ""
    state: str = ""
    district: str = ""
    village: str = ""
    crop_name: str
    problem_category: str
    description: str
    image_urls: List[str] = []
    status: str
    expert_notes: str = ""
    assigned_expert_name: str = ""
    created_at: Optional[str] = None
    updated_at: Optional[str] = None
