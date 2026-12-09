"""Agri Store catalog, recommendations, and cart endpoints (aligned with agricultural_products)."""

from typing import Dict, List, Optional
from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.core.security import AuthenticatedUser, get_current_user, get_optional_user, get_supabase
from app.core.supabase_client import SupabaseClient
from app.schemas.store import (
    CartItemAddRequest,
    CartItemResponse,
    OrderCreateRequest,
    OrderItemResponse,
    OrderResponse,
    StoreProduct,
)

router = APIRouter(tags=["Agri Store"])

CATEGORIES = [
    "Seeds",
    "Fertilisers",
    "Pesticides",
    "Fungicides",
    "Biofertilisers",
    "Equipment",
]


def _to_product(row: dict) -> StoreProduct:
    return StoreProduct(
        id=str(row["id"]),
        slug=row.get("slug") or str(row["id"]),
        name=row["product_name"],
        category=str(row["product_category"]).title(),
        brand=row.get("brand_name") or "",
        seller_name=row.get("seller_name") or "",
        manufacturer=row.get("manufacturer") or "",
        pack_size=row.get("pack_size") or "",
        price_inr=float(row.get("price") or 0),
        target_crops=list(row.get("applicable_crops") or []),
        problem_tags=list(row.get("problem_tags") or []),
        recommendation_reason=row.get("description") or "",
        description=row.get("description") or "",
        usage_instructions=row.get("usage_instructions") or "",
        precautions=row.get("safety_precautions") or "",
        image_key=row.get("slug") or "generic",
        in_stock=bool(row.get("is_active", True)),
    )


@router.get("/api/v1/store/categories")
async def list_categories():
    return {"categories": CATEGORIES}


@router.get("/api/v1/store/products", response_model=List[StoreProduct])
@router.get("/api/products", response_model=List[StoreProduct])
async def list_products(
    category: Optional[str] = Query(default=None),
    search: Optional[str] = Query(default=None),
    crop: Optional[str] = Query(default=None),
    recommended: bool = Query(default=False),
    user: Optional[AuthenticatedUser] = Depends(get_optional_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    params = {"is_active": "eq.true", "select": "*", "order": "product_name.asc"}
    if category and category != "All":
        params["product_category"] = f"eq.{category.strip().lower()}"

    rows = await supabase.select(
        "agricultural_products",
        params=params,
        access_token=user.access_token if user else None,
    )
    products = [_to_product(r) for r in rows]

    user_crops: List[str] = []
    if recommended and user:
        crop_rows = await supabase.select(
            "farmer_crops",
            params={"farmer_id": f"eq.{user.user_id}", "select": "custom_crop_name,crops(crop_name)"},
            access_token=user.access_token,
        )
        for c in crop_rows:
            name = c.get("custom_crop_name") or ((c.get("crops") or {}).get("crop_name") if isinstance(c.get("crops"), dict) else None)
            if name:
                user_crops.append(str(name).lower())

    if crop:
        crop_low = crop.strip().lower()
        products = [p for p in products if any(c.lower() == crop_low for c in p.target_crops)]
    elif recommended and user_crops:
        matched = [p for p in products if any(c.lower() in user_crops for c in p.target_crops)]
        if matched:
            products = matched

    if search:
        q = search.strip().lower()
        products = [
            p
            for p in products
            if q in p.name.lower()
            or q in p.category.lower()
            or q in p.brand.lower()
            or q in p.seller_name.lower()
            or q in p.manufacturer.lower()
            or any(q in c.lower() for c in p.target_crops)
        ]

    return products


@router.get("/api/products/recommendations", response_model=List[StoreProduct])
async def recommended_products(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    return await list_products(recommended=True, user=user, supabase=supabase)


@router.get("/api/v1/store/products/{product_id}", response_model=StoreProduct)
@router.get("/api/products/{product_id}", response_model=StoreProduct)
async def get_product(
    product_id: str,
    user: Optional[AuthenticatedUser] = Depends(get_optional_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "agricultural_products",
        params={"id": f"eq.{product_id}", "select": "*"},
        access_token=user.access_token if user else None,
    )
    if not rows:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Product not found.")
    return _to_product(rows[0])


@router.get("/api/v1/store/cart", response_model=List[CartItemResponse])
async def get_cart(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "cart_items",
        params={"user_id": f"eq.{user.user_id}", "select": "id,product_id,quantity,agricultural_products(*)"},
        access_token=user.access_token,
    )
    items = []
    for r in rows:
        prod_raw = r.get("agricultural_products")
        items.append(
            CartItemResponse(
                id=str(r["id"]),
                product_id=str(r["product_id"]),
                quantity=int(r["quantity"]),
                product=_to_product(prod_raw) if isinstance(prod_raw, dict) else None,
            )
        )
    return items


@router.post("/api/v1/store/cart", response_model=CartItemResponse, status_code=status.HTTP_201_CREATED)
async def add_to_cart(
    body: CartItemAddRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    pid = int(body.product_id) if str(body.product_id).isdigit() else body.product_id
    existing = await supabase.select(
        "cart_items",
        params={"user_id": f"eq.{user.user_id}", "product_id": f"eq.{pid}", "select": "*"},
        access_token=user.access_token,
    )
    if existing:
        new_qty = min(99, int(existing[0]["quantity"]) + body.quantity)
        updated = await supabase.update(
            "cart_items",
            match_params={"id": f"eq.{existing[0]['id']}", "user_id": f"eq.{user.user_id}"},
            payload={"quantity": new_qty},
            access_token=user.access_token,
        )
        row = updated[0]
    else:
        row = await supabase.insert(
            "cart_items",
            {"user_id": user.user_id, "product_id": pid, "quantity": body.quantity},
            access_token=user.access_token,
        )
    return CartItemResponse(
        id=str(row["id"]),
        product_id=str(row["product_id"]),
        quantity=int(row["quantity"]),
    )


@router.delete("/api/v1/store/cart/{item_id}", status_code=status.HTTP_204_NO_CONTENT)
async def remove_from_cart(
    item_id: str,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    await supabase.delete(
        "cart_items",
        match_params={"id": f"eq.{item_id}", "user_id": f"eq.{user.user_id}"},
        access_token=user.access_token,
    )


def _to_order_item(row: dict) -> OrderItemResponse:
    return OrderItemResponse(
        id=str(row["id"]),
        product_id=str(row["product_id"]),
        product_name=row.get("product_name") or "",
        pack_size=row.get("pack_size") or "",
        seller_name=row.get("seller_name") or "",
        unit_price=float(row.get("unit_price") or 0),
        quantity=int(row.get("quantity") or 1),
        line_total=float(row.get("line_total") or 0),
    )


def _to_order_response(order_row: dict, item_rows: Optional[List[dict]] = None) -> OrderResponse:
    raw_items = item_rows if item_rows is not None else (order_row.get("agri_order_items") or [])
    items = [_to_order_item(i) for i in raw_items if isinstance(i, dict)]
    return OrderResponse(
        id=str(order_row["id"]),
        order_code=order_row.get("order_code") or f"KS-ORD-{order_row['id']}",
        full_name=order_row.get("full_name") or "",
        phone=order_row.get("phone") or "",
        delivery_address=order_row.get("delivery_address") or "",
        state=order_row.get("state") or "",
        district=order_row.get("district") or "",
        payment_method=order_row.get("payment_method") or "cash_on_delivery",
        notes=order_row.get("notes") or "",
        total_amount=float(order_row.get("total_amount") or 0),
        status=order_row.get("status") or "placed",
        created_at=order_row.get("created_at"),
        items=items,
    )


@router.post("/api/v1/store/orders", response_model=OrderResponse, status_code=status.HTTP_201_CREATED)
async def create_order(
    body: OrderCreateRequest,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    resolved_lines: List[Dict[str, object]] = []

    if body.from_cart:
        cart_rows = await supabase.select(
            "cart_items",
            params={"user_id": f"eq.{user.user_id}", "select": "id,product_id,quantity,agricultural_products(*)"},
            access_token=user.access_token,
        )
        if not cart_rows:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Your cart is empty.")
        merged_qty: Dict[str, int] = {}
        products_by_id: Dict[str, dict] = {}
        for row in cart_rows:
            pid_key = str(row["product_id"])
            qty = max(1, min(99, int(row.get("quantity") or 1)))
            merged_qty[pid_key] = min(99, merged_qty.get(pid_key, 0) + qty)
            if isinstance(row.get("agricultural_products"), dict):
                products_by_id[pid_key] = row["agricultural_products"]
        for pid_key, qty in merged_qty.items():
            prod = products_by_id.get(pid_key)
            if not prod or not prod.get("is_active", True):
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Product {pid_key} is currently unavailable.",
                )
            unit_price = round(float(prod.get("price") or 0), 2)
            resolved_lines.append(
                {
                    "product_id": int(prod["id"]),
                    "product_name": prod["product_name"],
                    "pack_size": prod.get("pack_size") or "",
                    "seller_name": prod.get("seller_name") or "",
                    "unit_price": unit_price,
                    "quantity": qty,
                    "line_total": round(unit_price * qty, 2),
                }
            )
    else:
        if not body.items:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Select at least one product to place an order.",
            )
        merged_qty = {}
        for item in body.items:
            pid_key = str(item.product_id).strip()
            merged_qty[pid_key] = min(99, merged_qty.get(pid_key, 0) + item.quantity)

        for pid_key, qty in merged_qty.items():
            pid_val = int(pid_key) if pid_key.isdigit() else pid_key
            rows = await supabase.select(
                "agricultural_products",
                params={"id": f"eq.{pid_val}", "is_active": "eq.true", "select": "*"},
                access_token=user.access_token,
            )
            if not rows:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail=f"Product {pid_key} not found or unavailable.",
                )
            prod = rows[0]
            unit_price = round(float(prod.get("price") or 0), 2)
            resolved_lines.append(
                {
                    "product_id": int(prod["id"]),
                    "product_name": prod["product_name"],
                    "pack_size": prod.get("pack_size") or "",
                    "seller_name": prod.get("seller_name") or "",
                    "unit_price": unit_price,
                    "quantity": qty,
                    "line_total": round(unit_price * qty, 2),
                }
            )

    total_amount = round(sum(float(line["line_total"]) for line in resolved_lines), 2)

    order_row = await supabase.insert(
        "agri_orders",
        {
            "farmer_id": user.user_id,
            "full_name": body.full_name.strip(),
            "phone": body.phone.strip(),
            "delivery_address": body.delivery_address.strip(),
            "state": body.state.strip(),
            "district": body.district.strip(),
            "payment_method": body.payment_method,
            "notes": body.notes.strip(),
            "total_amount": total_amount,
            "status": "placed",
        },
        access_token=user.access_token,
    )

    inserted_items: List[dict] = []
    try:
        for line in resolved_lines:
            item_row = await supabase.insert(
                "agri_order_items",
                {"order_id": order_row["id"], **line},
                access_token=user.access_token,
            )
            inserted_items.append(item_row)
    except Exception:
        await supabase.delete(
            "agri_orders",
            match_params={"id": f"eq.{order_row['id']}", "farmer_id": f"eq.{user.user_id}"},
            access_token=user.access_token,
        )
        raise

    if body.from_cart:
        await supabase.delete(
            "cart_items",
            match_params={"user_id": f"eq.{user.user_id}"},
            access_token=user.access_token,
        )

    return _to_order_response(order_row, inserted_items)


@router.get("/api/v1/store/orders", response_model=List[OrderResponse])
async def list_orders(
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    rows = await supabase.select(
        "agri_orders",
        params={
            "farmer_id": f"eq.{user.user_id}",
            "select": "*,agri_order_items(*)",
            "order": "created_at.desc",
        },
        access_token=user.access_token,
    )
    return [_to_order_response(r) for r in rows]


@router.patch("/api/v1/store/orders/{order_id}/cancel", response_model=OrderResponse)
async def cancel_order(
    order_id: str,
    user: AuthenticatedUser = Depends(get_current_user),
    supabase: SupabaseClient = Depends(get_supabase),
):
    existing = await supabase.select(
        "agri_orders",
        params={"id": f"eq.{order_id}", "farmer_id": f"eq.{user.user_id}", "select": "*,agri_order_items(*)"},
        access_token=user.access_token,
    )
    if not existing:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Order not found.")
    if existing[0].get("status") != "placed":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only newly placed orders can be cancelled.",
        )
    updated = await supabase.update(
        "agri_orders",
        match_params={"id": f"eq.{order_id}", "farmer_id": f"eq.{user.user_id}"},
        payload={"status": "cancelled"},
        access_token=user.access_token,
    )
    order_row = updated[0] if updated else {**existing[0], "status": "cancelled"}
    return _to_order_response(order_row, existing[0].get("agri_order_items") or [])
