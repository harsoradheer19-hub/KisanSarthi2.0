"""Verifies FastAPI endpoints end-to-end against live Supabase PostgreSQL + Storage."""

import json
import uuid
import httpx
import psycopg2
from fastapi.testclient import TestClient

from app.core.config import get_settings
from app.main import app


def main() -> None:
    s = get_settings()
    conn = psycopg2.connect(s.database_url, sslmode="require")
    cur = conn.cursor()

    email = f"fastapi_e2e_{uuid.uuid4().hex[:8]}@kisansarthi.org"
    pwd = "FastApiE2E!2026"
    uid = None
    try:
        cur.execute(
            """
            INSERT INTO auth.users (
                instance_id, id, aud, role, email, encrypted_password,
                email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
                created_at, updated_at, confirmation_token, recovery_token,
                email_change, email_change_token_new, email_change_token_current,
                email_change_confirm_status, phone_change, phone_change_token,
                reauthentication_token, is_sso_user, is_anonymous
            ) VALUES (
                '00000000-0000-0000-0000-000000000000', gen_random_uuid(), 'authenticated', 'authenticated',
                %s, extensions.crypt(%s, extensions.gen_salt('bf')),
                NOW(), '{"provider":"email","providers":["email"]}'::jsonb,
                '{"full_name":"Dheeraj Patil","phone":"+919876543210","state":"Maharashtra","district":"Nashik","preferred_language":"English"}'::jsonb,
                NOW(), NOW(), '', '', '', '', '', 0, '', '', '', FALSE, FALSE
            )
            RETURNING id
            """,
            (email, pwd),
        )
        uid = str(cur.fetchone()[0])
        cur.execute(
            """
            INSERT INTO auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
            VALUES (gen_random_uuid(), %s, %s, jsonb_build_object('sub', %s::text, 'email', %s), 'email', NOW(), NOW(), NOW())
            """,
            (uid, uid, uid, email),
        )
        conn.commit()

        h_anon = {"apikey": s.supabase_anon_key, "Authorization": f"Bearer {s.supabase_anon_key}", "Content-Type": "application/json"}
        tok = httpx.post(f"{s.supabase_url}/auth/v1/token?grant_type=password", headers=h_anon, json={"email": email, "password": pwd}, timeout=15).json()["access_token"]
        auth_h = {"Authorization": f"Bearer {tok}"}

        client = TestClient(app)

        assert client.get("/health").status_code == 200
        assert len(client.get("/api/crops").json()) >= 16

        me = client.get("/api/v1/auth/me", headers=auth_h)
        assert me.status_code == 200 and me.json()["state"] == "Maharashtra"

        upd = client.patch("/api/v1/auth/profile", headers=auth_h, json={"preferred_language": "Marathi"})
        assert upd.status_code == 200 and upd.json()["preferred_language"] == "Marathi"

        cr = client.post(
            "/api/v1/crops",
            headers=auth_h,
            json={"crop_name": "Cotton", "location": "Nashik, Maharashtra", "state": "Maharashtra", "district": "Nashik", "sowing_date": "2026-07-15"},
        )
        assert cr.status_code == 201, cr.text
        crop_id = cr.json()["id"]

        an = client.get(f"/api/v1/crops/{crop_id}/analytics?days=30", headers=auth_h)
        assert an.status_code == 200, an.text
        assert an.json()["climate_reference"]["imd_2025_grid"]["year"] == 2025

        dash = client.get("/api/v1/dashboard", headers=auth_h)
        assert dash.status_code == 200 and dash.json()["crop_count"] == 1

        prods = client.get("/api/v1/store/products", headers=auth_h)
        assert prods.status_code == 200 and len(prods.json()) >= 7
        pid = prods.json()[0]["id"]
        assert client.post("/api/v1/store/cart", headers=auth_h, json={"product_id": pid, "quantity": 1}).status_code == 201
        assert len(client.get("/api/v1/store/cart", headers=auth_h).json()) == 1

        er = client.post(
            "/api/v1/expert/requests",
            headers=auth_h,
            json={"full_name": "Dheeraj Patil", "phone": "+919876543210", "state": "Maharashtra", "district": "Nashik", "crop_name": "Cotton", "problem_category": "Yellowing Leaves", "description": "Lower leaves yellowing in cotton plot."},
        )
        assert er.status_code == 201 and er.json()["request_code"].startswith("KS-")

        rec = client.post("/api/crop-recommendation", headers=auth_h, json={"nitrogen": 90, "phosphorus": 42, "potassium": 43, "soil_ph": 6.5})
        assert rec.status_code == 200 and len(rec.json()["recommendations"]) >= 1

        prod_hist = client.get("/api/agriculture/production?state=Maharashtra&limit=5", headers=auth_h)
        assert prod_hist.status_code == 200 and len(prod_hist.json()["records"]) == 5

        soil = client.get("/api/agriculture/soil?state=Maharashtra&limit=5", headers=auth_h)
        assert soil.status_code == 200 and len(soil.json()["records"]) == 5

        dis = client.get("/api/disease/reference?crop=Tomato", headers=auth_h)
        assert dis.status_code == 200 and len(dis.json()["references"]) >= 9

        fert = client.get("/api/agriculture/fertilizer-reference?crop=Cotton", headers=auth_h)
        assert fert.status_code == 200 and len(fert.json()["references"]) >= 1

        print("[PASS] All FastAPI endpoints verified end-to-end against live Supabase DB!")
    finally:
        if uid:
            cur.execute("DELETE FROM auth.users WHERE id = %s", (uid,))
            conn.commit()
        conn.close()


if __name__ == "__main__":
    main()
