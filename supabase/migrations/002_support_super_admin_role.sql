-- Idempotent migration to support super_admin alongside admin, expert, and farmer roles.

DO $$
DECLARE
    v_constraint TEXT;
BEGIN
    SELECT conname INTO v_constraint
    FROM pg_constraint
    WHERE conrelid = 'public.profiles'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%role%';

    IF v_constraint IS NOT NULL THEN
        EXECUTE format('ALTER TABLE public.profiles DROP CONSTRAINT %I', v_constraint);
    END IF;
END $$;

ALTER TABLE public.profiles
    ADD CONSTRAINT profiles_role_check
    CHECK (role IN ('farmer', 'expert', 'admin', 'super_admin'));

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role TEXT;
BEGIN
    IF auth.role() = 'service_role' THEN
        RETURN TRUE;
    END IF;
    IF COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('admin', 'super_admin') THEN
        RETURN TRUE;
    END IF;
    SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
    RETURN v_role IN ('admin', 'super_admin');
END;
$$;

CREATE OR REPLACE FUNCTION public.is_expert()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role TEXT;
BEGIN
    IF auth.role() = 'service_role' THEN
        RETURN TRUE;
    END IF;
    IF COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('expert', 'admin', 'super_admin') THEN
        RETURN TRUE;
    END IF;
    SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
    RETURN v_role IN ('expert', 'admin', 'super_admin');
END;
$$;

CREATE OR REPLACE FUNCTION public.protect_profile_role()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
BEGIN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
        IF current_user IN ('postgres', 'supabase_admin')
           OR COALESCE(auth.role(), '') = 'service_role'
           OR COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'super_admin' THEN
            RETURN NEW;
        END IF;
        RAISE EXCEPTION 'Only authorised super administrators can modify user roles.'
            USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END;
$$;
