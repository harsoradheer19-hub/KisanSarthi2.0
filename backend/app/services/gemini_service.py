"""Google Gemini Vision service for preliminary crop image analysis."""

import json
import re
from typing import Any, Dict
from fastapi import HTTPException, status
from google import genai
from google.genai import types

from app.core.config import Settings
from app.core.supabase_client import ConfigurationRequiredError


IMAGE_ANALYSIS_PROMPT = """You are Kisan Sarthi's agricultural image screening assistant.
Carefully inspect the uploaded crop photo for the stated crop ({crop_name}).
Important rules:
1. Visual inspection of a single photo CANNOT confirm a plant disease, nutrient deficiency, or pest species with certainty.
2. Describe only what is visibly observable in the image (e.g., leaf yellowing, spots, curling, holes, wilting, or poor photo clarity if unclear).
3. Clearly communicate uncertainty and advise field verification or expert review before chemical sprays.
4. Return ONLY valid JSON matching this schema:
{{
  "observations": ["visible observation 1", "visible observation 2"],
  "possible_symptoms": ["possible symptom or stress 1", "possible symptom or stress 2"],
  "recommended_next_steps": ["safe next step 1", "safe next step 2", "safe next step 3"],
  "uncertainty_notice": "Preliminary AI visual observation only — not a confirmed diagnosis. Consult an agricultural expert before applying chemical treatments.",
  "when_to_contact_expert": "When to contact a local KVK or agricultural officer."
}}"""


class GeminiVisionService:
    """Analyzes uploaded crop/plant images using the Gemini API."""

    def __init__(self, settings: Settings):
        self.settings = settings

    async def analyze_crop_image(
        self,
        image_bytes: bytes,
        mime_type: str,
        crop_name: str,
        notes: str = "",
    ) -> Dict[str, Any]:
        if not self.settings.is_gemini_configured:
            raise ConfigurationRequiredError(
                "gemini",
                "Gemini API key is not configured. Set GEMINI_API_KEY in backend/.env to enable crop image analysis.",
            )

        prompt = IMAGE_ANALYSIS_PROMPT.format(crop_name=crop_name)
        if notes.strip():
            prompt += f"\nFarmer note: {notes.strip()}"

        candidate_models = []
        for m in [
            self.settings.gemini_model,
            "gemini-3.5-flash-lite",
            "gemini-3.5-flash",
            "gemini-flash-lite-latest",
            "gemini-3.6-flash",
            "gemini-flash-latest",
        ]:
            if m and m not in candidate_models:
                candidate_models.append(m)

        client = genai.Client(api_key=self.settings.gemini_api_key)
        last_exc: Exception | None = None
        used_model = self.settings.gemini_model
        parsed: Dict[str, Any] | None = None

        for model_name in candidate_models:
            try:
                response = client.models.generate_content(
                    model=model_name,
                    contents=[
                        types.Part.from_bytes(data=image_bytes, mime_type=mime_type),
                        prompt,
                    ],
                    config=types.GenerateContentConfig(
                        temperature=0.2,
                        response_mime_type="application/json",
                    ),
                )
                raw_text = response.text or ""
                parsed = self._extract_json(raw_text)
                used_model = model_name
                break
            except Exception as exc:
                last_exc = exc
                err_str = str(exc)
                if any(
                    tok in err_str
                    for tok in ("503", "404", "429", "UNAVAILABLE", "NOT_FOUND", "RESOURCE_EXHAUSTED")
                ):
                    continue
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail={"code": "gemini_error", "message": f"Gemini image analysis failed: {exc}"},
                )

        if parsed is None:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail={"code": "gemini_error", "message": f"Gemini image analysis failed: {last_exc}"},
            )

        return {
            "observations": self._ensure_list(parsed.get("observations"), [
                "Image received for preliminary screening."
            ]),
            "possible_symptoms": self._ensure_list(parsed.get("possible_symptoms"), [
                "Possible foliar stress; visual symptoms require closer field confirmation."
            ]),
            "recommended_next_steps": self._ensure_list(parsed.get("recommended_next_steps"), [
                "Inspect the underside of affected leaves and nearby healthy plants.",
                "Check soil moisture and recent weather conditions.",
                "Take a clear close-up photo in natural daylight if submitting to an expert.",
            ]),
            "uncertainty_notice": str(
                parsed.get("uncertainty_notice")
                or "This is a preliminary AI visual observation, not a confirmed diagnosis. Please verify in the field or consult an agricultural expert before applying chemical treatments."
            ),
            "when_to_contact_expert": str(
                parsed.get("when_to_contact_expert")
                or "Contact an agricultural expert if symptoms spread rapidly or affect yield-bearing plant parts."
            ),
            "model_used": used_model,
        }

    @staticmethod
    def _extract_json(text: str) -> Dict[str, Any]:
        cleaned = text.strip()
        fence = re.search(r"\{.*\}", cleaned, re.DOTALL)
        if fence:
            cleaned = fence.group(0)
        parsed = json.loads(cleaned)
        if isinstance(parsed, list):
            for item in parsed:
                if isinstance(item, dict):
                    return item
            return {}
        return parsed if isinstance(parsed, dict) else {}

    @staticmethod
    def _ensure_list(value: Any, fallback: list[str]) -> list[str]:
        if isinstance(value, list):
            items = [str(x).strip() for x in value if str(x).strip()]
            if items:
                return items[:6]
        return fallback
