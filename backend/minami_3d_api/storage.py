"""Storage signing helpers for Supabase Storage and Cloudflare R2.

Supports short-lived direct PUT upload URLs (no base64 through API server)
and signed GET download URLs with optional Content-Disposition attachment.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import hmac
import os
import re
import urllib.parse
import uuid
from dataclasses import dataclass
from typing import Dict, Optional

import httpx

ALLOWED_EXTENSIONS = {"jpg", "jpeg", "png", "webp"}
ALLOWED_CONTENT_TYPES = {
    "image/jpeg",
    "image/png",
    "image/webp",
}
# Legacy 4-digit codes stay valid; new codes are 8 unambiguous
# characters so customer order codes practically never collide.
ORDER_CODE_RE = re.compile(r"^MINAMI-3D-(?:[0-9]{4}|[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8})$")
SAFE_KEY_RE = re.compile(r"^uploads/MINAMI-3D-(?:[0-9]{4}|[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8})/[A-Za-z0-9._-]+$")
SAFE_NAME_RE = re.compile(r"[^A-Za-z0-9._-]+")


def sanitize_filename(file_name: str) -> str:
    base = os.path.basename(file_name.strip())
    if not base:
        raise ValueError("file_name is required")
    cleaned = SAFE_NAME_RE.sub("_", base).strip("._")
    if "." not in cleaned:
        raise ValueError("file_name must include an image extension")
    ext = cleaned.rsplit(".", 1)[-1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise ValueError(f"Unsupported image extension: .{ext}")
    stem = cleaned.rsplit(".", 1)[0].strip("._")[:60] or "photo"
    return f"{stem}.{ext}"


def validate_order_code(order_code: str) -> str:
    code = order_code.strip().upper()
    if not ORDER_CODE_RE.match(code):
        raise ValueError("order_code must match MINAMI-3D-XXXXXXXX")
    return code


def validate_content_type(content_type: str) -> str:
    ctype = content_type.split(";", 1)[0].strip().lower()
    if ctype not in ALLOWED_CONTENT_TYPES:
        raise ValueError(f"Unsupported content_type: {ctype}")
    return ctype


def build_storage_key(order_code: str, role: str, file_name: str) -> str:
    safe_code = validate_order_code(order_code)
    safe_role = "secondary" if role == "secondary" else "primary"
    safe_name = sanitize_filename(file_name)
    token = uuid.uuid4().hex[:12]
    return f"uploads/{safe_code}/{safe_role}_{token}_{safe_name}"


def validate_storage_key(storage_key: str) -> str:
    key = storage_key.strip().lstrip("/")
    if ".." in key or not SAFE_KEY_RE.match(key):
        raise ValueError("Invalid storage_key format")
    ext = key.rsplit(".", 1)[-1].lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise ValueError(f"Unsupported storage_key extension: .{ext}")
    return key


@dataclass(frozen=True)
class SignedUploadResult:
    storage_key: str
    upload_url: str
    method: str
    headers: Dict[str, str]
    expires_in: int


def _hmac_sha256(key: bytes, msg: str) -> bytes:
    return hmac.new(key, msg.encode("utf-8"), hashlib.sha256).digest()


def _sigv4_signing_key(secret_key: str, date_stamp: str, region: str, service: str) -> bytes:
    k_date = _hmac_sha256(f"AWS4{secret_key}".encode("utf-8"), date_stamp)
    k_region = _hmac_sha256(k_date, region)
    k_service = _hmac_sha256(k_region, service)
    return _hmac_sha256(k_service, "aws4_request")


def presign_r2_url(
    *,
    method: str,
    account_id: str,
    bucket: str,
    object_key: str,
    access_key_id: str,
    secret_access_key: str,
    expires_in: int = 900,
    extra_query: Optional[Dict[str, str]] = None,
    now: Optional[dt.datetime] = None,
) -> str:
    """Pure-Python AWS SigV4 presigned URL generator for Cloudflare R2."""
    current = now or dt.datetime.now(dt.timezone.utc)
    amz_date = current.strftime("%Y%m%dT%H%M%SZ")
    date_stamp = current.strftime("%Y%m%d")
    region = "auto"
    service = "s3"
    host = f"{account_id}.r2.cloudflarestorage.com"
    credential_scope = f"{date_stamp}/{region}/{service}/aws4_request"
    canonical_uri = "/" + urllib.parse.quote(f"{bucket}/{object_key.lstrip('/')}", safe="/-_.~")

    params: Dict[str, str] = {
        "X-Amz-Algorithm": "AWS4-HMAC-SHA256",
        "X-Amz-Credential": f"{access_key_id}/{credential_scope}",
        "X-Amz-Date": amz_date,
        "X-Amz-Expires": str(expires_in),
        "X-Amz-SignedHeaders": "host",
    }
    if extra_query:
        params.update(extra_query)

    canonical_query = "&".join(
        f"{urllib.parse.quote(k, safe='-_.~')}={urllib.parse.quote(v, safe='-_.~')}"
        for k, v in sorted(params.items())
    )
    canonical_headers = f"host:{host}\n"
    canonical_request = "\n".join(
        [
            method.upper(),
            canonical_uri,
            canonical_query,
            canonical_headers,
            "host",
            "UNSIGNED-PAYLOAD",
        ]
    )
    string_to_sign = "\n".join(
        [
            "AWS4-HMAC-SHA256",
            amz_date,
            credential_scope,
            hashlib.sha256(canonical_request.encode("utf-8")).hexdigest(),
        ]
    )
    signing_key = _sigv4_signing_key(secret_access_key, date_stamp, region, service)
    signature = hmac.new(signing_key, string_to_sign.encode("utf-8"), hashlib.sha256).hexdigest()
    return f"https://{host}{canonical_uri}?{canonical_query}&X-Amz-Signature={signature}"


class StorageBackend:
    """Unified interface for Supabase Storage and Cloudflare R2."""

    def __init__(self, backend: Optional[str] = None) -> None:
        self.backend = (backend or os.getenv("MINAMI_3D_STORAGE_BACKEND", "r2")).strip().lower()
        self.expires_in = int(os.getenv("MINAMI_3D_SIGNED_URL_TTL_SECONDS", "900"))

        # Supabase config
        self.supabase_url = os.getenv("SUPABASE_URL", "").rstrip("/")
        self.supabase_service_key = os.getenv("SUPABASE_SERVICE_ROLE_KEY", "")
        self.supabase_bucket = os.getenv("MINAMI_3D_BUCKET", "minami-3d-private")

        # Cloudflare R2 config
        self.r2_account_id = os.getenv("R2_ACCOUNT_ID", "")
        self.r2_access_key_id = os.getenv("R2_ACCESS_KEY_ID", "")
        self.r2_secret_access_key = os.getenv("R2_SECRET_ACCESS_KEY", "")
        self.r2_bucket = os.getenv("R2_BUCKET", "")

    def missing_env_vars(self) -> list[str]:
        if self.backend == "supabase":
            required = {
                "SUPABASE_URL": self.supabase_url,
                "SUPABASE_SERVICE_ROLE_KEY": self.supabase_service_key,
                "MINAMI_3D_BUCKET": self.supabase_bucket,
            }
        elif self.backend == "r2":
            required = {
                "R2_ACCOUNT_ID": self.r2_account_id,
                "R2_ACCESS_KEY_ID": self.r2_access_key_id,
                "R2_SECRET_ACCESS_KEY": self.r2_secret_access_key,
                "R2_BUCKET": self.r2_bucket,
            }
        else:
            return []
        return [name for name, value in required.items() if not value]

    async def sign_upload(
        self,
        *,
        storage_key: str,
        content_type: str,
    ) -> SignedUploadResult:
        validate_storage_key(storage_key)
        ctype = validate_content_type(content_type)

        if self.backend == "r2":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing R2 env vars: {', '.join(missing)}")
            url = presign_r2_url(
                method="PUT",
                account_id=self.r2_account_id,
                bucket=self.r2_bucket,
                object_key=storage_key,
                access_key_id=self.r2_access_key_id,
                secret_access_key=self.r2_secret_access_key,
                expires_in=self.expires_in,
            )
            return SignedUploadResult(
                storage_key=storage_key,
                upload_url=url,
                method="PUT",
                headers={"Content-Type": ctype},
                expires_in=self.expires_in,
            )

        if self.backend == "supabase":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing Supabase env vars: {', '.join(missing)}")
            sign_endpoint = (
                f"{self.supabase_url}/storage/v1/object/upload/sign/"
                f"{self.supabase_bucket}/{urllib.parse.quote(storage_key, safe='/')}"
            )
            headers = {
                "Authorization": f"Bearer {self.supabase_service_key}",
                "apikey": self.supabase_service_key,
            }
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(sign_endpoint, headers=headers, json={})
                resp.raise_for_status()
                payload = resp.json()
            raw_path = payload.get("url") or payload.get("signedURL")
            if not raw_path:
                raise RuntimeError("Supabase did not return a signed upload URL")
            upload_url = (
                raw_path
                if raw_path.startswith("http")
                else f"{self.supabase_url}/storage/v1{raw_path}"
            )
            return SignedUploadResult(
                storage_key=storage_key,
                upload_url=upload_url,
                method="PUT",
                headers={"Content-Type": ctype, "x-upsert": "true"},
                expires_in=self.expires_in,
            )

        raise RuntimeError(f"Unsupported MINAMI_3D_STORAGE_BACKEND: {self.backend}")

    async def get_object_text(self, object_key: str) -> Optional[str]:
        """Read a small private object (admin render-code hashes)."""
        key = object_key.strip().lstrip("/")
        if ".." in key:
            raise ValueError("Invalid object_key")
        if self.backend == "supabase":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing Supabase env vars: {', '.join(missing)}")
            endpoint = (
                f"{self.supabase_url}/storage/v1/object/"
                f"{self.supabase_bucket}/{urllib.parse.quote(key, safe='/')}"
            )
            headers = {
                "Authorization": f"Bearer {self.supabase_service_key}",
                "apikey": self.supabase_service_key,
            }
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.get(endpoint, headers=headers)
            if resp.status_code == 404:
                return None
            resp.raise_for_status()
            return resp.text
        if self.backend == "r2":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing R2 env vars: {', '.join(missing)}")
            url = presign_r2_url(
                method="GET", account_id=self.r2_account_id, bucket=self.r2_bucket,
                object_key=key, access_key_id=self.r2_access_key_id,
                secret_access_key=self.r2_secret_access_key, expires_in=300,
            )
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.get(url)
            if resp.status_code == 404:
                return None
            resp.raise_for_status()
            return resp.text
        raise RuntimeError(f"Unsupported MINAMI_3D_STORAGE_BACKEND: {self.backend}")

    async def put_object_text(self, object_key: str, text: str) -> None:
        """Write a small private object (admin render-code hashes)."""
        key = object_key.strip().lstrip("/")
        if ".." in key:
            raise ValueError("Invalid object_key")
        if self.backend == "supabase":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing Supabase env vars: {', '.join(missing)}")
            endpoint = (
                f"{self.supabase_url}/storage/v1/object/"
                f"{self.supabase_bucket}/{urllib.parse.quote(key, safe='/')}"
            )
            headers = {
                "Authorization": f"Bearer {self.supabase_service_key}",
                "apikey": self.supabase_service_key,
                "Content-Type": "application/json",
                "x-upsert": "true",
            }
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(endpoint, headers=headers, content=text.encode("utf-8"))
            resp.raise_for_status()
            return
        if self.backend == "r2":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing R2 env vars: {', '.join(missing)}")
            url = presign_r2_url(
                method="PUT", account_id=self.r2_account_id, bucket=self.r2_bucket,
                object_key=key, access_key_id=self.r2_access_key_id,
                secret_access_key=self.r2_secret_access_key, expires_in=300,
            )
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.put(
                    url, content=text.encode("utf-8"),
                    headers={"Content-Type": "application/json"},
                )
            resp.raise_for_status()
            return
        raise RuntimeError(f"Unsupported MINAMI_3D_STORAGE_BACKEND: {self.backend}")

    async def sign_download(
        self,
        storage_key: str,
        *,
        attachment_filename: Optional[str] = None,
    ) -> str:
        key = storage_key.strip().lstrip("/")
        if ".." in key:
            raise ValueError("Invalid storage_key")

        if self.backend == "r2":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing R2 env vars: {', '.join(missing)}")
            extra = (
                {"response-content-disposition": f'attachment; filename="{attachment_filename}"'}
                if attachment_filename
                else None
            )
            return presign_r2_url(
                method="GET",
                account_id=self.r2_account_id,
                bucket=self.r2_bucket,
                object_key=key,
                access_key_id=self.r2_access_key_id,
                secret_access_key=self.r2_secret_access_key,
                expires_in=self.expires_in,
                extra_query=extra,
            )

        if self.backend == "supabase":
            missing = self.missing_env_vars()
            if missing:
                raise RuntimeError(f"Missing Supabase env vars: {', '.join(missing)}")
            endpoint = (
                f"{self.supabase_url}/storage/v1/object/sign/"
                f"{self.supabase_bucket}/{urllib.parse.quote(key, safe='/')}"
            )
            body: Dict[str, object] = {"expiresIn": self.expires_in}
            if attachment_filename:
                body["download"] = attachment_filename
            headers = {
                "Authorization": f"Bearer {self.supabase_service_key}",
                "apikey": self.supabase_service_key,
            }
            async with httpx.AsyncClient(timeout=20.0) as client:
                resp = await client.post(endpoint, headers=headers, json=body)
                resp.raise_for_status()
                payload = resp.json()
            raw_path = payload.get("signedURL") or payload.get("url")
            if not raw_path:
                raise RuntimeError("Supabase did not return a signed download URL")
            return (
                raw_path
                if raw_path.startswith("http")
                else f"{self.supabase_url}/storage/v1{raw_path}"
            )

        raise RuntimeError(f"Unsupported MINAMI_3D_STORAGE_BACKEND: {self.backend}")
