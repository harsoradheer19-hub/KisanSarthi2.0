# Kisan Sarthi — Har Kisan Ka Sarthi

A full-stack farmer assistance application built with **Flutter (Mobile & Web)**, **FastAPI (Python)**, **Supabase (PostgreSQL, Auth, Storage)**, **Groq AI**, **Gemini Vision**, **OpenWeatherMap**, and **NOAA CPC ENSO**.

## Architecture

- `supabase/migrations/001_initial_schema.sql` — PostgreSQL schema (`profiles`, `crops`, `advisories`, `image_analyses`, `expert_requests`, `agri_products`, `cart_items`), Row Level Security (RLS) policies, Storage buckets (`crop-images`, `expert-images`), and initial Agri Store seed catalog.
- `backend/` — FastAPI REST API server keeping all secret keys (`SUPABASE_*`, `GROQ_API_KEY`, `GEMINI_API_KEY`, `OPENWEATHERMAP_API_KEY`) strictly server-side.
- `flutter_app/` — Single Flutter codebase (Material 3 + custom Kisan Sarthi theme) targeting Android/iOS mobile and responsive Web.

## Animation Usage

1. **Brand Intro Animation (`assets/videos/starting_animation.mp4`)**:
   - Plays once when opening the app in a new session (`AppStage.startingSplash`).
   - Plays once immediately after a successful login/signup/OTP verification before entering the Farmer Dashboard (`AppStage.postLoginIntro`).
   - Never triggered during screen navigation, API calls, or logout.
2. **AI Processing Animation (`assets/videos/loading_animation.mp4`)**:
   - Plays exclusively while an active AI request is running (Ask Sarthi Groq advisory or Upload Image Gemini analysis), with context-specific loading messages and cancellation support.

## Setup Instructions

### 1. Supabase Database & Storage
1. Create a Supabase project and open the SQL Editor.
2. Execute `supabase/migrations/001_initial_schema.sql`.

### 2. Backend (FastAPI)
```bash
cp .env.example backend/.env
# Fill in SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY,
# GROQ_API_KEY, GEMINI_API_KEY, and OPENWEATHERMAP_API_KEY in backend/.env

cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Run backend tests:
```bash
cd backend
python -m pytest -v
```

### 3. Flutter Application (Mobile & Web)
Ensure Flutter SDK (>= 3.22 / Dart >= 3.4) is installed and on `PATH`:
```bash
cd flutter_app
flutter pub get
flutter test

# Run on Android / Emulator (defaults to http://10.0.2.2:8000)
flutter run

# Run on Web (defaults to http://127.0.0.1:8000)
flutter run -d chrome

# Or specify a custom backend URL
flutter run --dart-define=API_BASE_URL=https://your-api-domain.com
```
