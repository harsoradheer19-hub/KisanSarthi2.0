"""Backend unit and FastAPI integration tests for Kisan Sarthi."""

from datetime import date, timedelta
from unittest.mock import AsyncMock, MagicMock, patch
import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.core.security import AuthenticatedUser, get_current_user, get_supabase
from app.main import app
from app.services.crop_reference import build_crop_item, evaluate_temperature_suitability
from app.services.enso_service import EnsoService


def _test_settings(**overrides) -> Settings:
    defaults = {
        "supabase_url": "",
        "supabase_anon_key": "",
        "supabase_service_role_key": "",
        "groq_api_key": "",
        "gemini_api_key": "",
        "openweathermap_api_key": "",
    }
    defaults.update(overrides)
    return Settings(_env_file=None, **defaults)


@pytest.fixture(autouse=True)
def reset_overrides():
    app.dependency_overrides.clear()
    yield
    app.dependency_overrides.clear()


def test_health_reports_unconfigured_without_secrets():
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)
    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["integrations"] == {
        "supabase": False,
        "groq": False,
        "gemini": False,
        "openweathermap": False,
    }


def test_crop_reference_growth_and_temperature_suitability():
    sowing = date.today() - timedelta(days=75)
    item = build_crop_item(
        {
            "id": "crop-1",
            "crop_name": "Cotton",
            "location": "Nashik, Maharashtra",
            "sowing_date": sowing.isoformat(),
            "expected_duration_days": 150,
            "status": "Growing",
        }
    )
    assert item.crop_age_days == 75
    assert item.estimated_progress_percent == 50
    assert item.estimated_growth_stage == "Vegetative"
    assert item.is_estimated is True

    within = evaluate_temperature_suitability("Cotton", 30.0)
    assert within.status == "Within Range"
    above = evaluate_temperature_suitability("Cotton", 39.0)
    assert above.status == "Above Optimal"
    below = evaluate_temperature_suitability("Cotton", 14.0)
    assert below.status == "Below Optimal"
    unavail = evaluate_temperature_suitability("Cotton", None)
    assert unavail.status == "Unavailable"


def test_protected_routes_require_bearer_token():
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)
    for path in ["/api/v1/crops", "/api/v1/expert/requests", "/api/v1/auth/me"]:
        resp = client.get(path)
        assert resp.status_code == 401


def test_weather_reports_configuration_required_when_key_missing():
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)
    resp = client.get("/api/v1/weather/current?location=Nashik")
    assert resp.status_code == 200
    data = resp.json()
    assert data["available"] is False
    assert data["configuration_required"] is True


def test_ask_sarthi_requires_groq_key():
    fake_user = AuthenticatedUser(
        user_id="user-1",
        email="farmer@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    app.dependency_overrides[get_current_user] = lambda: fake_user
    client = TestClient(app)
    resp = client.post(
        "/api/v1/advisory/ask",
        json={
            "crop": "Cotton",
            "problem": "Yellowing Leaves",
            "duration": "4-7 Days",
            "additional_details": "Lower leaves turning yellow",
        },
    )
    assert resp.status_code == 503
    assert resp.json()["detail"]["code"] == "configuration_required"
    assert resp.json()["detail"]["service"] == "groq"


def test_ask_sarthi_structured_response_with_mocked_groq_and_supabase():
    fake_user = AuthenticatedUser(
        user_id="user-1",
        email="farmer@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    fake_supabase = MagicMock()
    fake_supabase.insert = AsyncMock(return_value={"id": "adv-123", "created_at": "2026-12-09T12:00:00Z"})
    fake_supabase.select = AsyncMock(
        return_value=[
            {
                "id": 1,
                "slug": "organic-biofertiliser-greengrow",
                "product_name": "Organic Biofertiliser",
                "product_category": "biofertilisers",
                "brand_name": "GreenGrow",
                "seller_name": "GreenGrow Agro Inputs",
                "manufacturer": "GreenGrow BioSciences",
                "pack_size": "1 kg",
                "price": 320.0,
                "applicable_crops": ["Cotton"],
                "problem_tags": ["Yellowing Leaves"],
                "description": "Supports soil microbial activity.",
                "usage_instructions": "Mix with compost.",
                "safety_precautions": "Keep away from sunlight.",
            }
        ]
    )

    app.dependency_overrides[get_settings] = lambda: _test_settings(groq_api_key="dummy-groq-key-for-unit-test")
    app.dependency_overrides[get_current_user] = lambda: fake_user
    app.dependency_overrides[get_supabase] = lambda: fake_supabase

    mocked_ai = {
        "possible_causes": ["Nitrogen deficiency", "Waterlogging stress"],
        "recommended_actions": ["Inspect lower and upper leaves", "Check field drainage"],
        "precautions": "Do not apply sprays without confirming the cause.",
        "when_to_contact_expert": "If yellowing spreads rapidly across the plot.",
        "source_references": ["ICAR Cotton Advisory"],
        "model_used": "llama-3.3-70b-versatile",
    }

    with patch("app.routers.advisory.GroqAdvisoryService.generate_advisory", new=AsyncMock(return_value=mocked_ai)):
        client = TestClient(app)
        resp = client.post(
            "/api/v1/advisory/ask",
            json={"crop": "Cotton", "problem": "Yellowing Leaves", "duration": "4-7 Days"},
        )

    assert resp.status_code == 200
    body = resp.json()
    assert body["id"] == "adv-123"
    assert len(body["possible_causes"]) == 2
    assert len(body["recommended_products"]) == 1
    assert body["recommended_products"][0]["name"] == "Organic Biofertiliser"
    assert "not a confirmed diagnosis" in body["disclaimer"].lower()


def test_expert_request_creation_returns_request_code():
    fake_user = AuthenticatedUser(
        user_id="user-1",
        email="farmer@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    fake_supabase = MagicMock()
    fake_supabase.insert = AsyncMock(
        return_value={
            "id": "exp-1",
            "request_code": "KS-2026-0427",
            "full_name": "Dheeraj Patil",
            "phone": "+919876543210",
            "email": "",
            "state": "Maharashtra",
            "district": "Nashik",
            "village": "Niphad",
            "crop_name": "Cotton",
            "problem_category": "Yellowing Leaves",
            "problem_description": "Yellowing on lower cotton leaves since 5 days.",
            "image_urls": [],
            "status": "pending",
            "expert_response": "",
            "created_at": "2026-12-09T12:00:00Z",
        }
    )

    app.dependency_overrides[get_current_user] = lambda: fake_user
    app.dependency_overrides[get_supabase] = lambda: fake_supabase

    client = TestClient(app)
    resp = client.post(
        "/api/v1/expert/requests",
        json={
            "full_name": "Dheeraj Patil",
            "phone": "9876543210",
            "state": "Maharashtra",
            "district": "Nashik",
            "village": "Niphad",
            "crop_name": "Cotton",
            "problem_category": "Yellowing Leaves",
            "description": "Yellowing on lower cotton leaves since 5 days.",
        },
    )
    assert resp.status_code == 201
    assert resp.json()["request_code"] == "KS-2026-0427"
    assert resp.json()["status"] == "Pending Review"


def test_enso_parser_handles_noaa_oni_text():
    import asyncio
    sample_oni = "SEAS  YR   TOTAL   ANOM\nDJF 2026  26.5   0.10\nJFM 2026  26.7  -0.12\n"
    mock_resp = MagicMock()
    mock_resp.text = sample_oni
    mock_resp.raise_for_status = MagicMock()

    import app.services.enso_service as enso_mod
    enso_mod._ENSO_CACHE = None

    with patch("httpx.AsyncClient.get", new=AsyncMock(return_value=mock_resp)):
        outlook = asyncio.run(EnsoService(_test_settings()).get_seasonal_outlook())

    assert outlook.is_live is True
    assert outlook.status == "Neutral"
    assert outlook.source == "NOAA CPC"
    assert outlook.oni_value == -0.12


def test_vision_analyze_requires_gemini_key():
    fake_user = AuthenticatedUser(
        user_id="user-1",
        email="farmer@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    app.dependency_overrides[get_current_user] = lambda: fake_user
    client = TestClient(app)
    resp = client.post(
        "/api/v1/vision/analyze",
        data={"crop_name": "Cotton", "notes": "Spots on leaf"},
        files={"image": ("leaf.jpg", b"\xff\xd8\xff\xe0testjpeg", "image/jpeg")},
    )
    assert resp.status_code == 503
    assert resp.json()["detail"]["code"] == "configuration_required"
    assert resp.json()["detail"]["service"] == "gemini"


def test_gemini_vision_falls_back_from_deprecated_model_to_35_flash_lite():
    import asyncio
    from app.services.gemini_service import GeminiVisionService

    calls = []

    class FakeResponse:
        text = '[{"observations":["Leaf yellowing visible"],"possible_symptoms":["Possible nitrogen stress"],"recommended_next_steps":["Inspect lower leaves"]}]'

    class FakeModels:
        def generate_content(self, *, model, contents, config):
            calls.append(model)
            if len(calls) == 1:
                raise RuntimeError("404 NOT_FOUND: model deprecated")
            return FakeResponse()

    fake_client = MagicMock()
    fake_client.models = FakeModels()

    settings = _test_settings(gemini_api_key="dummy-gemini-key", gemini_model="legacy-model")
    with patch("app.services.gemini_service.genai.Client", return_value=fake_client):
        result = asyncio.run(
            GeminiVisionService(settings).analyze_crop_image(
                image_bytes=b"\xff\xd8\xff\xe0testjpeg",
                mime_type="image/jpeg",
                crop_name="Cotton",
            )
        )

    assert calls == ["legacy-model", "gemini-3.5-flash-lite"]
    assert result["model_used"] == "gemini-3.5-flash-lite"
    assert result["observations"] == ["Leaf yellowing visible"]


def test_climate_summary_loads_climate_db_and_imd_netcdf():
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)
    resp = client.get("/api/v1/weather/climate-summary?state=Maharashtra&days=30")
    assert resp.status_code == 200
    body = resp.json()
    assert "Mah" in body["state"]
    assert body["current_month_lpa_mm"] is not None
    assert len(body["weekly_rainfall_history"]) >= 4
    assert body["regional_ndvi"]["region"] == "West"
    assert body["imd_2025_grid"]["year"] == 2025
    assert body["imd_2025_grid"]["annual_total_mm"] > 0


def test_admin_me_denies_farmer_and_allows_admin_and_expert():
    fake_user = AuthenticatedUser(
        user_id="user-1",
        email="farmer@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    app.dependency_overrides[get_current_user] = lambda: fake_user
    client = TestClient(app)

    # Farmer must be denied (403)
    fake_sb_farmer = MagicMock()
    fake_sb_farmer.select = AsyncMock(return_value=[{"id": "user-1", "full_name": "Farmer", "email": "f@x.com", "role": "farmer"}])
    app.dependency_overrides[get_supabase] = lambda: fake_sb_farmer
    r_denied = client.get("/api/admin/me")
    assert r_denied.status_code == 403
    assert r_denied.json()["detail"]["code"] == "access_denied"

    # Super Admin must be allowed (200)
    fake_sb_admin = MagicMock()
    fake_sb_admin.select = AsyncMock(return_value=[{"id": "user-1", "full_name": "Super Admin", "email": "sa@x.com", "role": "super_admin"}])
    app.dependency_overrides[get_supabase] = lambda: fake_sb_admin
    r_admin = client.get("/api/admin/me")
    assert r_admin.status_code == 200
    assert r_admin.json()["is_super_admin"] is True
    assert r_admin.json()["is_admin"] is True

    # Expert must be allowed (200)
    fake_sb_expert = MagicMock()
    fake_sb_expert.select = AsyncMock(return_value=[{"id": "user-1", "full_name": "Agri Expert", "email": "ex@x.com", "role": "expert"}])
    app.dependency_overrides[get_supabase] = lambda: fake_sb_expert
    r_exp = client.get("/api/admin/me")
    assert r_exp.status_code == 200
    assert r_exp.json()["is_expert"] is True
    assert r_exp.json()["is_admin"] is False


def test_only_super_admin_can_update_user_roles_and_search_users():
    fake_user = AuthenticatedUser(
        user_id="sa-1",
        email="sa@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    app.dependency_overrides[get_current_user] = lambda: fake_user
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)

    # Regular admin cannot edit roles (403)
    fake_sb_admin = MagicMock()
    fake_sb_admin.select = AsyncMock(
        return_value=[{"id": "sa-1", "full_name": "Admin", "email": "a@x.com", "role": "admin"}]
    )
    app.dependency_overrides[get_supabase] = lambda: fake_sb_admin
    r_forbidden = client.patch("/api/admin/users/u-2/role", json={"role": "expert"})
    assert r_forbidden.status_code == 403

    # Regular admin CAN search users by name/email/phone
    r_search = client.get("/api/admin/farmers?search=98765")
    assert r_search.status_code == 200

    # Super Admin cannot edit a farmer's role (400), only Admin/Expert accounts
    fake_sb_sa = MagicMock()
    fake_sb_sa.select = AsyncMock(
        side_effect=[
            [{"id": "sa-1", "full_name": "Super Admin", "email": "sa@x.com", "role": "super_admin"}],
            [{"id": "u-farmer", "role": "farmer"}],
            [{"id": "sa-1", "full_name": "Super Admin", "email": "sa@x.com", "role": "super_admin"}],
            [{"id": "u-2", "role": "expert"}],
        ]
    )
    fake_sb_sa.update = AsyncMock(return_value=[{"id": "u-2", "role": "admin"}])
    fake_sb_sa.insert = AsyncMock(return_value={})
    app.dependency_overrides[get_supabase] = lambda: fake_sb_sa

    r_farmer_blocked = client.patch("/api/admin/users/u-farmer/role", json={"role": "expert"})
    assert r_farmer_blocked.status_code == 400

    # Super Admin CAN edit an Expert/Admin account's role
    r_ok = client.patch("/api/admin/users/u-2/role", json={"role": "admin"})
    assert r_ok.status_code == 200
    assert r_ok.json()["role"] == "admin"


def test_only_super_admin_can_ban_and_uplift_ban():
    fake_user = AuthenticatedUser(
        user_id="sa-1",
        email="sa@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    app.dependency_overrides[get_current_user] = lambda: fake_user
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)

    # Regular admin cannot ban or unban (403)
    fake_sb_admin = MagicMock()
    fake_sb_admin.select = AsyncMock(
        return_value=[{"id": "sa-1", "full_name": "Admin", "email": "a@x.com", "role": "admin"}]
    )
    app.dependency_overrides[get_supabase] = lambda: fake_sb_admin
    r_forbidden = client.patch("/api/admin/users/u-2/ban", json={"is_banned": True, "reason": "Spam"})
    assert r_forbidden.status_code == 403

    # Super Admin cannot ban self (400)
    fake_sb_sa = MagicMock()
    fake_sb_sa.select = AsyncMock(
        return_value=[{"id": "sa-1", "full_name": "Super Admin", "email": "sa@x.com", "role": "super_admin"}]
    )
    app.dependency_overrides[get_supabase] = lambda: fake_sb_sa
    r_self = client.patch("/api/admin/users/sa-1/ban", json={"is_banned": True})
    assert r_self.status_code == 400

    # Super Admin can ban and uplift ban
    fake_sb_sa.select = AsyncMock(
        side_effect=[
            [{"id": "sa-1", "full_name": "Super Admin", "email": "sa@x.com", "role": "super_admin"}],
            [{"id": "u-2", "role": "farmer", "is_banned": False}],
            [{"id": "sa-1", "full_name": "Super Admin", "email": "sa@x.com", "role": "super_admin"}],
            [{"id": "u-2", "role": "farmer", "is_banned": True}],
        ]
    )
    fake_sb_sa.update = AsyncMock(
        side_effect=[
            [{"id": "u-2", "is_banned": True, "banned_reason": "Abuse"}],
            [{"id": "u-2", "is_banned": False, "banned_reason": None}],
        ]
    )
    fake_sb_sa.insert = AsyncMock(return_value={})

    r_ban = client.patch("/api/admin/users/u-2/ban", json={"is_banned": True, "reason": "Abuse"})
    assert r_ban.status_code == 200
    assert r_ban.json()["is_banned"] is True

    r_unban = client.patch("/api/admin/users/u-2/ban", json={"is_banned": False})
    assert r_unban.status_code == 200
    assert r_unban.json()["is_banned"] is False


def test_store_buy_now_and_cart_checkout_compute_server_prices():
    fake_user = AuthenticatedUser(
        user_id="farmer-1",
        email="farmer1@example.com",
        phone="+919876543210",
        access_token="tok",
        raw_user={},
    )
    app.dependency_overrides[get_current_user] = lambda: fake_user
    app.dependency_overrides[get_settings] = lambda: _test_settings()
    client = TestClient(app)

    fake_sb = MagicMock()
    # Direct Buy Now: select product id 1 (price 850), quantity 2 => total 1700
    fake_sb.select = AsyncMock(
        side_effect=[
            [
                {
                    "id": 1,
                    "product_name": "Cotton Seeds",
                    "pack_size": "450 g",
                    "seller_name": "AgriGen",
                    "price": 850.0,
                    "is_active": True,
                }
            ]
        ]
    )
    fake_sb.insert = AsyncMock(
        side_effect=[
            {
                "id": 101,
                "order_code": "KS-ORD-2026-1001",
                "farmer_id": "farmer-1",
                "full_name": "Ramesh Patil",
                "phone": "+919876543210",
                "delivery_address": "Sinnar Road, Nashik",
                "state": "Maharashtra",
                "district": "Nashik",
                "payment_method": "cash_on_delivery",
                "notes": "",
                "total_amount": 1700.0,
                "status": "placed",
                "created_at": "2026-12-09T12:00:00Z",
            },
            {
                "id": 501,
                "order_id": 101,
                "product_id": 1,
                "product_name": "Cotton Seeds",
                "pack_size": "450 g",
                "seller_name": "AgriGen",
                "unit_price": 850.0,
                "quantity": 2,
                "line_total": 1700.0,
            },
        ]
    )
    fake_sb.delete = AsyncMock(return_value=None)
    app.dependency_overrides[get_supabase] = lambda: fake_sb

    resp = client.post(
        "/api/v1/store/orders",
        json={
            "items": [{"product_id": "1", "quantity": 2}],
            "from_cart": False,
            "full_name": "Ramesh Patil",
            "phone": "+919876543210",
            "delivery_address": "Sinnar Road, Nashik",
            "state": "Maharashtra",
            "district": "Nashik",
            "payment_method": "cash_on_delivery",
        },
    )
    assert resp.status_code == 201
    data = resp.json()
    assert data["order_code"] == "KS-ORD-2026-1001"
    assert data["total_amount"] == 1700.0
    assert data["status"] == "placed"
    assert len(data["items"]) == 1
    assert data["items"][0]["unit_price"] == 850.0
    fake_sb.delete.assert_not_awaited()

    # Cart Checkout: reads cart_items, creates order, and clears cart_items
    fake_sb.select = AsyncMock(
        side_effect=[
            [
                {
                    "id": 9,
                    "product_id": 2,
                    "quantity": 3,
                    "agricultural_products": {
                        "id": 2,
                        "product_name": "Organic Biofertiliser",
                        "pack_size": "1 kg",
                        "seller_name": "GreenGrow",
                        "price": 320.0,
                        "is_active": True,
                    },
                }
            ]
        ]
    )
    fake_sb.insert = AsyncMock(
        side_effect=[
            {
                "id": 102,
                "order_code": "KS-ORD-2026-1002",
                "farmer_id": "farmer-1",
                "full_name": "Ramesh Patil",
                "phone": "+919876543210",
                "delivery_address": "Sinnar Road, Nashik",
                "state": "Maharashtra",
                "district": "Nashik",
                "payment_method": "pay_at_store",
                "notes": "Morning pickup",
                "total_amount": 960.0,
                "status": "placed",
                "created_at": "2026-12-09T12:05:00Z",
            },
            {
                "id": 502,
                "order_id": 102,
                "product_id": 2,
                "product_name": "Organic Biofertiliser",
                "pack_size": "1 kg",
                "seller_name": "GreenGrow",
                "unit_price": 320.0,
                "quantity": 3,
                "line_total": 960.0,
            },
        ]
    )
    fake_sb.delete = AsyncMock(return_value=None)

    resp_cart = client.post(
        "/api/v1/store/orders",
        json={
            "from_cart": True,
            "full_name": "Ramesh Patil",
            "phone": "+919876543210",
            "delivery_address": "Sinnar Road, Nashik",
            "payment_method": "pay_at_store",
            "notes": "Morning pickup",
        },
    )
    assert resp_cart.status_code == 201
    cart_data = resp_cart.json()
    assert cart_data["total_amount"] == 960.0
    assert cart_data["payment_method"] == "pay_at_store"
    fake_sb.delete.assert_awaited_once()


def test_signup_uses_https_admin_create_user_for_instant_farmer_login():
    app.dependency_overrides[get_settings] = lambda: _test_settings(
        supabase_url="https://demo.supabase.co",
        supabase_anon_key="anon-key",
        supabase_service_role_key="service-role-key",
    )
    fake_sb = MagicMock()
    fake_sb.select = AsyncMock(
        side_effect=[
            [],  # profiles phone uniqueness check
            [],  # profiles email uniqueness check
            [{"id": "u-new", "full_name": "Kisan Demo", "phone": "+919811112222", "email": "demo@kisansarthi.in", "preferred_language": "en"}],
            [{"id": "u-new", "state": "Maharashtra", "district": "Nashik", "village": "Sinnar"}],
        ]
    )
    fake_sb.admin_create_user = AsyncMock(return_value={"id": "u-new"})
    fake_sb.sign_in_with_password = AsyncMock(
        return_value={
            "access_token": "tok-123",
            "refresh_token": "ref-123",
            "expires_in": 3600,
            "user": {"id": "u-new", "email": "demo@kisansarthi.in", "user_metadata": {}},
        }
    )
    app.dependency_overrides[get_supabase] = lambda: fake_sb

    client = TestClient(app)
    resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Kisan Demo",
            "phone": "9811112222",
            "email": "demo@kisansarthi.in",
            "password": "Password123!",
            "state": "Maharashtra",
            "district": "Nashik",
            "village": "Sinnar",
            "preferred_language": "English",
        },
    )
    assert resp.status_code == 201
    body = resp.json()
    assert body["access_token"] == "tok-123"
    assert body["profile"]["id"] == "u-new"
    assert body["profile"]["email"] == "demo@kisansarthi.in"
    fake_sb.admin_create_user.assert_awaited_once()
