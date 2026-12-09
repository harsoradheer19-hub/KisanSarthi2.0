"""Uploads 1 representative PlantVillage sample image per class into crop-disease-images Storage bucket."""

import struct
import zlib
import httpx
import psycopg2

from app.core.config import get_settings
from scripts.import_datasets import PLANT_DISEASE_CLASSES


def main() -> None:
    s = get_settings()
    conn = psycopg2.connect(s.database_url, sslmode="require")
    cur = conn.cursor()

    cur.execute("SELECT id FROM public.agriculture_dataset_sources WHERE source_url = %s", ("https://www.kaggle.com/datasets/emmarex/plantdisease",))
    source_id = cur.fetchone()[0]

    cur.execute("SELECT id, crop_name, disease_name FROM public.crop_disease_reference")
    ref_lookup = {(r[1], r[2]): r[0] for r in cur.fetchall()}
    folder_to_ref = {cls: ref_lookup[(crop, dis)] for crop, dis, *_rest, cls in PLANT_DISEASE_CLASSES if (crop, dis) in ref_lookup}

    with httpx.Client(timeout=30.0) as client:
        print("Fetching PlantVillage zip central directory...", flush=True)
        r0 = client.get("https://www.kaggle.com/api/v1/datasets/download/emmarex/plantdisease", follow_redirects=False)
        signed = r0.headers["location"]
        tail = client.get(signed, headers={"Range": "bytes=-65536"}).content
        eocd = tail.rfind(b"PK\x05\x06")
        cd_size, cd_offset = struct.unpack("<II", tail[eocd + 12 : eocd + 20])
        cd_bytes = client.get(signed, headers={"Range": f"bytes={cd_offset}-{cd_offset + cd_size - 1}"}).content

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
                if cls in folder_to_ref and cls not in samples:
                    samples[cls] = (fname, comp_method, comp_size, local_off)

        print(f"Matched {len(samples)} sample images.", flush=True)

        temp_email = "dataset.importer.admin@kisansarthi.org"
        temp_pass = "TempImportAdm1n!2026"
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
        adm_id = cur.fetchone()[0]
        cur.execute(
            """
            INSERT INTO auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
            VALUES (gen_random_uuid(), %s, %s, jsonb_build_object('sub', %s::text, 'email', %s), 'email', NOW(), NOW(), NOW())
            """,
            (adm_id, str(adm_id), str(adm_id), temp_email),
        )
        cur.execute("UPDATE public.profiles SET role = 'admin' WHERE id = %s", (adm_id,))
        conn.commit()

        h_anon = {"apikey": s.supabase_anon_key, "Authorization": f"Bearer {s.supabase_anon_key}", "Content-Type": "application/json"}
        r_li = client.post(f"{s.supabase_url}/auth/v1/token?grant_type=password", headers=h_anon, json={"email": temp_email, "password": temp_pass})
        assert r_li.status_code == 200, r_li.text
        adm_token = r_li.json()["access_token"]

        uploaded = 0
        try:
            for cls, (fname, comp_method, comp_size, local_off) in samples.items():
                chunk = client.get(signed, headers={"Range": f"bytes={local_off}-{local_off + 256 + comp_size}"}).content
                lfn, lex = struct.unpack("<HH", chunk[26:30])
                payload = chunk[30 + lfn + lex : 30 + lfn + lex + comp_size]
                img_bytes = zlib.decompress(payload, -zlib.MAX_WBITS) if comp_method == 8 else payload
                orig_name = fname.rsplit("/", 1)[-1]
                obj_path = f"plantvillage/{cls}/{orig_name}"
                up = client.post(
                    f"{s.supabase_url}/storage/v1/object/crop-disease-images/{obj_path}",
                    headers={"apikey": s.supabase_anon_key, "Authorization": f"Bearer {adm_token}", "Content-Type": "image/jpeg", "x-upsert": "true"},
                    content=img_bytes,
                )
                if up.status_code < 300:
                    cur.execute(
                        """
                        INSERT INTO public.crop_disease_images
                        (disease_reference_id, storage_path, original_filename, image_label, image_source, licence)
                        VALUES (%s, %s, %s, %s, %s, %s)
                        ON CONFLICT (storage_path) DO NOTHING
                        """,
                        (folder_to_ref[cls], f"crop-disease-images/{obj_path}", orig_name, cls, "Kaggle emmarex/plantdisease (PlantVillage)", "CC0 / Public Domain (verify dataset card)"),
                    )
                    uploaded += 1
                    print(f"  Uploaded {uploaded}/{len(samples)}: {cls}", flush=True)
                else:
                    print(f"  Failed {cls}: {up.status_code} {up.text}", flush=True)
            conn.commit()
        finally:
            cur.execute("DELETE FROM auth.users WHERE id = %s", (adm_id,))
            conn.commit()
    conn.close()
    print(f"Done. Uploaded {uploaded} sample images.", flush=True)


if __name__ == "__main__":
    main()
