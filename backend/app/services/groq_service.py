"""Groq API service for Ask Sarthi agricultural advisory generation."""

import json
import re
from typing import Any, Dict
import httpx
from fastapi import HTTPException, status

from app.core.config import Settings
from app.core.supabase_client import ConfigurationRequiredError


SYSTEM_PROMPT = """You are Kisan Sarthi, an agricultural decision-support assistant for Indian farmers.
Follow these strict rules:
1. Ground recommendations in standard Indian agricultural extension references (ICAR, KVK, State Agricultural Universities, FAO Integrated Pest Management).
2. NEVER present uncertain AI suggestions as a confirmed field or lab diagnosis. Always frame causes as possibilities that require field inspection.
3. Recommend practical, safe, stepwise non-chemical and agronomic checks before chemical intervention.
4. Keep language clear, respectful, concise, and practical for farmers.
5. Respond ONLY with valid JSON matching this exact schema:
{
  "possible_causes": ["cause 1", "cause 2", "cause 3"],
  "recommended_actions": ["step 1", "step 2", "step 3", "step 4"],
  "precautions": "Clear safety precaution text.",
  "when_to_contact_expert": "Clear escalation criteria.",
  "source_references": ["ICAR / KVK crop management reference", "FAO IPM guidelines"]
}"""


class GroqAdvisoryService:
    """Calls Groq Chat Completions API to generate structured crop advisories."""

    ENDPOINT = "https://api.groq.com/openai/v1/chat/completions"

    def __init__(self, settings: Settings):
        self.settings = settings

    async def generate_advisory(
        self,
        crop: str,
        problem: str,
        duration: str,
        additional_details: str = "",
        location: str = "",
        language: str = "English",
    ) -> Dict[str, Any]:
        if not self.settings.is_groq_configured:
            raise ConfigurationRequiredError(
                "groq",
                "Groq API key is not configured. Set GROQ_API_KEY in backend/.env to enable Ask Sarthi AI advisories.",
            )

        user_prompt = (
            f"Crop: {crop}\n"
            f"Observed Problem: {problem}\n"
            f"Duration Noticed: {duration}\n"
            f"Location: {location or 'India'}\n"
            f"Additional Farmer Notes: {additional_details or 'None provided'}\n"
            f"Preferred Response Language: {language or 'English'}\n"
            "Return structured JSON advisory."
        )

        payload = {
            "model": self.settings.groq_model,
            "temperature": 0.25,
            "max_tokens": 2048,
            "response_format": {"type": "json_object"},
            "messages": [
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": user_prompt},
            ],
        }
        if "gpt-oss" in self.settings.groq_model:
            payload["reasoning_effort"] = "low"
        headers = {
            "Authorization": f"Bearer {self.settings.groq_api_key}",
            "Content-Type": "application/json",
        }

        try:
            async with httpx.AsyncClient(timeout=35.0) as client:
                resp = await client.post(self.ENDPOINT, headers=headers, json=payload)
            if resp.status_code >= 400:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail={"code": "groq_error", "message": f"Groq API error ({resp.status_code}): {resp.text[:250]}"},
                )
            data = resp.json()
            raw_content = data["choices"][0]["message"]["content"]
            parsed = self._extract_json(raw_content)
        except HTTPException:
            raise
        except Exception as exc:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail={"code": "groq_error", "message": f"Failed to generate advisory from Groq: {exc}"},
            )

        return {
            "possible_causes": self._ensure_list(parsed.get("possible_causes"), [
                f"{problem} in {crop} may stem from nutrient imbalance, moisture stress, or early pest/disease pressure."
            ]),
            "recommended_actions": self._ensure_list(parsed.get("recommended_actions"), [
                "Inspect both affected and healthy plants closely to check symptom spread.",
                "Check soil moisture and field drainage before making irrigation or input changes.",
            ]),
            "precautions": str(parsed.get("precautions") or "Do not apply pesticides or fertilisers without confirming the likely cause and checking label dosage."),
            "when_to_contact_expert": str(parsed.get("when_to_contact_expert") or "If symptoms spread rapidly across the field or remain uncertain, contact an agricultural expert or nearby KVK."),
            "source_references": self._ensure_list(parsed.get("source_references"), [
                "ICAR Crop Management & KVK Extension Advisories",
                "FAO Integrated Pest Management Principles",
            ]),
            "model_used": self.settings.groq_model,
        }

    @staticmethod
    def _extract_json(text: str) -> Dict[str, Any]:
        cleaned = text.strip()
        fence = re.search(r"\{.*\}", cleaned, re.DOTALL)
        if fence:
            cleaned = fence.group(0)
        return json.loads(cleaned)

    @staticmethod
    def _ensure_list(value: Any, fallback: list[str]) -> list[str]:
        if isinstance(value, list):
            items = [str(x).strip() for x in value if str(x).strip()]
            if items:
                return items[:6]
        return fallback
