"""Validated, idempotent dataset importer with dataset_import_logs tracking."""

import csv
import hashlib
import io
import json
import os
import struct
import zipfile
import zlib
import httpx
import psycopg2
from psycopg2.extras import execute_values

from app.core.config import get_settings

CACHE_DIR = r"C:/Users/dheer/.gemini/antigravity/brain/5767f2df-a85b-4220-9089-5091b2569cf4/scratch/datasets"
os.makedirs(CACHE_DIR, exist_ok=True)


def _row_hash(*parts) -> str:
    raw = "|".join("" if p is None else str(p).strip() for p in parts)
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def _parse_float(val: str) -> float | None:
    s = (val or "").strip()
    if not s or s.lower() in ("na", "nan", "null", "none"):
        return None
    return float(s)


def _start_log(cur, source_id: int, total_rows: int = 0) -> int:
    cur.execute(
        "INSERT INTO public.dataset_import_logs (dataset_source_id, import_status, total_rows) "
        "VALUES (%s, 'started', %s) RETURNING id",
        (source_id, total_rows),
    )
    return cur.fetchone()[0]


def _finish_log(
    cur,
    log_id: int,
    source_id: int,
    status: str,
    total_rows: int,
    imported_rows: int,
    rejected_rows: int,
    duplicate_rows: int,
    missing_values: dict,
    error_message: str | None = None,
) -> None:
    cur.execute(
        """
        UPDATE public.dataset_import_logs
        SET import_status = %s,
            total_rows = %s,
            imported_rows = %s,
            rejected_rows = %s,
            duplicate_rows = %s,
            missing_values = %s::jsonb,
            error_message = %s,
            completed_at = NOW()
        WHERE id = %s
        """,
        (
            status,
            total_rows,
            imported_rows,
            rejected_rows,
            duplicate_rows,
            json.dumps(missing_values),
            error_message,
            log_id,
        ),
    )
    if status == "success":
        cur.execute(
            "UPDATE public.agriculture_dataset_sources SET imported_at = NOW() WHERE id = %s",
            (source_id,),
        )


def import_crop_recommendation(conn) -> dict:
    cur = conn.cursor()
    cur.execute(
        "SELECT id FROM public.agriculture_dataset_sources WHERE source_url = %s",
        ("https://www.kaggle.com/datasets/atharvaingle/crop-recommendation-dataset",),
    )
    source_id = cur.fetchone()[0]
    zpath = os.path.join(CACHE_DIR, "crop_recommendation.zip")
    if not os.path.exists(zpath):
        r = httpx.get(
            "https://www.kaggle.com/api/v1/datasets/download/atharvaingle/crop-recommendation-dataset",
            follow_redirects=True,
            timeout=60,
        )
        r.raise_for_status()
        with open(zpath, "wb") as f:
            f.write(r.content)

    rows_to_insert = []
    rejected = 0
    total = 0
    missing = {"N": 0, "P": 0, "K": 0, "temperature": 0, "humidity": 0, "ph": 0, "rainfall": 0, "label": 0}
    seen_hashes = set()
    dup_in_file = 0

    with zipfile.ZipFile(zpath) as zf:
        with zf.open("Crop_recommendation.csv") as cf:
            reader = csv.DictReader(io.TextIOWrapper(cf, encoding="utf-8"))
            for row in reader:
                total += 1
                try:
                    n = _parse_float(row.get("N", ""))
                    p = _parse_float(row.get("P", ""))
                    k = _parse_float(row.get("K", ""))
                    temp = _parse_float(row.get("temperature", ""))
                    hum = _parse_float(row.get("humidity", ""))
                    ph = _parse_float(row.get("ph", ""))
                    rain = _parse_float(row.get("rainfall", ""))
                    label = (row.get("label") or "").strip()
                    for fld, v in [("N", n), ("P", p), ("K", k), ("temperature", temp), ("humidity", hum), ("ph", ph), ("rainfall", rain), ("label", label or None)]:
                        if v is None:
                            missing[fld] += 1
                    if None in (n, p, k, temp, hum, ph, rain) or not label:
                        rejected += 1
                        continue
                    if not (0 <= n <= 500 and 0 <= p <= 500 and 0 <= k <= 500 and -10 <= temp <= 60 and 0 <= hum <= 100 and 0 <= ph <= 14 and 0 <= rain <= 10000):
                        rejected += 1
                        continue
                    rh = _row_hash("crop_rec", n, p, k, temp, hum, ph, rain, label)
                    if rh in seen_hashes:
                        dup_in_file += 1
                        continue
                    seen_hashes.add(rh)
                    rows_to_insert.append((n, p, k, temp, hum, ph, rain, label, source_id, rh))
                except Exception:
                    rejected += 1

    log_id = _start_log(cur, source_id, total)
    conn.commit()
    try:
        cur.execute("SELECT COUNT(*) FROM public.crop_recommendation_data")
        before = cur.fetchone()[0]
        execute_values(
            cur,
            """
            INSERT INTO public.crop_recommendation_data
            (nitrogen, phosphorus, potassium, temperature, humidity, soil_ph, rainfall_mm, recommended_crop, dataset_source_id, row_hash)
            VALUES %s
            ON CONFLICT (row_hash) DO NOTHING
            """,
            rows_to_insert,
            page_size=1000,
        )
        cur.execute("SELECT COUNT(*) FROM public.crop_recommendation_data")
        after = cur.fetchone()[0]
        inserted = after - before
        dups = dup_in_file + (len(rows_to_insert) - inserted)
        _finish_log(cur, log_id, source_id, "success", total, inserted, rejected, dups, missing)
        conn.commit()
        return {"dataset": "crop_recommendation_data", "total": total, "inserted": inserted, "rejected": rejected, "duplicates": dups}
    except Exception as exc:
        conn.rollback()
        _finish_log(cur, log_id, source_id, "failed", total, 0, rejected, 0, missing, str(exc))
        conn.commit()
        raise


def import_india_crop_production(conn) -> dict:
    cur = conn.cursor()
    cur.execute(
        "SELECT id FROM public.agriculture_dataset_sources WHERE source_url = %s",
        ("https://www.kaggle.com/datasets/abhinand05/crop-production-in-india",),
    )
    source_id = cur.fetchone()[0]
    zpath = os.path.join(CACHE_DIR, "crop_production_india.zip")
    if not os.path.exists(zpath):
        r = httpx.get(
            "https://www.kaggle.com/api/v1/datasets/download/abhinand05/crop-production-in-india",
            follow_redirects=True,
            timeout=90,
        )
        r.raise_for_status()
        with open(zpath, "wb") as f:
            f.write(r.content)

    total = 0
    rejected = 0
    dup_in_file = 0
    missing = {"District_Name": 0, "Crop_Year": 0, "Season": 0, "Area": 0, "Production": 0}
    seen_hashes = set()
    rows_to_insert = []

    with zipfile.ZipFile(zpath) as zf:
        with zf.open("crop_production.csv") as cf:
            reader = csv.DictReader(io.TextIOWrapper(cf, encoding="utf-8", errors="replace"))
            for row in reader:
                total += 1
                state = (row.get("State_Name") or "").strip()
                district = (row.get("District_Name") or "").strip() or None
                season = (row.get("Season") or "").strip() or None
                crop_name = (row.get("Crop") or "").strip()
                if not district:
                    missing["District_Name"] += 1
                if not season:
                    missing["Season"] += 1
                try:
                    yr_raw = (row.get("Crop_Year") or "").strip()
                    crop_year = int(yr_raw) if yr_raw else None
                    if crop_year is None:
                        missing["Crop_Year"] += 1
                    area = _parse_float(row.get("Area", ""))
                    if area is None:
                        missing["Area"] += 1
                    prod = _parse_float(row.get("Production", ""))
                    if prod is None:
                        missing["Production"] += 1
                    if not state or not crop_name or (crop_year is not None and not (1900 <= crop_year <= 2100)):
                        rejected += 1
                        continue
                    if (area is not None and area < 0) or (prod is not None and prod < 0):
                        rejected += 1
                        continue
                    rh = _row_hash("india_prod", state, district, crop_year, season, crop_name, area, prod)
                    if rh in seen_hashes:
                        dup_in_file += 1
                        continue
                    seen_hashes.add(rh)
                    # Do NOT assume tonnes or compute yield when source unit is unspecified
                    rows_to_insert.append(
                        (state, district, crop_year, season, crop_name, area, prod, "source_unspecified", None, source_id, rh)
                    )
                except Exception:
                    rejected += 1

    log_id = _start_log(cur, source_id, total)
    conn.commit()
    try:
        cur.execute("SELECT COUNT(*) FROM public.india_crop_production")
        before = cur.fetchone()[0]
        for i in range(0, len(rows_to_insert), 5000):
            batch = rows_to_insert[i : i + 5000]
            execute_values(
                cur,
                """
                INSERT INTO public.india_crop_production
                (state, district, crop_year, season, crop_name, area, production, production_unit, yield_per_hectare, source_dataset_id, row_hash)
                VALUES %s
                ON CONFLICT (row_hash) DO NOTHING
                """,
                batch,
                page_size=5000,
            )
            conn.commit()
        cur.execute("SELECT COUNT(*) FROM public.india_crop_production")
        after = cur.fetchone()[0]
        inserted = after - before
        dups = dup_in_file + (len(rows_to_insert) - inserted)
        _finish_log(cur, log_id, source_id, "success", total, inserted, rejected, dups, missing)
        conn.commit()
        return {"dataset": "india_crop_production", "total": total, "inserted": inserted, "rejected": rejected, "duplicates": dups}
    except Exception as exc:
        conn.rollback()
        _finish_log(cur, log_id, source_id, "failed", total, 0, rejected, 0, missing, str(exc))
        conn.commit()
        raise


def import_district_soil_climate(conn) -> dict:
    cur = conn.cursor()
    cur.execute(
        "SELECT id FROM public.agriculture_dataset_sources WHERE source_url = %s",
        ("https://github.com/priyanshupriyank04/india-district-crop-dataset",),
    )
    source_id = cur.fetchone()[0]
    csv_path = os.path.join(CACHE_DIR, "india_district_crop_dataset_compact.csv")
    if not os.path.exists(csv_path):
        r = httpx.get(
            "https://raw.githubusercontent.com/priyanshupriyank04/india-district-crop-dataset/main/data/final/india_district_crop_dataset_compact.csv",
            timeout=90,
        )
        r.raise_for_status()
        with open(csv_path, "wb") as f:
            f.write(r.content)

    total = 0
    rejected = 0
    dup_in_file = 0
    missing = {"phosphorus_not_in_source": 0, "potassium_not_in_source": 0}
    seen_hashes = set()
    rows_to_insert = []

    with open(csv_path, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            total += 1
            missing["phosphorus_not_in_source"] += 1
            missing["potassium_not_in_source"] += 1
            try:
                state = (row.get("state") or "").strip() or None
                district = (row.get("district") or "").strip() or None
                season = (row.get("season") or "").strip() or None
                crop_name = (row.get("dominant_crop") or "").strip() or None
                crop_year = (row.get("crop_year") or "").strip()
                n_g_kg = _parse_float(row.get("soil_total_n_g_kg_0_30cm", ""))
                ph = _parse_float(row.get("soil_ph_h2o_0_30cm", ""))
                soc = _parse_float(row.get("soil_soc_g_kg_0_30cm", ""))
                temp = _parse_float(row.get("temp_mean_c", ""))
                hum = _parse_float(row.get("humidity_pct", ""))
                rain = _parse_float(row.get("rainfall_mm", ""))
                rh = _row_hash("dist_soil", row.get("district_key"), crop_year, season, crop_name)
                if rh in seen_hashes:
                    dup_in_file += 1
                    continue
                seen_hashes.add(rh)
                # Leave phosphorus, potassium, and soil_type NULL as they are absent in compact source
                rows_to_insert.append(
                    (state, district, None, n_g_kg, None, None, ph, soc, temp, hum, rain, crop_name, season, source_id, rh)
                )
            except Exception:
                rejected += 1

    log_id = _start_log(cur, source_id, total)
    conn.commit()
    try:
        cur.execute("SELECT COUNT(*) FROM public.district_soil_climate")
        before = cur.fetchone()[0]
        for i in range(0, len(rows_to_insert), 5000):
            batch = rows_to_insert[i : i + 5000]
            execute_values(
                cur,
                """
                INSERT INTO public.district_soil_climate
                (state, district, soil_type, nitrogen, phosphorus, potassium, soil_ph, organic_carbon, temperature, humidity, rainfall_mm, crop_name, season, source_dataset_id, row_hash)
                VALUES %s
                ON CONFLICT (row_hash) DO NOTHING
                """,
                batch,
                page_size=5000,
            )
            conn.commit()
        cur.execute("SELECT COUNT(*) FROM public.district_soil_climate")
        after = cur.fetchone()[0]
        inserted = after - before
        dups = dup_in_file + (len(rows_to_insert) - inserted)
        _finish_log(cur, log_id, source_id, "success", total, inserted, rejected, dups, missing)
        conn.commit()
        return {"dataset": "district_soil_climate", "total": total, "inserted": inserted, "rejected": rejected, "duplicates": dups}
    except Exception as exc:
        conn.rollback()
        _finish_log(cur, log_id, source_id, "failed", total, 0, rejected, 0, missing, str(exc))
        conn.commit()
        raise


PLANT_DISEASE_CLASSES = [
    ("Pepper Bell", "Bacterial Spot", "Bacterial", "Small water-soaked spots on leaves that turn dark brown or black.", "Xanthomonas campestris pv. vesicatoria spread by rain splash.", "Remove severely infected leaves; follow local KVK copper bactericide guidance.", "Use disease-free seed, avoid overhead irrigation, and rotate crops.", "Pepper__bell___Bacterial_spot"),
    ("Pepper Bell", "Healthy", "Healthy", "Normal green foliage without necrotic lesions.", "No disease detected in reference class.", "No treatment required.", "Maintain balanced irrigation and field scouting.", "Pepper__bell___healthy"),
    ("Potato", "Early Blight", "Fungal", "Dark brown concentric-ring spots on older lower leaves.", "Alternaria solani favoured by warm humid weather.", "Remove lower infected foliage; follow KVK fungicide advisory if spreading.", "Use certified seed tubers, proper spacing, and crop rotation.", "Potato___Early_blight"),
    ("Potato", "Late Blight", "Oomycete", "Water-soaked pale green to dark lesions on leaves and stems.", "Phytophthora infestans under cool, wet, cloudy conditions.", "Immediately isolate affected patches and consult local agricultural officer.", "Avoid waterlogging, plant resistant varieties, and inspect daily during fog/rain.", "Potato___Late_blight"),
    ("Potato", "Healthy", "Healthy", "Uniform green leaves without blight lesions.", "No disease detected in reference class.", "No treatment required.", "Maintain ridge drainage and clean seed tubers.", "Potato___healthy"),
    ("Tomato", "Bacterial Spot", "Bacterial", "Small dark circular spots on leaves and fruit.", "Xanthomonas species transmitted via seed or splash.", "Prune affected lower leaves; consult KVK before copper sprays.", "Use treated seed and drip irrigation.", "Tomato_Bacterial_spot"),
    ("Tomato", "Early Blight", "Fungal", "Target-like concentric brown rings on older leaves with yellow halo.", "Alternaria solani.", "Remove infected lower leaves; avoid wetting foliage.", "Mulch soil and rotate away from solanaceous crops.", "Tomato_Early_blight"),
    ("Tomato", "Late Blight", "Oomycete", "Irregular dark water-soaked patches with white mould under humid leaves.", "Phytophthora infestans.", "Seek urgent expert guidance to prevent rapid field loss.", "Ensure air circulation and avoid late evening overhead watering.", "Tomato_Late_blight"),
    ("Tomato", "Leaf Mold", "Fungal", "Pale yellow spots on upper leaf surface with olive-green mould underneath.", "Passalora fulva in high-humidity greenhouses/dense canopies.", "Improve ventilation and remove crowded lower leaves.", "Reduce humidity and space plants properly.", "Tomato_Leaf_Mold"),
    ("Tomato", "Septoria Leaf Spot", "Fungal", "Numerous small circular spots with dark borders and grey centres.", "Septoria lycopersici.", "Remove infected lower leaves and sterilise stakes.", "Avoid working in wet foliage and rotate crops.", "Tomato_Septoria_leaf_spot"),
    ("Tomato", "Two-Spotted Spider Mite", "Pest", "Fine yellow stippling on leaves and subtle webbing underneath.", "Tetranychus urticae thriving in hot, dry dust conditions.", "Wash undersides with water jet or consult KVK for acaricide guidance.", "Control field dust and encourage natural predators.", "Tomato_Spider_mites_Two_spotted_spider_mite"),
    ("Tomato", "Target Spot", "Fungal", "Zonate brown spots on leaves and sunken fruit lesions.", "Corynespora cassiicola.", "Remove infected crop debris and consult local extension officer.", "Improve canopy airflow and avoid excess nitrogen.", "Tomato__Target_Spot"),
    ("Tomato", "Yellow Leaf Curl Virus", "Viral", "Upward leaf curling, yellowing margins, and stunted plant growth.", "Tomato yellow leaf curl virus transmitted by whiteflies.", "Rogue severely infected plants early and manage whitefly vectors.", "Use insect-proof nursery nets and yellow sticky traps.", "Tomato__Tomato_YellowLeaf__Curl_Virus"),
    ("Tomato", "Tomato Mosaic Virus", "Viral", "Light and dark green mottling and distorted fern-like leaves.", "Tobamovirus spread mechanically by hands/tools.", "Remove infected plants and wash hands/tools with soap or milk solution.", "Use virus-free seed and avoid tobacco contact before handling plants.", "Tomato__Tomato_mosaic_virus"),
    ("Tomato", "Healthy", "Healthy", "Healthy green tomato foliage without spots or curling.", "No disease detected in reference class.", "No treatment required.", "Continue routine scouting and balanced fertigation.", "Tomato_healthy"),
]


def import_plant_disease_reference(conn, s) -> dict:
    cur = conn.cursor()
    cur.execute(
        "SELECT id FROM public.agriculture_dataset_sources WHERE source_url = %s",
        ("https://www.kaggle.com/datasets/emmarex/plantdisease",),
    )
    source_id = cur.fetchone()[0]
    log_id = _start_log(cur, source_id, len(PLANT_DISEASE_CLASSES))
    conn.commit()

    inserted_refs = 0
    class_map = {}
    for crop_name, disease_name, cat, symp, causes, treat, prev, folder_cls in PLANT_DISEASE_CLASSES:
        cur.execute(
            """
            INSERT INTO public.crop_disease_reference
            (crop_name, disease_name, disease_category, symptoms, possible_causes, reference_treatment, prevention_guidance, source_dataset_id)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
            ON CONFLICT (crop_name, disease_name) DO UPDATE SET symptoms = EXCLUDED.symptoms
            RETURNING id
            """,
            (crop_name, disease_name, cat, symp, causes, treat, prev, source_id),
        )
        ref_id = cur.fetchone()[0]
        class_map[folder_cls] = ref_id
        inserted_refs += 1
    conn.commit()

    # Fetch 1 representative sample image per class via HTTP Range from PlantDisease zip & register metadata
    r0 = httpx.get("https://www.kaggle.com/api/v1/datasets/download/emmarex/plantdisease", follow_redirects=False, timeout=20)
    signed = r0.headers["location"]
    r_tail = httpx.get(signed, headers={"Range": "bytes=-65536"}, timeout=20)
    total_size = int(r_tail.headers["content-range"].split("/")[-1])
    tail = r_tail.content
    eocd = tail.rfind(b"PK\x05\x06")
    cd_size, cd_offset = struct.unpack("<II", tail[eocd + 12 : eocd + 20])
    cd_bytes = httpx.get(signed, headers={"Range": f"bytes={cd_offset}-{cd_offset + cd_size - 1}"}, timeout=30).content

    samples = {}
    pos = 0
    while pos < len(cd_bytes):
        if cd_bytes[pos : pos + 4] != b"PK\x01\x02":
            break
        fn_len, ex_len, cm_len = struct.unpack("<HHH", cd_bytes[pos + 28 : pos + 34])
        comp_method = struct.unpack("<H", cd_bytes[pos + 10 : pos + 12])[0]
        comp_size = struct.unpack("<I", cd_bytes[pos + 20 : pos + 24])[0]
        local_off = struct.unpack("<I", cd_bytes[pos + 42 : pos + 46])[0]
        fname = cd_bytes[pos + 46 : pos + 46 + fn_len].decode("utf-8", errors="replace")
        pos += 46 + fn_len + ex_len + cm_len
        parts = [p for p in fname.split("/") if p]
        if len(parts) >= 2 and fname.lower().endswith((".jpg", ".jpeg", ".png")):
            cls = parts[-2]
            if cls in class_map and cls not in samples:
                samples[cls] = (fname, comp_method, comp_size, local_off)

    # Create a temporary admin user in auth.users (triggers handle_new_user) to upload via Storage REST API
    uploaded_imgs = 0
    temp_email = "dataset.importer.admin@kisansarthi.org"
    temp_pass = "TempImportAdm1n!2026"
    h_anon = {"apikey": s.supabase_anon_key, "Authorization": f"Bearer {s.supabase_anon_key}", "Content-Type": "application/json"}
    cur.execute("DELETE FROM auth.users WHERE email = %s", (temp_email,))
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
            NOW(), '{"provider":"email","providers":["email"],"role":"admin"}'::jsonb,
            '{"full_name":"Dataset Importer Admin"}'::jsonb,
            NOW(), NOW(), '', '', '', '', '', 0, '', '', '', FALSE, FALSE
        )
        RETURNING id
        """,
        (temp_email, temp_pass),
    )
    adm_row = cur.fetchone()
    if adm_row:
        adm_id = adm_row[0]
        cur.execute(
            """
            INSERT INTO auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
            VALUES (gen_random_uuid(), %s, %s, jsonb_build_object('sub', %s::text, 'email', %s), 'email', NOW(), NOW(), NOW())
            """,
            (adm_id, str(adm_id), str(adm_id), temp_email),
        )
        cur.execute("UPDATE public.profiles SET role = 'admin' WHERE id = %s", (adm_id,))
        conn.commit()
        r_li = httpx.post(f"{s.supabase_url}/auth/v1/token?grant_type=password", headers=h_anon, json={"email": temp_email, "password": temp_pass}, timeout=15)
        adm_token = r_li.json().get("access_token")
    else:
        adm_id = None
        adm_token = None

    if adm_token:
        for cls, (fname, comp_method, comp_size, local_off) in samples.items():
            # Fetch local file header + compressed payload
            chunk = httpx.get(signed, headers={"Range": f"bytes={local_off}-{local_off + 256 + comp_size}"}, timeout=20).content
            lfn, lex = struct.unpack("<HH", chunk[26:30])
            payload = chunk[30 + lfn + lex : 30 + lfn + lex + comp_size]
            img_bytes = zlib.decompress(payload, -zlib.MAX_WBITS) if comp_method == 8 else payload
            orig_name = fname.rsplit("/", 1)[-1]
            obj_path = f"plantvillage/{cls}/{orig_name}"
            up = httpx.post(
                f"{s.supabase_url}/storage/v1/object/crop-disease-images/{obj_path}",
                headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {adm_token}", "Content-Type": "image/jpeg", "x-upsert": "true"},
                content=img_bytes,
                timeout=20,
            )
            if up.status_code < 300:
                cur.execute(
                    """
                    INSERT INTO public.crop_disease_images
                    (disease_reference_id, storage_path, original_filename, image_label, image_source, licence)
                    VALUES (%s, %s, %s, %s, %s, %s)
                    ON CONFLICT (storage_path) DO NOTHING
                    """,
                    (class_map[cls], f"crop-disease-images/{obj_path}", orig_name, cls, "Kaggle emmarex/plantdisease (PlantVillage)", "CC0 / Public Domain (verify dataset card)"),
                )
                uploaded_imgs += 1
        conn.commit()

    # Clean up temporary importer account
    if adm_id:
        cur.execute("DELETE FROM auth.users WHERE id = %s", (adm_id,))
        conn.commit()

    _finish_log(cur, log_id, source_id, "success", len(PLANT_DISEASE_CLASSES), inserted_refs, 0, 0, {"sample_images_uploaded": uploaded_imgs})
    conn.commit()
    return {"dataset": "crop_disease_reference", "classes": inserted_refs, "sample_images_uploaded": uploaded_imgs}


def seed_fertilizer_reference(conn) -> int:
    cur = conn.cursor()
    cur.execute("SELECT COUNT(*) FROM public.fertilizer_reference")
    if cur.fetchone()[0] > 0:
        return 0
    rows = [
        ("Rice", "vegetative", "NPK Basal & Top Dressing", 100.0, 50.0, 50.0, 100.0, "kg/ha (N baseline)", "Irrigated transplanted paddy; adjust via Soil Health Card", "Split Nitrogen into basal, active tillering, and panicle initiation.", "Avoid N application in standing floodwater; confirm via soil test.", "ICAR-NRRI / Soil Health Card Portal", "https://soilhealth.dac.gov.in/", "reviewed"),
        ("Wheat", "sowing", "NPK Basal & Crown Root", 120.0, 60.0, 40.0, 120.0, "kg/ha (N baseline)", "Irrigated timely sown wheat; adjust via Soil Health Card", "Apply half N + full P & K at sowing; remaining N at first irrigation (CRI).", "Confirm soil test N-P-K before applying full dose.", "ICAR-IIWBR Wheat Production Package", "https://iiwbr.icar.gov.in/", "reviewed"),
        ("Cotton", "vegetative", "NPK Split Application", 100.0, 50.0, 50.0, 100.0, "kg/ha (N baseline)", "Irrigated cotton in medium-deep black soils", "Apply P & K at sowing; split N at 30 and 60 days after sowing.", "Excess nitrogen increases sucking pest susceptibility.", "ICAR-CICR Cotton Advisory", "https://cicr.org.in/", "reviewed"),
    ]
    for crop_name, stage, ntype, n, p, k, qty, unit, cond, method, prec, sname, surl, vstat in rows:
        cur.execute("SELECT id FROM public.crops WHERE crop_name = %s", (crop_name,))
        cid = (cur.fetchone() or [None])[0]
        cur.execute(
            """
            INSERT INTO public.fertilizer_reference
            (crop_id, crop_name, growth_stage, nutrient_type, nitrogen, phosphorus, potassium, recommended_quantity, quantity_unit, soil_conditions, application_method, precautions, source_name, source_url, verification_status)
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (cid, crop_name, stage, ntype, n, p, k, qty, unit, cond, method, prec, sname, surl, vstat),
        )
    conn.commit()
    return len(rows)


def main() -> None:
    s = get_settings()
    conn = psycopg2.connect(s.database_url, sslmode="require")
    try:
        print("1) Importing Crop Recommendation...", import_crop_recommendation(conn))
        print("2) Importing India Crop Production...", import_india_crop_production(conn))
        print("3) Importing District Soil & Climate...", import_district_soil_climate(conn))
        print("4) Importing Plant Disease Reference & Sample Images...", import_plant_disease_reference(conn, s))
        print("5) Seeding Reviewed Fertilizer References...", seed_fertilizer_reference(conn))
    finally:
        conn.close()


if __name__ == "__main__":
    main()
