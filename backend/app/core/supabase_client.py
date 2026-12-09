"""Lightweight async Supabase REST, Auth, and Storage client."""

from typing import Any, Dict, List, Optional
import httpx
from fastapi import HTTPException, status

from app.core.config import Settings


class ConfigurationRequiredError(HTTPException):
    """Raised when a required external integration key is missing."""

    def __init__(self, service: str, message: str):
        super().__init__(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail={
                "code": "configuration_required",
                "service": service,
                "message": message,
            },
        )


class SupabaseClient:
    """Async wrapper over Supabase GoTrue Auth, PostgREST, and Storage REST APIs."""

    def __init__(self, settings: Settings):
        self.settings = settings
        self.base_url = settings.supabase_url.rstrip("/")
        self.anon_key = settings.supabase_anon_key
        self.service_role_key = settings.supabase_service_role_key

    def _ensure_configured(self) -> None:
        if not self.settings.is_supabase_configured:
            raise ConfigurationRequiredError(
                "supabase",
                "Supabase is not configured. Set SUPABASE_URL and SUPABASE_ANON_KEY in backend/.env.",
            )

    def _headers(self, access_token: Optional[str] = None, use_service_role: bool = False) -> Dict[str, str]:
        api_key = self.service_role_key if (use_service_role and self.service_role_key) else self.anon_key
        bearer = self.service_role_key if (use_service_role and self.service_role_key) else (access_token or api_key)
        return {
            "apikey": api_key,
            "Authorization": f"Bearer {bearer}",
            "Content-Type": "application/json",
        }

    # ------------------------------------------------------------------
    # AUTH (GoTrue)
    # ------------------------------------------------------------------
    async def sign_up(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/auth/v1/signup",
                headers=self._headers(),
                json=payload,
            )
        return self._parse_response(resp)

    async def sign_in_with_password(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/auth/v1/token?grant_type=password",
                headers=self._headers(),
                json=payload,
            )
        return self._parse_response(resp)

    async def send_otp(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/auth/v1/otp",
                headers=self._headers(),
                json=payload,
            )
        return self._parse_response(resp)

    async def verify_otp(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/auth/v1/verify",
                headers=self._headers(),
                json=payload,
            )
        return self._parse_response(resp)

    async def recover_password(self, email: str) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/auth/v1/recover",
                headers=self._headers(),
                json={"email": email},
            )
        return self._parse_response(resp)

    async def admin_create_user(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/auth/v1/admin/users",
                headers=self._headers(use_service_role=True),
                json=payload,
            )
        return self._parse_response(resp)

    async def admin_update_user(self, user_id: str, payload: Dict[str, Any]) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.put(
                f"{self.base_url}/auth/v1/admin/users/{user_id}",
                headers=self._headers(use_service_role=True),
                json=payload,
            )
        return self._parse_response(resp)

    async def get_auth_user(self, access_token: str) -> Dict[str, Any]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=15.0) as client:
            resp = await client.get(
                f"{self.base_url}/auth/v1/user",
                headers=self._headers(access_token=access_token),
            )
        return self._parse_response(resp)

    # ------------------------------------------------------------------
    # POSTGREST CRUD
    # ------------------------------------------------------------------
    async def select(
        self,
        table: str,
        params: Optional[Dict[str, str]] = None,
        access_token: Optional[str] = None,
        use_service_role: bool = False,
    ) -> List[Dict[str, Any]]:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.get(
                f"{self.base_url}/rest/v1/{table}",
                headers=self._headers(access_token=access_token, use_service_role=use_service_role),
                params=params or {},
            )
        data = self._parse_response(resp)
        return data if isinstance(data, list) else []

    async def insert(
        self,
        table: str,
        payload: Dict[str, Any],
        access_token: Optional[str] = None,
        use_service_role: bool = False,
    ) -> Dict[str, Any]:
        self._ensure_configured()
        headers = self._headers(access_token=access_token, use_service_role=use_service_role)
        headers["Prefer"] = "return=representation"
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.post(
                f"{self.base_url}/rest/v1/{table}",
                headers=headers,
                json=payload,
            )
        data = self._parse_response(resp)
        if isinstance(data, list) and data:
            return data[0]
        return data if isinstance(data, dict) else {}

    async def update(
        self,
        table: str,
        match_params: Dict[str, str],
        payload: Dict[str, Any],
        access_token: Optional[str] = None,
        use_service_role: bool = False,
    ) -> List[Dict[str, Any]]:
        self._ensure_configured()
        headers = self._headers(access_token=access_token, use_service_role=use_service_role)
        headers["Prefer"] = "return=representation"
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.patch(
                f"{self.base_url}/rest/v1/{table}",
                headers=headers,
                params=match_params,
                json=payload,
            )
        data = self._parse_response(resp)
        return data if isinstance(data, list) else []

    async def delete(
        self,
        table: str,
        match_params: Dict[str, str],
        access_token: Optional[str] = None,
        use_service_role: bool = False,
    ) -> None:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=20.0) as client:
            resp = await client.delete(
                f"{self.base_url}/rest/v1/{table}",
                headers=self._headers(access_token=access_token, use_service_role=use_service_role),
                params=match_params,
            )
        if resp.status_code >= 400:
            self._parse_response(resp)

    # ------------------------------------------------------------------
    # STORAGE
    # ------------------------------------------------------------------
    async def upload_file(
        self,
        bucket: str,
        object_path: str,
        content: bytes,
        content_type: str,
        access_token: Optional[str] = None,
    ) -> str:
        self._ensure_configured()
        headers = {
            "apikey": self.anon_key,
            "Authorization": f"Bearer {access_token or self.anon_key}",
            "Content-Type": content_type,
            "x-upsert": "true",
        }
        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.post(
                f"{self.base_url}/storage/v1/object/{bucket}/{object_path}",
                headers=headers,
                content=content,
            )
        self._parse_response(resp)
        return f"{bucket}/{object_path}"

    async def create_signed_url(
        self,
        bucket: str,
        object_path: str,
        expires_in: int = 3600,
        access_token: Optional[str] = None,
    ) -> str:
        self._ensure_configured()
        async with httpx.AsyncClient(timeout=15.0) as client:
            resp = await client.post(
                f"{self.base_url}/storage/v1/object/sign/{bucket}/{object_path}",
                headers=self._headers(access_token=access_token),
                json={"expiresIn": expires_in},
            )
        data = self._parse_response(resp)
        signed_path = data.get("signedURL") or data.get("signedUrl") or ""
        if signed_path.startswith("/"):
            return f"{self.base_url}/storage/v1{signed_path}"
        return signed_path

    @staticmethod
    def _parse_response(resp: httpx.Response) -> Any:
        if resp.status_code >= 400:
            try:
                err_body = resp.json()
            except Exception:
                err_body = {"message": resp.text or "Supabase request failed"}
            detail = (
                err_body.get("msg")
                or err_body.get("error_description")
                or err_body.get("message")
                or err_body.get("error")
                or str(err_body)
            )
            raise HTTPException(
                status_code=resp.status_code if resp.status_code < 500 else status.HTTP_502_BAD_GATEWAY,
                detail={"code": "supabase_error", "message": detail},
            )
        if not resp.text:
            return {}
        return resp.json()
