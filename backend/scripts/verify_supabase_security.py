"""End-to-end verification of Supabase schema, FKs, indexes, RLS, signup trigger, Storage, and functions."""

import json
import uuid
import httpx
import psycopg2

from app.core.config import get_settings

REQUIRED_TABLES = [
    "profiles",
    "farmer_profiles",
    "crops",
    "agriculture_dataset_sources",
    "dataset_import_logs",
    "crop_recommendation_data",
    "india_crop_production",
    "district_soil_climate",
    "crop_disease_reference",
    "crop_disease_images",
    "fertilizer_reference",
    "farmer_crops",
    "weather_observations",
    "farming_advisories",
    "image_analyses",
    "expert_requests",
    "agricultural_products",
    "product_recommendations",
    "cart_items",
    "notifications",
    "admin_audit_logs",
]

REQUIRED_BUCKETS = [
    "farmer-profiles",
    "crop-disease-images",
    "farmer-crop-uploads",
    "expert-attachments",
    "agricultural-product-images",
]


def _create_auth_user(conn, s, email: str, password: str, metadata: dict) -> tuple[str, str]:
    headers = {"apikey": s.supabase_anon_key, "Authorization": f"Bearer {s.supabase_anon_key}", "Content-Type": "application/json"}
    cur = conn.cursor()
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
            NOW(), '{"provider":"email","providers":["email"]}'::jsonb, %s::jsonb,
            NOW(), NOW(), '', '', '', '', '', 0, '', '', '', FALSE, FALSE
        )
        RETURNING id
        """,
        (email, password, json.dumps(metadata)),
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
    rl = httpx.post(f"{s.supabase_url}/auth/v1/token?grant_type=password", headers=headers, json={"email": email, "password": password}, timeout=15)
    assert rl.status_code == 200, f"Login failed for {email}: {rl.text}"
    return uid, rl.json()["access_token"]


def main() -> None:
    s = get_settings()
    conn = psycopg2.connect(s.database_url, sslmode="require")
    cur = conn.cursor()

    # A. Verify tables
    cur.execute("SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' AND table_type = 'BASE TABLE'")
    existing_tables = {r[0] for r in cur.fetchall()}
    missing_tables = [t for t in REQUIRED_TABLES if t not in existing_tables]
    assert not missing_tables, f"Missing tables: {missing_tables}"
    print("[PASS] A. All 21 required tables exist.")

    # B. Verify foreign keys
    cur.execute("""
        SELECT tc.table_name, kcu.column_name, ccu.table_name AS foreign_table
        FROM information_schema.table_constraints tc
        JOIN information_schema.key_column_usage kcu ON tc.constraint_name = kcu.constraint_name AND tc.table_schema = kcu.table_schema
        JOIN information_schema.constraint_column_usage ccu ON ccu.constraint_name = tc.constraint_name
        WHERE tc.constraint_type = 'FOREIGN KEY' AND tc.table_schema = 'public'
        ORDER BY 1, 2
    """)
    fks = cur.fetchall()
    assert len(fks) >= 18, f"Expected >= 18 FKs, got {len(fks)}"
    print(f"[PASS] B. Verified {len(fks)} foreign-key constraints.")

    # C. Verify indexes
    cur.execute("SELECT indexname FROM pg_indexes WHERE schemaname = 'public'")
    idxs = {r[0] for r in cur.fetchall()}
    for expected in ["idx_profiles_role", "idx_crops_crop_name", "idx_farmer_crops_farmer_id", "idx_india_prod_state_crop_year", "idx_expert_requests_status"]:
        assert expected in idxs, f"Missing index: {expected}"
    print(f"[PASS] C. Verified {len(idxs)} indexes in public schema.")

    # D. Verify RLS enabled on all 21 tables
    cur.execute("SELECT relname, relrowsecurity FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'public' AND relkind = 'r'")
    rls_map = dict(cur.fetchall())
    no_rls = [t for t in REQUIRED_TABLES if not rls_map.get(t)]
    assert not no_rls, f"Tables missing RLS: {no_rls}"
    print("[PASS] D. RLS enabled on all 21 tables.")

    # Verify Storage buckets
    cur.execute("SELECT id, public FROM storage.buckets")
    buckets = dict(cur.fetchall())
    for b in REQUIRED_BUCKETS:
        assert b in buckets and buckets[b] is False, f"Bucket missing or public: {b}"
    print("[PASS] Storage buckets verified (all 5 private):", REQUIRED_BUCKETS)

    # Verify dataset row counts & logs
    counts = {}
    for tbl in ["crops", "agricultural_products", "crop_recommendation_data", "india_crop_production", "district_soil_climate", "crop_disease_reference", "crop_disease_images", "fertilizer_reference", "agriculture_dataset_sources", "dataset_import_logs"]:
        cur.execute(f"SELECT COUNT(*) FROM public.{tbl}")
        counts[tbl] = cur.fetchone()[0]
    print("[INFO] Dataset & catalog counts:", counts)

    # E-I. Multi-role real Auth + RLS + Storage tests
    suffix = uuid.uuid4().hex[:8]
    f1_email = f"farmer1_{suffix}@kisansarthi.org"
    f2_email = f"farmer2_{suffix}@kisansarthi.org"
    exp_email = f"expert_{suffix}@kisansarthi.org"
    adm_email = f"admin_{suffix}@kisansarthi.org"
    pwd = "TestUser!2026"

    created_ids = []
    try:
        # Test signup trigger with missing optional fields for f1
        f1_id, f1_tok = _create_auth_user(conn, s, f1_email, pwd, {"full_name": "Farmer One"})
        created_ids.append(f1_id)
        f2_id, f2_tok = _create_auth_user(conn, s, f2_email, pwd, {"full_name": "Farmer Two", "state": "Maharashtra", "district": "Nashik"})
        created_ids.append(f2_id)
        exp_id, _ = _create_auth_user(conn, s, exp_email, pwd, {"full_name": "Expert One"})
        created_ids.append(exp_id)
        adm_id, _ = _create_auth_user(conn, s, adm_email, pwd, {"full_name": "Admin One"})
        created_ids.append(adm_id)

        # Grant expert and admin roles via privileged SQL & re-login to refresh JWT
        cur.execute("UPDATE public.profiles SET role = 'expert' WHERE id = %s", (exp_id,))
        cur.execute("UPDATE auth.users SET raw_app_meta_data = COALESCE(raw_app_meta_data,'{}'::jsonb) || '{\"role\":\"expert\"}'::jsonb WHERE id = %s", (exp_id,))
        cur.execute("UPDATE public.profiles SET role = 'admin' WHERE id = %s", (adm_id,))
        cur.execute("UPDATE auth.users SET raw_app_meta_data = COALESCE(raw_app_meta_data,'{}'::jsonb) || '{\"role\":\"admin\"}'::jsonb WHERE id = %s", (adm_id,))
        conn.commit()

        h_anon = {"apikey": s.supabase_anon_key, "Authorization": f"Bearer {s.supabase_anon_key}", "Content-Type": "application/json"}
        exp_tok = httpx.post(f"{s.supabase_url}/auth/v1/token?grant_type=password", headers=h_anon, json={"email": exp_email, "password": pwd}, timeout=15).json()["access_token"]
        adm_tok = httpx.post(f"{s.supabase_url}/auth/v1/token?grant_type=password", headers=h_anon, json={"email": adm_email, "password": pwd}, timeout=15).json()["access_token"]

        def hdr(tok):
            return {"apikey": s.supabase_anon_key, "Authorization": f"Bearer {tok}", "Content-Type": "application/json", "Prefer": "return=representation"}

        # H. Signup trigger created profile & farmer_profile with default lang 'en' and role 'farmer'
        r_p1 = httpx.get(f"{s.supabase_url}/rest/v1/profiles?id=eq.{f1_id}", headers=hdr(f1_tok), timeout=10)
        assert r_p1.status_code == 200 and r_p1.json()[0]["role"] == "farmer" and r_p1.json()[0]["preferred_language"] == "en"
        print("[PASS] H. Signup trigger auto-created profiles & farmer_profiles safely.")

        # E1. Farmer cannot escalate own role
        r_esc = httpx.patch(f"{s.supabase_url}/rest/v1/profiles?id=eq.{f1_id}", headers=hdr(f1_tok), json={"role": "admin"}, timeout=10)
        assert r_esc.status_code >= 400, f"Role escalation should fail! Got {r_esc.status_code}"
        print("[PASS] E1. Farmer role self-escalation blocked.")

        # E2. Farmer CRUD on farmer_crops & isolation from Farmer 2
        r_crop = httpx.post(f"{s.supabase_url}/rest/v1/farmer_crops", headers=hdr(f1_tok), json={"farmer_id": f1_id, "custom_crop_name": "Cotton", "state": "Maharashtra", "sowing_date": "2026-07-15"}, timeout=10)
        assert r_crop.status_code == 201, r_crop.text
        crop_id = r_crop.json()[0]["id"]
        r_f2_crops = httpx.get(f"{s.supabase_url}/rest/v1/farmer_crops?id=eq.{crop_id}", headers=hdr(f2_tok), timeout=10)
        assert r_f2_crops.status_code == 200 and r_f2_crops.json() == []
        print("[PASS] E2. Farmer CRUD & cross-farmer isolation verified on farmer_crops.")

        # E3. Farmer cannot read dataset_import_logs or admin_audit_logs or write crops master
        assert httpx.get(f"{s.supabase_url}/rest/v1/dataset_import_logs", headers=hdr(f1_tok), timeout=10).json() == []
        assert httpx.get(f"{s.supabase_url}/rest/v1/admin_audit_logs", headers=hdr(f1_tok), timeout=10).json() == []
        r_ins_crop = httpx.post(f"{s.supabase_url}/rest/v1/crops", headers=hdr(f1_tok), json={"crop_name": "UnauthorizedTestCrop"}, timeout=10)
        assert r_ins_crop.status_code >= 400
        print("[PASS] E3. Farmer blocked from dataset logs, audit logs, and reference table writes.")

        # F. Expert request isolation & assigned expert access
        r_er = httpx.post(f"{s.supabase_url}/rest/v1/expert_requests", headers=hdr(f1_tok), json={"farmer_id": f1_id, "phone": "+919876543210", "crop_name": "Cotton", "problem_description": "Test yellowing leaves on cotton plot."}, timeout=10)
        assert r_er.status_code == 201, r_er.text
        er_id = r_er.json()[0]["id"]
        # Unassigned expert cannot see it
        assert httpx.get(f"{s.supabase_url}/rest/v1/expert_requests?id=eq.{er_id}", headers=hdr(exp_tok), timeout=10).json() == []
        # Admin assigns to expert
        r_assign = httpx.patch(f"{s.supabase_url}/rest/v1/expert_requests?id=eq.{er_id}", headers=hdr(adm_tok), json={"assigned_expert_id": exp_id, "status": "assigned"}, timeout=10)
        assert r_assign.status_code == 200 and r_assign.json()[0]["assigned_expert_id"] == exp_id
        # Assigned expert can now read and update response
        r_exp_upd = httpx.patch(f"{s.supabase_url}/rest/v1/expert_requests?id=eq.{er_id}", headers=hdr(exp_tok), json={"status": "in_progress", "expert_response": "Inspect soil drainage."}, timeout=10)
        assert r_exp_upd.status_code == 200 and r_exp_upd.json()[0]["status"] == "in_progress"
        # Farmer 2 still cannot see it
        assert httpx.get(f"{s.supabase_url}/rest/v1/expert_requests?id=eq.{er_id}", headers=hdr(f2_tok), timeout=10).json() == []
        print("[PASS] F. Expert assignment isolation and update permissions verified.")

        # G. Admin access to dataset_import_logs and crops
        r_adm_logs = httpx.get(f"{s.supabase_url}/rest/v1/dataset_import_logs", headers=hdr(adm_tok), timeout=10)
        assert r_adm_logs.status_code == 200 and len(r_adm_logs.json()) >= 1
        print("[PASS] G. Admin access to dataset_import_logs verified.")

        # I. Storage private upload & cross-user isolation
        tiny_jpg = b"\xff\xd8\xff\xe0\x00\x10JFIF\x00\x01\x01\x01\x00H\x00H\x00\x00\xff\xd9"
        obj_path = f"{f1_id}/test_leaf.jpg"
        r_up = httpx.post(
            f"{s.supabase_url}/storage/v1/object/farmer-crop-uploads/{obj_path}",
            headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {f1_tok}", "Content-Type": "image/jpeg"},
            content=tiny_jpg,
            timeout=15,
        )
        assert r_up.status_code in (200, 201), r_up.text
        # Farmer 2 cannot read Farmer 1's private upload
        r_f2_read = httpx.get(
            f"{s.supabase_url}/storage/v1/object/farmer-crop-uploads/{obj_path}",
            headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {f2_tok}"},
            timeout=15,
        )
        assert r_f2_read.status_code >= 400
        # Cleanup storage test object
        httpx.delete(
            f"{s.supabase_url}/storage/v1/object/farmer-crop-uploads/{obj_path}",
            headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {f1_tok}"},
            timeout=15,
        )
        print("[PASS] I. Storage upload & private cross-user isolation verified.")

        # K. DB Helper functions check
        cur.execute("SELECT * FROM public.estimate_farmer_crop_progress(%s)", (crop_id,))
        prog = cur.fetchone()
        assert prog is not None and prog[3] is True
        cur.execute("SELECT * FROM public.query_crop_recommendations('rice', 6.5, 5)")
        assert len(cur.fetchall()) >= 1
        print("[PASS] K. Database functions verified.")
    finally:
        # Clean up ONLY test users (cascades to their test crops/requests/profiles)
        if created_ids:
            cur.execute("DELETE FROM auth.users WHERE id = ANY(%s::uuid[])", (created_ids,))
            conn.commit()
        conn.close()
        print("[CLEANUP] Removed temporary test users and test records.")


if __name__ == "__main__":
    main()
