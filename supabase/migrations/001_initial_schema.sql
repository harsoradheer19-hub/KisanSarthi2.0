-- ============================================================================
-- KISAN SARTHI — Complete Production Supabase PostgreSQL Schema
-- Idempotent migration: safe to re-run without dropping existing data.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- 1. UTILITY TRIGGER FUNCTIONS
-- ============================================================================
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- ============================================================================
-- 2. PROFILES & FARMER PROFILES (Section 4)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT DEFAULT '',
    phone TEXT DEFAULT '',
    email TEXT DEFAULT '',
    profile_image_url TEXT,
    preferred_language TEXT NOT NULL DEFAULT 'en'
        CHECK (preferred_language IN ('en', 'mr', 'hi', 'gu', 'ta', 'kn')),
    role TEXT NOT NULL DEFAULT 'farmer'
        CHECK (role IN ('farmer', 'expert', 'admin')),
    notifications_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.farmer_profiles (
    id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
    state TEXT DEFAULT '',
    district TEXT DEFAULT '',
    village TEXT DEFAULT '',
    pincode TEXT DEFAULT '',
    farm_size NUMERIC(10,2) CHECK (farm_size IS NULL OR farm_size >= 0),
    farm_size_unit TEXT DEFAULT 'acre',
    irrigation_type TEXT,
    soil_type TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Secure non-recursive role helpers (Section 21 & 22)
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
    IF COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin' THEN
        RETURN TRUE;
    END IF;
    SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
    RETURN v_role = 'admin';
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
    IF COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') IN ('expert', 'admin') THEN
        RETURN TRUE;
    END IF;
    SELECT role INTO v_role FROM public.profiles WHERE id = auth.uid();
    RETURN v_role IN ('expert', 'admin');
END;
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.is_expert() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_expert() TO authenticated, service_role;

-- Prevent users from escalating their own role via profile updates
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
           OR COALESCE(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin' THEN
            RETURN NEW;
        END IF;
        RAISE EXCEPTION 'Only authorised administrators can modify user roles.'
            USING ERRCODE = '42501';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_role ON public.profiles;
CREATE TRIGGER trg_protect_profile_role
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.protect_profile_role();

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_farmer_profiles_updated_at ON public.farmer_profiles;
CREATE TRIGGER trg_farmer_profiles_updated_at
    BEFORE UPDATE ON public.farmer_profiles
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Signup trigger: never fails when optional fields are missing & avoids duplicates
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_lang_raw TEXT;
    v_lang TEXT;
BEGIN
    v_lang_raw := LOWER(TRIM(COALESCE(NEW.raw_user_meta_data ->> 'preferred_language', 'en')));
    v_lang := CASE v_lang_raw
        WHEN 'en' THEN 'en'
        WHEN 'english' THEN 'en'
        WHEN 'mr' THEN 'mr'
        WHEN 'marathi' THEN 'mr'
        WHEN 'hi' THEN 'hi'
        WHEN 'hindi' THEN 'hi'
        WHEN 'gu' THEN 'gu'
        WHEN 'gujarati' THEN 'gu'
        WHEN 'ta' THEN 'ta'
        WHEN 'tamil' THEN 'ta'
        WHEN 'kn' THEN 'kn'
        WHEN 'kannada' THEN 'kn'
        ELSE 'en'
    END;

    INSERT INTO public.profiles (
        id, full_name, phone, email, preferred_language, role
    )
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data ->> 'full_name', ''),
        COALESCE(NEW.raw_user_meta_data ->> 'phone', NEW.phone, ''),
        COALESCE(NEW.email, NEW.raw_user_meta_data ->> 'email', ''),
        v_lang,
        'farmer'
    )
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO public.farmer_profiles (
        id, state, district, village
    )
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data ->> 'state', ''),
        COALESCE(NEW.raw_user_meta_data ->> 'district', ''),
        COALESCE(NEW.raw_user_meta_data ->> 'village', '')
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- 3. INDIAN CROP MASTER DATABASE (Section 5)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.crops (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    crop_name TEXT UNIQUE NOT NULL,
    scientific_name TEXT,
    crop_category TEXT,
    crop_description TEXT,
    crop_duration_days INTEGER CHECK (crop_duration_days IS NULL OR crop_duration_days > 0),
    suitable_seasons TEXT[] DEFAULT '{}',
    suitable_states TEXT[] DEFAULT '{}',
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.crops (crop_name, scientific_name, crop_category, crop_description, crop_duration_days, suitable_seasons, suitable_states)
VALUES
    ('Rice', 'Oryza sativa', 'Cereal', 'Staple Kharif and Rabi cereal crop grown across irrigated and rainfed tracts.', 130, ARRAY['Kharif','Rabi','Summer'], ARRAY['West Bengal','Uttar Pradesh','Punjab','Andhra Pradesh','Maharashtra','Tamil Nadu']),
    ('Wheat', 'Triticum aestivum', 'Cereal', 'Major Rabi winter cereal crop across northern and central India.', 125, ARRAY['Rabi'], ARRAY['Uttar Pradesh','Punjab','Haryana','Madhya Pradesh','Rajasthan','Bihar']),
    ('Cotton', 'Gossypium hirsutum', 'Fibre', 'Warm-season fibre crop suited to deep black and medium loamy soils.', 150, ARRAY['Kharif'], ARRAY['Maharashtra','Gujarat','Telangana','Madhya Pradesh','Rajasthan','Haryana']),
    ('Sugarcane', 'Saccharum officinarum', 'Cash Crop', 'Long-duration tropical and subtropical sugar crop.', 330, ARRAY['Whole Year','Kharif'], ARRAY['Uttar Pradesh','Maharashtra','Karnataka','Tamil Nadu','Gujarat']),
    ('Soybean', 'Glycine max', 'Oilseed', 'Rainfed Kharif oilseed and legume crop.', 105, ARRAY['Kharif'], ARRAY['Madhya Pradesh','Maharashtra','Rajasthan','Karnataka']),
    ('Maize', 'Zea mays', 'Cereal', 'Versatile cereal crop cultivated across Kharif, Rabi, and Spring seasons.', 110, ARRAY['Kharif','Rabi','Summer'], ARRAY['Karnataka','Madhya Pradesh','Maharashtra','Bihar','Rajasthan','Telangana']),
    ('Groundnut', 'Arachis hypogaea', 'Oilseed', 'Major oilseed legume suited to well-drained sandy loam soils.', 115, ARRAY['Kharif','Rabi','Summer'], ARRAY['Gujarat','Rajasthan','Tamil Nadu','Andhra Pradesh','Karnataka','Maharashtra']),
    ('Tomato', 'Solanum lycopersicum', 'Vegetable', 'Short-duration horticultural vegetable grown year-round.', 95, ARRAY['Kharif','Rabi','Summer'], ARRAY['Andhra Pradesh','Madhya Pradesh','Karnataka','Maharashtra','Gujarat']),
    ('Onion', 'Allium cepa', 'Vegetable', 'Bulb vegetable grown across Kharif, late Kharif, and Rabi seasons.', 120, ARRAY['Kharif','Rabi'], ARRAY['Maharashtra','Madhya Pradesh','Karnataka','Gujarat','Bihar']),
    ('Chilli', 'Capsicum annuum', 'Spice', 'Warm-season spice and vegetable crop.', 135, ARRAY['Kharif','Rabi'], ARRAY['Andhra Pradesh','Telangana','Madhya Pradesh','Karnataka','Maharashtra']),
    ('Gram', 'Cicer arietinum', 'Pulse', 'Chickpea (Chana), primary Rabi pulse crop.', 110, ARRAY['Rabi'], ARRAY['Madhya Pradesh','Maharashtra','Rajasthan','Uttar Pradesh','Karnataka']),
    ('Tur', 'Cajanus cajan', 'Pulse', 'Pigeon pea (Arhar), long-duration Kharif pulse crop.', 165, ARRAY['Kharif'], ARRAY['Maharashtra','Karnataka','Madhya Pradesh','Uttar Pradesh','Gujarat']),
    ('Jowar', 'Sorghum bicolor', 'Millet', 'Drought-tolerant sorghum cultivated in Kharif and Rabi.', 115, ARRAY['Kharif','Rabi'], ARRAY['Maharashtra','Karnataka','Rajasthan','Madhya Pradesh']),
    ('Bajra', 'Pennisetum glaucum', 'Millet', 'Pearl millet suited to arid and semi-arid regions.', 90, ARRAY['Kharif','Summer'], ARRAY['Rajasthan','Uttar Pradesh','Haryana','Gujarat','Maharashtra']),
    ('Mustard', 'Brassica juncea', 'Oilseed', 'Major Rabi winter oilseed crop.', 115, ARRAY['Rabi'], ARRAY['Rajasthan','Haryana','Madhya Pradesh','Uttar Pradesh','Gujarat']),
    ('Potato', 'Solanum tuberosum', 'Vegetable', 'Cool-season tuber crop primarily grown in Rabi.', 100, ARRAY['Rabi'], ARRAY['Uttar Pradesh','West Bengal','Bihar','Gujarat','Punjab'])
ON CONFLICT (crop_name) DO NOTHING;

-- ============================================================================
-- 4. DATASET SOURCE & IMPORT MANAGEMENT (Section 17)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.agriculture_dataset_sources (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    dataset_name TEXT NOT NULL,
    platform TEXT,
    source_url TEXT NOT NULL UNIQUE,
    dataset_version TEXT,
    licence TEXT,
    geographic_coverage TEXT,
    date_range_start DATE,
    date_range_end DATE,
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    imported_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.dataset_import_logs (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    dataset_source_id BIGINT REFERENCES public.agriculture_dataset_sources(id) ON DELETE CASCADE,
    import_status TEXT NOT NULL CHECK (import_status IN ('started', 'success', 'failed')),
    total_rows INTEGER NOT NULL DEFAULT 0,
    imported_rows INTEGER NOT NULL DEFAULT 0,
    rejected_rows INTEGER NOT NULL DEFAULT 0,
    duplicate_rows INTEGER NOT NULL DEFAULT 0,
    missing_values JSONB NOT NULL DEFAULT '{}'::jsonb,
    error_message TEXT,
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);

-- ============================================================================
-- 5. CROP RECOMMENDATION DATASET (Section 6)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.crop_recommendation_data (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    nitrogen NUMERIC(10,3) NOT NULL CHECK (nitrogen >= 0 AND nitrogen <= 500),
    phosphorus NUMERIC(10,3) NOT NULL CHECK (phosphorus >= 0 AND phosphorus <= 500),
    potassium NUMERIC(10,3) NOT NULL CHECK (potassium >= 0 AND potassium <= 500),
    temperature NUMERIC(10,3) NOT NULL CHECK (temperature >= -10 AND temperature <= 60),
    humidity NUMERIC(10,3) NOT NULL CHECK (humidity >= 0 AND humidity <= 100),
    soil_ph NUMERIC(5,2) NOT NULL CHECK (soil_ph >= 0 AND soil_ph <= 14),
    rainfall_mm NUMERIC(10,3) NOT NULL CHECK (rainfall_mm >= 0 AND rainfall_mm <= 10000),
    recommended_crop TEXT NOT NULL,
    dataset_source_id BIGINT REFERENCES public.agriculture_dataset_sources(id) ON DELETE SET NULL,
    row_hash TEXT UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 6. INDIAN CROP PRODUCTION DATASET (Section 7)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.india_crop_production (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    state TEXT NOT NULL,
    district TEXT,
    crop_year INTEGER CHECK (crop_year IS NULL OR (crop_year >= 1900 AND crop_year <= 2100)),
    season TEXT,
    crop_name TEXT NOT NULL,
    area NUMERIC(18,4) CHECK (area IS NULL OR area >= 0),
    production NUMERIC(18,4) CHECK (production IS NULL OR production >= 0),
    production_unit TEXT DEFAULT 'source_unspecified',
    yield_per_hectare NUMERIC(18,4),
    source_dataset_id BIGINT REFERENCES public.agriculture_dataset_sources(id) ON DELETE SET NULL,
    row_hash TEXT UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 7. SOIL & DISTRICT CLIMATE DATABASE (Section 8)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.district_soil_climate (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    state TEXT,
    district TEXT,
    soil_type TEXT,
    nitrogen NUMERIC(10,3),
    phosphorus NUMERIC(10,3),
    potassium NUMERIC(10,3),
    soil_ph NUMERIC(5,2),
    organic_carbon NUMERIC(10,3),
    temperature NUMERIC(10,3),
    humidity NUMERIC(10,3),
    rainfall_mm NUMERIC(10,3),
    crop_name TEXT,
    season TEXT,
    source_dataset_id BIGINT REFERENCES public.agriculture_dataset_sources(id) ON DELETE SET NULL,
    row_hash TEXT UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 8. CROP DISEASE REFERENCE DATABASE (Section 9)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.crop_disease_reference (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    crop_name TEXT NOT NULL,
    disease_name TEXT NOT NULL,
    disease_category TEXT,
    symptoms TEXT,
    possible_causes TEXT,
    reference_treatment TEXT,
    prevention_guidance TEXT,
    source_dataset_id BIGINT REFERENCES public.agriculture_dataset_sources(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (crop_name, disease_name)
);

CREATE TABLE IF NOT EXISTS public.crop_disease_images (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    disease_reference_id BIGINT REFERENCES public.crop_disease_reference(id) ON DELETE CASCADE,
    storage_path TEXT NOT NULL UNIQUE,
    original_filename TEXT,
    image_label TEXT,
    image_source TEXT,
    licence TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 9. FERTILISER & NUTRIENT REFERENCE (Section 10)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.fertilizer_reference (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    crop_id BIGINT REFERENCES public.crops(id) ON DELETE SET NULL,
    crop_name TEXT,
    growth_stage TEXT,
    nutrient_type TEXT,
    nitrogen NUMERIC(10,3),
    phosphorus NUMERIC(10,3),
    potassium NUMERIC(10,3),
    recommended_quantity NUMERIC(12,3),
    quantity_unit TEXT,
    soil_conditions TEXT,
    application_method TEXT,
    precautions TEXT,
    source_name TEXT,
    source_url TEXT,
    verification_status TEXT NOT NULL DEFAULT 'unverified'
        CHECK (verification_status IN ('unverified', 'reviewed', 'approved', 'rejected')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 10. FARMER REGISTERED CROPS (Section 11)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.farmer_crops (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    crop_id BIGINT REFERENCES public.crops(id) ON DELETE SET NULL,
    custom_crop_name TEXT,
    state TEXT DEFAULT '',
    district TEXT DEFAULT '',
    village TEXT DEFAULT '',
    farm_area NUMERIC(10,2) CHECK (farm_area IS NULL OR farm_area >= 0),
    area_unit TEXT DEFAULT 'acre',
    sowing_date DATE,
    expected_harvest_date DATE,
    growth_stage TEXT CHECK (
        growth_stage IS NULL OR growth_stage IN (
            'preparation', 'sowing', 'germination', 'vegetative',
            'flowering', 'fruiting', 'maturity', 'harvesting', 'completed'
        )
    ),
    notes TEXT DEFAULT '',
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'completed', 'planned', 'archived')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_farmer_crops_updated_at ON public.farmer_crops;
CREATE TRIGGER trg_farmer_crops_updated_at
    BEFORE UPDATE ON public.farmer_crops
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 11. WEATHER OBSERVATIONS (Section 12)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.weather_observations (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    farmer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    state TEXT,
    district TEXT,
    latitude NUMERIC(10,7),
    longitude NUMERIC(10,7),
    temperature NUMERIC(8,2),
    feels_like NUMERIC(8,2),
    humidity NUMERIC(8,2),
    rainfall_mm NUMERIC(10,2),
    wind_speed NUMERIC(8,2),
    weather_condition TEXT,
    source TEXT NOT NULL DEFAULT 'OpenWeatherMap',
    observed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 12. AI FARMING ADVISORIES & IMAGE ANALYSES (Section 13)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.farming_advisories (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    farmer_crop_id BIGINT REFERENCES public.farmer_crops(id) ON DELETE SET NULL,
    crop_name TEXT NOT NULL,
    problem_category TEXT,
    problem_description TEXT,
    problem_duration TEXT,
    additional_details TEXT,
    input_language TEXT,
    ai_provider TEXT CHECK (ai_provider IN ('Groq', 'Gemini', 'Other')),
    advisory_status TEXT NOT NULL DEFAULT 'completed',
    possible_causes JSONB NOT NULL DEFAULT '[]'::jsonb,
    recommended_actions JSONB NOT NULL DEFAULT '[]'::jsonb,
    precautions JSONB NOT NULL DEFAULT '[]'::jsonb,
    expert_escalation_required BOOLEAN NOT NULL DEFAULT FALSE,
    source_references JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.image_analyses (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    farmer_crop_id BIGINT REFERENCES public.farmer_crops(id) ON DELETE SET NULL,
    crop_name TEXT NOT NULL,
    image_path TEXT NOT NULL DEFAULT '',
    image_url TEXT NOT NULL DEFAULT '',
    observations JSONB NOT NULL DEFAULT '[]'::jsonb,
    possible_symptoms JSONB NOT NULL DEFAULT '[]'::jsonb,
    recommended_next_steps JSONB NOT NULL DEFAULT '[]'::jsonb,
    uncertainty_notice TEXT NOT NULL DEFAULT 'Preliminary AI visual observation only — not a confirmed plant pathology diagnosis.',
    when_to_contact_expert TEXT NOT NULL DEFAULT '',
    ai_provider TEXT NOT NULL DEFAULT 'Gemini',
    model_used TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 13. EXPERT ASSISTANCE REQUESTS (Section 14)
-- ============================================================================
CREATE SEQUENCE IF NOT EXISTS public.expert_request_seq START 427;

CREATE TABLE IF NOT EXISTS public.expert_requests (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    request_code TEXT UNIQUE NOT NULL DEFAULT (
        'KS-' || TO_CHAR(NOW(), 'YYYY') || '-' || LPAD(NEXTVAL('public.expert_request_seq')::TEXT, 4, '0')
    ),
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    farmer_crop_id BIGINT REFERENCES public.farmer_crops(id) ON DELETE SET NULL,
    full_name TEXT,
    phone TEXT NOT NULL,
    email TEXT,
    state TEXT,
    district TEXT,
    village TEXT,
    crop_name TEXT,
    problem_category TEXT,
    problem_description TEXT NOT NULL,
    image_path TEXT,
    image_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'assigned', 'in_progress', 'resolved', 'rejected')),
    assigned_expert_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    expert_response TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_expert_requests_updated_at ON public.expert_requests;
CREATE TRIGGER trg_expert_requests_updated_at
    BEFORE UPDATE ON public.expert_requests
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 14. AGRICULTURAL PRODUCTS, RECOMMENDATIONS & CART (Sections 15 & 16)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.agricultural_products (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    slug TEXT UNIQUE,
    product_name TEXT NOT NULL,
    brand_name TEXT,
    product_category TEXT NOT NULL
        CHECK (product_category IN ('seeds', 'fertilisers', 'pesticides', 'fungicides', 'biofertilisers', 'equipment')),
    description TEXT,
    manufacturer TEXT,
    price NUMERIC(12,2) CHECK (price IS NULL OR price >= 0),
    pack_size TEXT,
    composition TEXT,
    applicable_crops TEXT[] DEFAULT '{}',
    problem_tags TEXT[] DEFAULT '{}',
    usage_instructions TEXT,
    safety_precautions TEXT,
    seller_name TEXT,
    seller_contact TEXT,
    image_path TEXT,
    licence_details TEXT,
    expiry_information TEXT,
    verification_status TEXT NOT NULL DEFAULT 'unverified'
        CHECK (verification_status IN ('unverified', 'reviewed', 'approved', 'rejected')),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

DROP TRIGGER IF EXISTS trg_agricultural_products_updated_at ON public.agricultural_products;
CREATE TRIGGER trg_agricultural_products_updated_at
    BEFORE UPDATE ON public.agricultural_products
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE IF NOT EXISTS public.product_recommendations (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    farmer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    advisory_id BIGINT REFERENCES public.farming_advisories(id) ON DELETE SET NULL,
    product_id BIGINT REFERENCES public.agricultural_products(id) ON DELETE CASCADE,
    recommendation_reason TEXT,
    suitability_notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.cart_items (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES public.agricultural_products(id) ON DELETE CASCADE,
    quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0 AND quantity <= 99),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, product_id)
);

-- ============================================================================
-- 15. NOTIFICATIONS & ADMIN AUDIT LOGS (Sections 18 & 19)
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.notifications (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    message TEXT NOT NULL,
    notification_type TEXT,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    related_record_id BIGINT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
    id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
    admin_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    action TEXT NOT NULL,
    table_name TEXT,
    record_id TEXT,
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- 16. INDEXES & PERFORMANCE (Section 23)
-- ============================================================================
CREATE INDEX IF NOT EXISTS idx_profiles_id ON public.profiles(id);
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles(role);
CREATE INDEX IF NOT EXISTS idx_crops_crop_name ON public.crops(crop_name);
CREATE INDEX IF NOT EXISTS idx_crops_category ON public.crops(crop_category);
CREATE INDEX IF NOT EXISTS idx_farmer_crops_farmer_id ON public.farmer_crops(farmer_id);
CREATE INDEX IF NOT EXISTS idx_farmer_crops_crop_id ON public.farmer_crops(crop_id);
CREATE INDEX IF NOT EXISTS idx_india_prod_state ON public.india_crop_production(state);
CREATE INDEX IF NOT EXISTS idx_india_prod_district ON public.india_crop_production(district);
CREATE INDEX IF NOT EXISTS idx_india_prod_crop_name ON public.india_crop_production(crop_name);
CREATE INDEX IF NOT EXISTS idx_india_prod_crop_year ON public.india_crop_production(crop_year);
CREATE INDEX IF NOT EXISTS idx_india_prod_state_crop_year ON public.india_crop_production(state, crop_name, crop_year);
CREATE INDEX IF NOT EXISTS idx_crop_rec_recommended_crop ON public.crop_recommendation_data(recommended_crop);
CREATE INDEX IF NOT EXISTS idx_district_soil_state_district ON public.district_soil_climate(state, district);
CREATE INDEX IF NOT EXISTS idx_farming_advisories_farmer_id ON public.farming_advisories(farmer_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_expert_requests_farmer_id ON public.expert_requests(farmer_id);
CREATE INDEX IF NOT EXISTS idx_expert_requests_status ON public.expert_requests(status);
CREATE INDEX IF NOT EXISTS idx_agri_products_category ON public.agricultural_products(product_category);
CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON public.notifications(user_id, is_read);
CREATE INDEX IF NOT EXISTS idx_dataset_import_logs_source_id ON public.dataset_import_logs(dataset_source_id);

-- ============================================================================
-- 17. ROW LEVEL SECURITY POLICIES (Section 21)
-- ============================================================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farmer_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.agriculture_dataset_sources ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.dataset_import_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crop_recommendation_data ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.india_crop_production ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.district_soil_climate ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crop_disease_reference ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crop_disease_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.fertilizer_reference ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farmer_crops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weather_observations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.farming_advisories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.image_analyses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expert_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.agricultural_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.product_recommendations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cart_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;

-- PROFILES
DROP POLICY IF EXISTS "profiles_select_own_or_admin" ON public.profiles;
CREATE POLICY "profiles_select_own_or_admin" ON public.profiles
    FOR SELECT USING (auth.uid() = id OR public.is_admin());

DROP POLICY IF EXISTS "profiles_insert_own" ON public.profiles;
CREATE POLICY "profiles_insert_own" ON public.profiles
    FOR INSERT WITH CHECK (auth.uid() = id AND role = 'farmer');

DROP POLICY IF EXISTS "profiles_update_own_or_admin" ON public.profiles;
CREATE POLICY "profiles_update_own_or_admin" ON public.profiles
    FOR UPDATE USING (auth.uid() = id OR public.is_admin())
    WITH CHECK ((auth.uid() = id) OR public.is_admin());

-- FARMER PROFILES
DROP POLICY IF EXISTS "farmer_profiles_own_or_admin" ON public.farmer_profiles;
CREATE POLICY "farmer_profiles_own_or_admin" ON public.farmer_profiles
    FOR ALL USING (auth.uid() = id OR public.is_admin())
    WITH CHECK (auth.uid() = id OR public.is_admin());

-- CROPS (Read for authenticated/public; modify admin only)
DROP POLICY IF EXISTS "crops_read_all" ON public.crops;
DROP POLICY IF EXISTS "crops_read_anon" ON public.crops;
CREATE POLICY "crops_read_anon" ON public.crops
    FOR SELECT TO anon USING (is_active = TRUE);
CREATE POLICY "crops_read_all" ON public.crops
    FOR SELECT TO authenticated USING (is_active = TRUE OR public.is_admin());

DROP POLICY IF EXISTS "crops_admin_write" ON public.crops;
CREATE POLICY "crops_admin_write" ON public.crops
    FOR ALL TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

-- REFERENCE & DATASET TABLES (Authenticated read-only; admin write)
DROP POLICY IF EXISTS "crop_rec_read_auth" ON public.crop_recommendation_data;
CREATE POLICY "crop_rec_read_auth" ON public.crop_recommendation_data
    FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS "crop_rec_admin_write" ON public.crop_recommendation_data;
CREATE POLICY "crop_rec_admin_write" ON public.crop_recommendation_data
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "india_prod_read_auth" ON public.india_crop_production;
CREATE POLICY "india_prod_read_auth" ON public.india_crop_production
    FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS "india_prod_admin_write" ON public.india_crop_production;
CREATE POLICY "india_prod_admin_write" ON public.india_crop_production
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "district_soil_read_auth" ON public.district_soil_climate;
CREATE POLICY "district_soil_read_auth" ON public.district_soil_climate
    FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS "district_soil_admin_write" ON public.district_soil_climate;
CREATE POLICY "district_soil_admin_write" ON public.district_soil_climate
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "disease_ref_read_auth" ON public.crop_disease_reference;
CREATE POLICY "disease_ref_read_auth" ON public.crop_disease_reference
    FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS "disease_ref_admin_write" ON public.crop_disease_reference;
CREATE POLICY "disease_ref_admin_write" ON public.crop_disease_reference
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "disease_img_read_auth" ON public.crop_disease_images;
CREATE POLICY "disease_img_read_auth" ON public.crop_disease_images
    FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS "disease_img_admin_write" ON public.crop_disease_images;
CREATE POLICY "disease_img_admin_write" ON public.crop_disease_images
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "fert_ref_read_approved_auth" ON public.fertilizer_reference;
CREATE POLICY "fert_ref_read_approved_auth" ON public.fertilizer_reference
    FOR SELECT TO authenticated
    USING (verification_status IN ('reviewed', 'approved') OR public.is_admin());
DROP POLICY IF EXISTS "fert_ref_admin_write" ON public.fertilizer_reference;
CREATE POLICY "fert_ref_admin_write" ON public.fertilizer_reference
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- DATASET MANAGEMENT (Admin write; authenticated read of active sources only)
DROP POLICY IF EXISTS "dataset_sources_read_auth" ON public.agriculture_dataset_sources;
CREATE POLICY "dataset_sources_read_auth" ON public.agriculture_dataset_sources
    FOR SELECT TO authenticated USING (is_active = TRUE OR public.is_admin());
DROP POLICY IF EXISTS "dataset_sources_admin_write" ON public.agriculture_dataset_sources;
CREATE POLICY "dataset_sources_admin_write" ON public.agriculture_dataset_sources
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "dataset_import_logs_admin_only" ON public.dataset_import_logs;
CREATE POLICY "dataset_import_logs_admin_only" ON public.dataset_import_logs
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- FARMER CROPS
DROP POLICY IF EXISTS "farmer_crops_crud_own_or_admin" ON public.farmer_crops;
CREATE POLICY "farmer_crops_crud_own_or_admin" ON public.farmer_crops
    FOR ALL USING (auth.uid() = farmer_id OR public.is_admin())
    WITH CHECK (auth.uid() = farmer_id OR public.is_admin());

-- WEATHER OBSERVATIONS (Read own or public regional; write service/admin only)
DROP POLICY IF EXISTS "weather_obs_read_auth" ON public.weather_observations;
CREATE POLICY "weather_obs_read_auth" ON public.weather_observations
    FOR SELECT TO authenticated
    USING (farmer_id IS NULL OR auth.uid() = farmer_id OR public.is_admin());
DROP POLICY IF EXISTS "weather_obs_admin_write" ON public.weather_observations;
CREATE POLICY "weather_obs_admin_write" ON public.weather_observations
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- FARMING ADVISORIES & IMAGE ANALYSES
DROP POLICY IF EXISTS "advisories_crud_own" ON public.farming_advisories;
CREATE POLICY "advisories_crud_own" ON public.farming_advisories
    FOR ALL USING (auth.uid() = farmer_id OR public.is_admin())
    WITH CHECK (auth.uid() = farmer_id OR public.is_admin());

DROP POLICY IF EXISTS "image_analyses_crud_own" ON public.image_analyses;
CREATE POLICY "image_analyses_crud_own" ON public.image_analyses
    FOR ALL USING (auth.uid() = farmer_id OR public.is_admin())
    WITH CHECK (auth.uid() = farmer_id OR public.is_admin());

-- EXPERT REQUESTS (Farmer own; Assigned expert; Admin)
DROP POLICY IF EXISTS "expert_requests_select" ON public.expert_requests;
CREATE POLICY "expert_requests_select" ON public.expert_requests
    FOR SELECT USING (
        auth.uid() = farmer_id
        OR (auth.uid() = assigned_expert_id AND public.is_expert())
        OR public.is_admin()
    );

DROP POLICY IF EXISTS "expert_requests_insert_own" ON public.expert_requests;
CREATE POLICY "expert_requests_insert_own" ON public.expert_requests
    FOR INSERT WITH CHECK (auth.uid() = farmer_id OR public.is_admin());

DROP POLICY IF EXISTS "expert_requests_update_expert_or_admin" ON public.expert_requests;
CREATE POLICY "expert_requests_update_expert_or_admin" ON public.expert_requests
    FOR UPDATE USING (
        (auth.uid() = assigned_expert_id AND public.is_expert())
        OR public.is_admin()
    )
    WITH CHECK (
        (auth.uid() = assigned_expert_id AND public.is_expert())
        OR public.is_admin()
    );

DROP POLICY IF EXISTS "expert_requests_delete_own_or_admin" ON public.expert_requests;
CREATE POLICY "expert_requests_delete_own_or_admin" ON public.expert_requests
    FOR DELETE USING (auth.uid() = farmer_id OR public.is_admin());

-- PRODUCTS, RECOMMENDATIONS & CART
DROP POLICY IF EXISTS "products_read_active" ON public.agricultural_products;
DROP POLICY IF EXISTS "products_read_anon" ON public.agricultural_products;
CREATE POLICY "products_read_anon" ON public.agricultural_products
    FOR SELECT TO anon USING (is_active = TRUE);
CREATE POLICY "products_read_active" ON public.agricultural_products
    FOR SELECT TO authenticated USING (is_active = TRUE OR public.is_admin());
DROP POLICY IF EXISTS "products_admin_write" ON public.agricultural_products;
CREATE POLICY "products_admin_write" ON public.agricultural_products
    FOR ALL TO authenticated USING (public.is_admin()) WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "product_recs_own" ON public.product_recommendations;
CREATE POLICY "product_recs_own" ON public.product_recommendations
    FOR ALL USING (auth.uid() = farmer_id OR public.is_admin())
    WITH CHECK (auth.uid() = farmer_id OR public.is_admin());

DROP POLICY IF EXISTS "cart_items_own" ON public.cart_items;
CREATE POLICY "cart_items_own" ON public.cart_items
    FOR ALL USING (auth.uid() = user_id)
    WITH CHECK (auth.uid() = user_id);

-- NOTIFICATIONS & AUDIT LOGS
DROP POLICY IF EXISTS "notifications_own_select" ON public.notifications;
CREATE POLICY "notifications_own_select" ON public.notifications
    FOR SELECT USING (auth.uid() = user_id OR public.is_admin());
DROP POLICY IF EXISTS "notifications_own_update" ON public.notifications;
CREATE POLICY "notifications_own_update" ON public.notifications
    FOR UPDATE USING (auth.uid() = user_id OR public.is_admin())
    WITH CHECK (auth.uid() = user_id OR public.is_admin());
DROP POLICY IF EXISTS "notifications_admin_insert" ON public.notifications;
CREATE POLICY "notifications_admin_insert" ON public.notifications
    FOR INSERT WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "audit_logs_admin_only" ON public.admin_audit_logs;
CREATE POLICY "audit_logs_admin_only" ON public.admin_audit_logs
    FOR ALL USING (public.is_admin()) WITH CHECK (public.is_admin());

-- ============================================================================
-- 18. ANALYTICS & DOMAIN HELPER FUNCTIONS (Section 22)
-- ============================================================================
CREATE OR REPLACE FUNCTION public.is_farmer_crop_owner(p_farmer_crop_id BIGINT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.farmer_crops
        WHERE id = p_farmer_crop_id AND farmer_id = auth.uid()
    ) OR public.is_admin();
$$;
REVOKE ALL ON FUNCTION public.is_farmer_crop_owner(BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_farmer_crop_owner(BIGINT) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.query_crop_recommendations(
    p_crop TEXT DEFAULT NULL,
    p_ph NUMERIC DEFAULT NULL,
    p_limit INTEGER DEFAULT 20
)
RETURNS TABLE (
    recommended_crop TEXT,
    sample_count BIGINT,
    avg_n NUMERIC,
    avg_p NUMERIC,
    avg_k NUMERIC,
    avg_temp NUMERIC,
    avg_humidity NUMERIC,
    avg_ph NUMERIC,
    avg_rainfall NUMERIC
)
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
    SELECT
        recommended_crop,
        COUNT(*) AS sample_count,
        ROUND(AVG(nitrogen), 2) AS avg_n,
        ROUND(AVG(phosphorus), 2) AS avg_p,
        ROUND(AVG(potassium), 2) AS avg_k,
        ROUND(AVG(temperature), 2) AS avg_temp,
        ROUND(AVG(humidity), 2) AS avg_humidity,
        ROUND(AVG(soil_ph), 2) AS avg_ph,
        ROUND(AVG(rainfall_mm), 2) AS avg_rainfall
    FROM public.crop_recommendation_data
    WHERE (p_crop IS NULL OR LOWER(recommended_crop) = LOWER(p_crop))
      AND (p_ph IS NULL OR ABS(soil_ph - p_ph) <= 1.0)
    GROUP BY recommended_crop
    ORDER BY sample_count DESC
    LIMIT LEAST(GREATEST(p_limit, 1), 100);
$$;

CREATE OR REPLACE FUNCTION public.get_production_summary(
    p_state TEXT DEFAULT NULL,
    p_crop TEXT DEFAULT NULL
)
RETURNS TABLE (
    state TEXT,
    crop_name TEXT,
    season TEXT,
    crop_year INTEGER,
    total_area NUMERIC,
    total_production NUMERIC,
    production_unit TEXT
)
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
    SELECT
        state,
        crop_name,
        season,
        crop_year,
        SUM(COALESCE(area, 0)) AS total_area,
        SUM(COALESCE(production, 0)) AS total_production,
        COALESCE(MIN(production_unit), 'source_unspecified') AS production_unit
    FROM public.india_crop_production
    WHERE (p_state IS NULL OR LOWER(state) = LOWER(p_state))
      AND (p_crop IS NULL OR LOWER(crop_name) = LOWER(p_crop))
    GROUP BY state, crop_name, season, crop_year
    ORDER BY crop_year DESC, total_production DESC
    LIMIT 200;
$$;

CREATE OR REPLACE FUNCTION public.get_crop_analytics_summary(
    p_state TEXT DEFAULT NULL,
    p_crop TEXT DEFAULT NULL
)
RETURNS TABLE (
    crop_year INTEGER,
    records_count BIGINT,
    total_area NUMERIC,
    total_production NUMERIC
)
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
    SELECT
        crop_year,
        COUNT(*) AS records_count,
        SUM(COALESCE(area, 0)) AS total_area,
        SUM(COALESCE(production, 0)) AS total_production
    FROM public.india_crop_production
    WHERE (p_state IS NULL OR LOWER(state) = LOWER(p_state))
      AND (p_crop IS NULL OR LOWER(crop_name) = LOWER(p_crop))
    GROUP BY crop_year
    ORDER BY crop_year DESC
    LIMIT 30;
$$;

CREATE OR REPLACE FUNCTION public.estimate_farmer_crop_progress(p_farmer_crop_id BIGINT)
RETURNS TABLE (
    farmer_crop_id BIGINT,
    crop_age_days INTEGER,
    estimated_progress_percent INTEGER,
    is_estimate BOOLEAN,
    disclaimer TEXT
)
LANGUAGE sql
STABLE
SECURITY INVOKER
AS $$
    SELECT
        fc.id AS farmer_crop_id,
        GREATEST(0, (CURRENT_DATE - fc.sowing_date))::INTEGER AS crop_age_days,
        LEAST(
            100,
            GREATEST(
                0,
                ROUND(
                    (GREATEST(0, (CURRENT_DATE - fc.sowing_date))::NUMERIC /
                    GREATEST(1, COALESCE(c.crop_duration_days, (fc.expected_harvest_date - fc.sowing_date), 120))) * 100
                )
            )
        )::INTEGER AS estimated_progress_percent,
        TRUE AS is_estimate,
        'Estimated progress calculated from sowing date and reference crop duration (not a biological measurement).' AS disclaimer
    FROM public.farmer_crops fc
    LEFT JOIN public.crops c ON c.id = fc.crop_id
    WHERE fc.id = p_farmer_crop_id;
$$;

CREATE OR REPLACE FUNCTION public.start_dataset_import_log(
    p_dataset_source_id BIGINT,
    p_total_rows INTEGER DEFAULT 0
)
RETURNS BIGINT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_log_id BIGINT;
BEGIN
    IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Admin privileges required.';
    END IF;
    INSERT INTO public.dataset_import_logs (dataset_source_id, import_status, total_rows)
    VALUES (p_dataset_source_id, 'started', p_total_rows)
    RETURNING id INTO v_log_id;
    RETURN v_log_id;
END;
$$;
REVOKE ALL ON FUNCTION public.start_dataset_import_log(BIGINT, INTEGER) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.start_dataset_import_log(BIGINT, INTEGER) TO service_role;

-- ============================================================================
-- 19. STORAGE BUCKETS & STRICT POLICIES (Section 20)
-- ============================================================================
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
    ('farmer-profiles', 'farmer-profiles', FALSE, 5242880, ARRAY['image/jpeg','image/png','image/webp']),
    ('crop-disease-images', 'crop-disease-images', FALSE, 5242880, ARRAY['image/jpeg','image/png','image/webp']),
    ('farmer-crop-uploads', 'farmer-crop-uploads', FALSE, 8388608, ARRAY['image/jpeg','image/png','image/webp']),
    ('expert-attachments', 'expert-attachments', FALSE, 8388608, ARRAY['image/jpeg','image/png','image/webp']),
    ('agricultural-product-images', 'agricultural-product-images', FALSE, 5242880, ARRAY['image/jpeg','image/png','image/webp'])
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Storage RLS on storage.objects
DROP POLICY IF EXISTS "farmer_profiles_bucket_own" ON storage.objects;
CREATE POLICY "farmer_profiles_bucket_own" ON storage.objects
    FOR ALL TO authenticated
    USING (bucket_id = 'farmer-profiles' AND auth.uid()::text = (storage.foldername(name))[1])
    WITH CHECK (bucket_id = 'farmer-profiles' AND auth.uid()::text = (storage.foldername(name))[1]);

DROP POLICY IF EXISTS "farmer_crop_uploads_bucket_own" ON storage.objects;
CREATE POLICY "farmer_crop_uploads_bucket_own" ON storage.objects
    FOR ALL TO authenticated
    USING (bucket_id = 'farmer-crop-uploads' AND auth.uid()::text = (storage.foldername(name))[1])
    WITH CHECK (bucket_id = 'farmer-crop-uploads' AND auth.uid()::text = (storage.foldername(name))[1]);

DROP POLICY IF EXISTS "expert_attachments_bucket_read" ON storage.objects;
CREATE POLICY "expert_attachments_bucket_read" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'expert-attachments'
        AND (
            auth.uid()::text = (storage.foldername(name))[1]
            OR public.is_admin()
            OR EXISTS (
                SELECT 1 FROM public.expert_requests er
                WHERE er.assigned_expert_id = auth.uid()
                  AND (er.image_path = name OR er.image_urls::text LIKE '%' || name || '%')
            )
        )
    );

DROP POLICY IF EXISTS "expert_attachments_bucket_write" ON storage.objects;
CREATE POLICY "expert_attachments_bucket_write" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'expert-attachments' AND auth.uid()::text = (storage.foldername(name))[1]);

DROP POLICY IF EXISTS "expert_attachments_bucket_delete" ON storage.objects;
CREATE POLICY "expert_attachments_bucket_delete" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'expert-attachments' AND (auth.uid()::text = (storage.foldername(name))[1] OR public.is_admin()));

DROP POLICY IF EXISTS "crop_disease_images_read_auth" ON storage.objects;
CREATE POLICY "crop_disease_images_read_auth" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'crop-disease-images');

DROP POLICY IF EXISTS "crop_disease_images_admin_write" ON storage.objects;
CREATE POLICY "crop_disease_images_admin_write" ON storage.objects
    FOR ALL TO authenticated
    USING (bucket_id = 'crop-disease-images' AND public.is_admin())
    WITH CHECK (bucket_id = 'crop-disease-images' AND public.is_admin());

DROP POLICY IF EXISTS "agri_product_images_read_auth" ON storage.objects;
CREATE POLICY "agri_product_images_read_auth" ON storage.objects
    FOR SELECT TO authenticated
    USING (bucket_id = 'agricultural-product-images');

DROP POLICY IF EXISTS "agri_product_images_admin_write" ON storage.objects;
CREATE POLICY "agri_product_images_admin_write" ON storage.objects
    FOR ALL TO authenticated
    USING (bucket_id = 'agricultural-product-images' AND public.is_admin())
    WITH CHECK (bucket_id = 'agricultural-product-images' AND public.is_admin());

-- ============================================================================
-- 20. REGISTER INITIAL DATASET SOURCES (Section 17)
-- ============================================================================
INSERT INTO public.agriculture_dataset_sources (
    dataset_name, platform, source_url, dataset_version, licence, geographic_coverage, date_range_start, date_range_end, description
) VALUES
(
    'Crop Recommendation Dataset',
    'Kaggle',
    'https://www.kaggle.com/datasets/atharvaingle/crop-recommendation-dataset',
    'v1',
    'CC0 / Kaggle Dataset Terms (verify dataset card)',
    'Curated benchmark dataset (not farm-specific field observations)',
    NULL,
    NULL,
    '2,200 curated synthetic/benchmark rows linking N, P, K, temperature, humidity, pH, and rainfall to crop labels.'
),
(
    'Crop Production in India',
    'Kaggle',
    'https://www.kaggle.com/datasets/abhinand05/crop-production-in-india',
    'v1',
    'Kaggle Dataset Terms (derived from data.gov.in)',
    'India (State and District level)',
    DATE '1997-01-01',
    DATE '2015-12-31',
    'Historical Indian state/district crop area and production dataset across Kharif, Rabi, Summer, Autumn, Winter, and Whole Year seasons.'
),
(
    'PlantVillage Plant Disease Dataset',
    'Kaggle',
    'https://www.kaggle.com/datasets/emmarex/plantdisease',
    'v1',
    'CC0 / PlantVillage Public Domain (verify dataset card)',
    'Controlled leaf imagery (Pepper bell, Potato, Tomato — not exhaustive for all Indian crops)',
    NULL,
    NULL,
    'Reference plant leaf disease image classification dataset covering 15 Pepper, Potato, and Tomato classes.'
),
(
    'India District Crop Dataset (1997-2015)',
    'GitHub',
    'https://github.com/priyanshupriyank04/india-district-crop-dataset',
    '1997-2015',
    'CC BY 4.0 (Data) / MIT (Code)',
    '652 Indian districts across 34 states/UTs',
    DATE '1997-01-01',
    DATE '2015-12-31',
    'Joined Indian district-year-season dataset combining data.gov.in DES crop labels, ISRIC SoilGrids 2.0 soil properties, and NASA POWER climate features.'
)
ON CONFLICT (source_url) DO NOTHING;

-- ============================================================================
-- 21. SEED INITIAL AGRICULTURAL PRODUCTS (Honest seller/manufacturer info; unverified)
-- ============================================================================
INSERT INTO public.agricultural_products (
    slug, product_name, brand_name, product_category, description, manufacturer, price, pack_size,
    composition, applicable_crops, problem_tags, usage_instructions, safety_precautions, seller_name, verification_status
) VALUES
(
    'cotton-seeds-agrigen',
    'Cotton Seeds',
    'AgriGen',
    'seeds',
    'Cotton seed pack suited for Kharif sowing in well-drained black and medium soils.',
    'AgriGen Seeds Pvt. Ltd.',
    850.00,
    '450 g',
    'Graded Cotton Seed Lot',
    ARRAY['Cotton'],
    ARRAY['Poor Plant Growth', 'Other Problem'],
    'Sow at 4-5 cm depth with recommended spacing after pre-monsoon soil preparation.',
    'Store in a cool, dry place away from moisture.',
    'AgriGen Krishi Kendra',
    'unverified'
),
(
    'organic-biofertiliser-greengrow',
    'Organic Biofertiliser',
    'GreenGrow',
    'biofertilisers',
    'Organic carrier-based biofertiliser supporting rhizosphere microbial activity.',
    'GreenGrow BioSciences',
    320.00,
    '1 kg',
    'Organic carrier with beneficial rhizosphere cultures',
    ARRAY['Cotton', 'Rice', 'Wheat', 'Sugarcane', 'Soybean', 'Tomato', 'Onion', 'Groundnut', 'Maize'],
    ARRAY['Yellowing Leaves', 'Nutrient Deficiency', 'Poor Plant Growth'],
    'Mix 1 kg with 25-50 kg compost and apply near root zone in moist soil.',
    'Do not mix directly with chemical bactericides or fungicides.',
    'GreenGrow Agro Inputs',
    'unverified'
),
(
    'crop-protection-safefarm',
    'Crop Protection Spray',
    'SafeFarm',
    'pesticides',
    'Foliar crop protection formulation for targeted pest management after scouting.',
    'SafeFarm Crop Care Ltd.',
    450.00,
    '250 ml',
    'Refer to product label for active ingredient details',
    ARRAY['Cotton', 'Tomato', 'Onion', 'Soybean', 'Maize'],
    ARRAY['Pest Attack', 'Leaf Spots'],
    'Dilute as specified on label and spray during calm morning or evening hours.',
    'Wear gloves and mask. Confirm pest presence and check pre-harvest interval.',
    'SafeFarm Rural Supply',
    'unverified'
),
(
    'plant-growth-booster-greengrow',
    'Plant Growth Booster',
    'GreenGrow',
    'fertilisers',
    'Foliar micronutrient blend for vegetative and flowering stage support.',
    'GreenGrow BioSciences',
    390.00,
    '500 ml',
    'Chelated micronutrients and amino blend',
    ARRAY['Cotton', 'Tomato', 'Groundnut', 'Soybean', 'Wheat'],
    ARRAY['Flower or Fruit Drop', 'Poor Plant Growth', 'Yellowing Leaves'],
    'Mix 2 ml per litre of water for foliar spray during early vegetative stage.',
    'Avoid spraying during peak afternoon heat.',
    'GreenGrow Agro Inputs',
    'unverified'
),
(
    'neem-fungal-shield',
    'Copper & Botanical Fungicide',
    'KisanCare',
    'fungicides',
    'Protective wettable powder fungicide for foliar leaf spot and blight symptoms.',
    'KisanCare Formulations',
    540.00,
    '500 g',
    'Copper-based wettable powder',
    ARRAY['Tomato', 'Onion', 'Rice', 'Groundnut', 'Cotton'],
    ARRAY['Leaf Spots', 'Wilting'],
    'Dissolve 2-2.5 g per litre of water and spray uniformly at early symptom stage.',
    'Observe pre-harvest interval; keep away from water bodies.',
    'KisanCare Agri Mart',
    'unverified'
),
(
    'npk-balanced-19-19-19',
    'Water Soluble NPK 19:19:19',
    'BhumiNutri',
    'fertilisers',
    'Water-soluble balanced NPK fertiliser for drip fertigation or foliar spray.',
    'BhumiNutri Fertilisers Ltd.',
    260.00,
    '1 kg',
    '19% N : 19% P2O5 : 19% K2O',
    ARRAY['Rice', 'Wheat', 'Maize', 'Sugarcane', 'Tomato', 'Onion', 'Cotton'],
    ARRAY['Yellowing Leaves', 'Nutrient Deficiency', 'Poor Plant Growth'],
    'Apply based on soil test guidance at 5 g/L foliar or via drip.',
    'Avoid over-fertilisation; base dosage on soil testing.',
    'BhumiNutri Krishi Store',
    'unverified'
),
(
    'knapsack-sprayer-16l',
    'Manual Knapsack Sprayer (16L)',
    'KrishiTech',
    'equipment',
    '16-litre HDPE manual field sprayer with brass lance and adjustable nozzle.',
    'KrishiTech Implements',
    1650.00,
    '16 Litre Unit',
    'HDPE tank and brass spray lance',
    ARRAY['Cotton', 'Rice', 'Wheat', 'Sugarcane', 'Soybean', 'Tomato', 'Onion', 'Groundnut', 'Maize'],
    ARRAY['Pest Attack', 'Leaf Spots', 'Nutrient Deficiency'],
    'Flush tank thoroughly with clean water before and after every spray session.',
    'Use separate nozzles or triple-rinse between sprays.',
    'KrishiTech Farm Tools',
    'unverified'
)
ON CONFLICT (slug) DO NOTHING;
