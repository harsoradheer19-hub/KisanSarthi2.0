-- Idempotent migration: Super Admin permanent ban & uplift controls

ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS is_banned BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS banned_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS banned_reason TEXT,
    ADD COLUMN IF NOT EXISTS banned_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_profiles_is_banned ON public.profiles(is_banned);

-- Ensure banned accounts never pass admin/expert helper checks
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_role TEXT;
    v_banned BOOLEAN;
BEGIN
    IF auth.role() = 'service_role' THEN
        RETURN TRUE;
    END IF;
    SELECT role, COALESCE(is_banned, FALSE)
      INTO v_role, v_banned
    FROM public.profiles
    WHERE id = auth.uid();

    IF v_banned THEN
        RETURN FALSE;
    END IF;
    IF COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('admin', 'super_admin') THEN
        RETURN TRUE;
    END IF;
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
    v_banned BOOLEAN;
BEGIN
    IF auth.role() = 'service_role' THEN
        RETURN TRUE;
    END IF;
    SELECT role, COALESCE(is_banned, FALSE)
      INTO v_role, v_banned
    FROM public.profiles
    WHERE id = auth.uid();

    IF v_banned THEN
        RETURN FALSE;
    END IF;
    IF COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('expert', 'admin', 'super_admin') THEN
        RETURN TRUE;
    END IF;
    RETURN v_role IN ('expert', 'admin', 'super_admin');
END;
$$;

-- Protect BOTH role and ban columns so ONLY super_admin / service_role / postgres can modify them
CREATE OR REPLACE FUNCTION public.protect_profile_role()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_is_privileged BOOLEAN;
BEGIN
    v_is_privileged := (
        current_user IN ('postgres', 'supabase_admin')
        OR COALESCE(auth.role(), '') = 'service_role'
        OR COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'super_admin'
    );

    IF NEW.role IS DISTINCT FROM OLD.role THEN
        IF NOT v_is_privileged THEN
            RAISE EXCEPTION 'Only authorised super administrators can modify user roles.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    IF (NEW.is_banned IS DISTINCT FROM OLD.is_banned)
       OR (NEW.banned_at IS DISTINCT FROM OLD.banned_at)
       OR (NEW.banned_reason IS DISTINCT FROM OLD.banned_reason)
       OR (NEW.banned_by IS DISTINCT FROM OLD.banned_by) THEN
        IF NOT v_is_privileged THEN
            RAISE EXCEPTION 'Only authorised super administrators can ban or uplift user bans.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;
