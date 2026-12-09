"""Agri Store product and cart schemas."""

from datetime import datetime
from typing import List, Literal, Optional
from pydantic import BaseModel, Field


class StoreProduct(BaseModel):
    id: str
    slug: str
    name: str
    category: str
    brand: str
    seller_name: str
    manufacturer: str
    pack_size: str
    price_inr: float
    target_crops: List[str]
    problem_tags: List[str]
    recommendation_reason: str
    description: str
    usage_instructions: str
    precautions: str
    image_key: str
    in_stock: bool = True


class CartItemAddRequest(BaseModel):
    product_id: str
    quantity: int = Field(default=1, ge=1, le=99)


class CartItemResponse(BaseModel):
    id: str
    product_id: str
    quantity: int
    product: Optional[StoreProduct] = None


class OrderItemRequest(BaseModel):
    product_id: str
    quantity: int = Field(default=1, ge=1, le=99)


class OrderCreateRequest(BaseModel):
    items: List[OrderItemRequest] = Field(default_factory=list)
    from_cart: bool = False
    full_name: str = Field(..., min_length=2, max_length=120)
    phone: str = Field(..., min_length=10, max_length=20)
    delivery_address: str = Field(..., min_length=4, max_length=500)
    state: str = Field(default="", max_length=100)
    district: str = Field(default="", max_length=100)
    payment_method: Literal["cash_on_delivery", "pay_at_store"] = "cash_on_delivery"
    notes: str = Field(default="", max_length=400)


class OrderItemResponse(BaseModel):
    id: str
    product_id: str
    product_name: str
    pack_size: str = ""
    seller_name: str = ""
    unit_price: float
    quantity: int
    line_total: float


class OrderResponse(BaseModel):
    id: str
    order_code: str
    full_name: str
    phone: str
    delivery_address: str
    state: str = ""
    district: str = ""
    payment_method: str
    notes: str = ""
    total_amount: float
    status: str
    created_at: Optional[datetime] = None
    items: List[OrderItemResponse] = Field(default_factory=list)
