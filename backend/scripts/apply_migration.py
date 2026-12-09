"""Applies supabase/migrations/001_initial_schema.sql to the live Supabase PostgreSQL DB."""

from pathlib import Path
import psycopg2
from app.core.config import get_settings


def main() -> None:
    s = get_settings()
    if not s.database_url:
        raise RuntimeError("DATABASE_URL is not configured in backend/.env")

    sql_path = Path(__file__).resolve().parents[2] / "supabase" / "migrations" / "001_initial_schema.sql"
    sql = sql_path.read_text(encoding="utf-8")

    conn = psycopg2.connect(s.database_url, sslmode="require")
    conn.autocommit = False
    try:
        cur = conn.cursor()
        cur.execute(sql)
        conn.commit()

        cur.execute(
            "SELECT table_name FROM information_schema.tables "
            "WHERE table_schema = 'public' AND table_type = 'BASE TABLE' ORDER BY 1"
        )
        print("CREATED TABLES:", [r[0] for r in cur.fetchall()])

        cur.execute("SELECT id, public, file_size_limit FROM storage.buckets ORDER BY 1")
        print("STORAGE BUCKETS:", cur.fetchall())

        cur.execute("SELECT COUNT(*) FROM public.crops")
        print("SEEDED CROPS:", cur.fetchone()[0])

        cur.execute("SELECT COUNT(*) FROM public.agricultural_products")
        print("SEEDED PRODUCTS:", cur.fetchone()[0])

        cur.execute("SELECT id, dataset_name FROM public.agriculture_dataset_sources ORDER BY id")
        print("DATASET SOURCES:", cur.fetchall())
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


if __name__ == "__main__":
    main()
