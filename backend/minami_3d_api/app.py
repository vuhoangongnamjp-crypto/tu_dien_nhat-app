"""FastAPI backend proxy for MINAMI 3D Studio.

Routes:
  GET  /health
  POST /api/3d/uploads/sign    -> short-lived signed/presigned PUT URL (R2 / Supabase)
  POST /api/3d/generate        -> enqueue Human/Portrait 3D job using storage_key(s)
  GET  /api/3d/jobs/{job_id}   -> normalized polling status + .glb/.obj download URLs
  POST /api/3d/orders/notify   -> send MINAMI-3D-XXXX + storage_key to Telegram/webhook

Never commit real secrets. Copy .env.example to .env or inject via host secret manager.
"""

from __future__ import annotations

import asyncio
import datetime as dt
import hashlib
import hmac
import secrets
import json
import os
import time
from collections import defaultdict, deque
from typing import Dict, List, Literal, Optional

import httpx
from dotenv import load_dotenv
from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from .providers import (
    GenerationJobInput,
    Human3DProviderAdapter,
    ProviderUpstreamError,
    create_provider_adapter,
)
from .storage import (
    StorageBackend,
    build_storage_key,
    validate_content_type,
    validate_order_code,
    validate_storage_key,
)

load_dotenv()

MAX_UPLOAD_BYTES = int(os.getenv("MINAMI_3D_MAX_UPLOAD_BYTES", str(20 * 1024 * 1024)))
DEFAULT_ALLOWED_ORIGIN = "https://tudien.nhatnguminami.online"


def parse_allowed_origins(raw: Optional[str] = None) -> List[str]:
    source = raw if raw is not None else os.getenv("MINAMI_3D_ALLOWED_ORIGINS", DEFAULT_ALLOWED_ORIGIN)
    origins = [item.strip().rstrip("/") for item in source.split(",") if item.strip()]
    return origins or [DEFAULT_ALLOWED_ORIGIN]


class SignUploadRequest(BaseModel):
    order_code: str
    role: Literal["primary", "secondary"] = "primary"
    file_name: str
    content_type: str
    file_size: int = Field(gt=0)
    angle: Optional[Literal["side_45", "back"]] = None


class GenerateRequest(BaseModel):
    order_code: str
    storage_key: Optional[str] = None
    primary_storage_key: Optional[str] = None
    secondary_storage_key: Optional[str] = None
    secondary_angle: Optional[Literal["side_45", "back"]] = None
    height_cm: Literal[12, 15, 20] = 15
    style: Literal["photorealistic_human", "stylized"] = "photorealistic_human"
    notes: Optional[str] = Field(default=None, max_length=2000)
    contact_channel: Optional[str] = Field(default=None, max_length=40)
    contact_value: Optional[str] = Field(default=None, max_length=200)
    approval_code: Optional[str] = Field(default=None, max_length=80)


class NotifyOrderRequest(BaseModel):
    order_code: str
    job_id: str
    storage_key: Optional[str] = None
    primary_storage_key: Optional[str] = None
    secondary_storage_key: Optional[str] = None
    secondary_angle: Optional[Literal["side_45", "back"]] = None
    height_cm: Optional[int] = None
    style: Optional[str] = None
    notes: Optional[str] = Field(default=None, max_length=2000)
    contact_channel: Optional[str] = None
    contact_value: Optional[str] = None
    glb_url: Optional[str] = None
    obj_url: Optional[str] = None
    message: Optional[str] = None


def format_order_message(payload: NotifyOrderRequest) -> str:
    primary_key = payload.primary_storage_key or payload.storage_key or "(none)"
    lines = [
        f"🆕 Đơn MINAMI 3D: {payload.order_code}",
        f"Job ID: {payload.job_id}",
        f"Primary storage_key: {primary_key}",
    ]
    if payload.secondary_storage_key:
        angle = payload.secondary_angle or "secondary"
        lines.append(f"Secondary storage_key ({angle}): {payload.secondary_storage_key}")
    if payload.height_cm:
        lines.append(f"Chiều cao: {payload.height_cm}cm")
    if payload.style:
        lines.append(f"Phong cách: {payload.style}")
    if payload.contact_channel or payload.contact_value:
        lines.append(f"Liên hệ: {payload.contact_channel or '-'} / {payload.contact_value or '-'}")
    if payload.notes:
        lines.append(f"Ghi chú: {payload.notes}")
    if payload.glb_url:
        lines.append(f"GLB: {payload.glb_url}")
    if payload.obj_url:
        lines.append(f"OBJ: {payload.obj_url}")
    if payload.message:
        lines.append(payload.message)
    return "\n".join(lines)


def create_app(
    *,
    storage: Optional[StorageBackend] = None,
    provider: Optional[Human3DProviderAdapter] = None,
    admin_email_verifier=None,
) -> FastAPI:
    app = FastAPI(title="MINAMI 3D Studio API Proxy", version="1.0.0")
    allowed_origins = parse_allowed_origins()
    app.add_middleware(
        CORSMiddleware,
        allow_origins=allowed_origins,
        allow_credentials=False,
        allow_methods=["GET", "POST", "OPTIONS"],
        allow_headers=["Content-Type", "Authorization"],
    )

    # In-memory job metadata map for attaching storage_key references during polling.
    # Replace with Redis/Postgres in multi-instance production deployments.
    job_metadata: Dict[str, Dict[str, Optional[str]]] = {}
    # Anti-abuse: each render costs real AI credit, so a
    # deposit/approval code issued by the admin after Facebook contact is
    # required. Codes live only in Render env MINAMI_3D_RENDER_CODES
    # (comma-separated), are single-use per process, and attempts are
    # rate-limited per client IP. No codes configured = render locked.
    used_code_hashes: set = set()
    generate_attempts: Dict[str, deque] = defaultdict(deque)
    RATE_LIMIT = int(os.getenv("MINAMI_3D_GENERATE_RATE_LIMIT", "5"))
    RATE_WINDOW = int(os.getenv("MINAMI_3D_GENERATE_RATE_WINDOW_SECONDS", "3600"))
    # Admin-issued render codes: only hashes are stored, in a private
    # object in the existing private bucket, so they survive restarts.
    # No SQL / Supabase schema change. Issuing requires a Supabase login
    # token whose email is allowlisted in MINAMI_3D_ADMIN_EMAILS (Render
    # env, set by the owner; never shipped in the web client).
    render_lock = asyncio.Lock()
    CODE_STORE_KEY = "admin/render-codes.json"
    _memory_code_store: Dict[str, object] = {"codes": []}

    def _configured_code_hashes() -> set:
        raw = os.getenv("MINAMI_3D_RENDER_CODES", "")
        return {
            hashlib.sha256(code.strip().encode()).hexdigest()
            for code in raw.split(",")
            if code.strip()
        }

    def _admin_emails() -> set:
        raw = os.getenv("MINAMI_3D_ADMIN_EMAILS", "")
        return {item.strip().lower() for item in raw.split(",") if item.strip()}

    async def _load_code_store() -> Dict[str, object]:
        st = _storage()
        getter = getattr(st, "get_object_text", None)
        if getter is None:
            return _memory_code_store
        try:
            text = await getter(CODE_STORE_KEY)
        except Exception:
            return _memory_code_store
        if not text:
            return {"codes": []}
        try:
            data = json.loads(text)
        except (ValueError, TypeError):
            return {"codes": []}
        if not isinstance(data, dict) or not isinstance(data.get("codes"), list):
            return {"codes": []}
        return data

    async def _save_code_store(store: Dict[str, object]) -> None:
        _memory_code_store.clear()
        _memory_code_store.update(store)
        st = _storage()
        putter = getattr(st, "put_object_text", None)
        if putter is None:
            return
        await putter(CODE_STORE_KEY, json.dumps(store))

    async def _verify_admin_email(token: str) -> Optional[str]:
        if admin_email_verifier is not None:
            return await admin_email_verifier(token)
        auth_url = os.getenv(
            "MINAMI_3D_AUTH_SUPABASE_URL",
            "https://whtxuqdjlwpcrbbptced.supabase.co",
        ).rstrip("/")
        anon_key = os.getenv(
            "MINAMI_3D_AUTH_SUPABASE_ANON_KEY",
            "sb_publishable_SJxJ_RVc0iYLF4GhL9ylIA_wHeKoa0f",
        )
        try:
            async with httpx.AsyncClient(timeout=15.0) as client:
                resp = await client.get(
                    f"{auth_url}/auth/v1/user",
                    headers={
                        "apikey": anon_key,
                        "Authorization": f"Bearer {token}",
                    },
                )
        except httpx.HTTPError:
            return None
        if resp.status_code != 200:
            return None
        try:
            email = resp.json().get("email")
        except ValueError:
            return None
        return email.strip().lower() if isinstance(email, str) and email.strip() else None

    async def _require_admin(request: Request) -> str:
        allowlist = _admin_emails()
        if not allowlist:
            raise HTTPException(
                status_code=503,
                detail="Chưa cấu hình email admin tạo mã render trên máy chủ (MINAMI_3D_ADMIN_EMAILS).",
            )
        auth = request.headers.get("authorization", "")
        token = auth[7:].strip() if auth.lower().startswith("bearer ") else ""
        if not token:
            raise HTTPException(status_code=401, detail="Cần đăng nhập tài khoản admin MINAMI.")
        email = await _verify_admin_email(token)
        if not email:
            raise HTTPException(status_code=401, detail="Phiên đăng nhập không hợp lệ. Hãy đăng nhập lại.")
        if email not in allowlist:
            raise HTTPException(status_code=403, detail="Tài khoản này không có quyền tạo mã render.")
        return email

    async def _check_render_gate(request: Request, approval_code: Optional[str]) -> str:
        client = request.client.host if request.client else "unknown"
        forwarded = request.headers.get("x-forwarded-for", "").split(",")[0].strip()
        key = forwarded or client
        now = time.monotonic()
        bucket = generate_attempts[key]
        while bucket and now - bucket[0] > RATE_WINDOW:
            bucket.popleft()
        if len(bucket) >= RATE_LIMIT:
            raise HTTPException(
                status_code=429,
                detail="Bạn đã thử tạo mô hình quá nhiều lần. Vui lòng chờ một lúc hoặc liên hệ MINAMI qua Facebook.",
            )
        bucket.append(now)
        code = (approval_code or "").strip()
        if not code:
            raise HTTPException(
                status_code=402,
                detail="Chưa có mã xác nhận render. Mỗi lần tạo mô hình tốn phí AI nên cần đặt cọc trước; liên hệ MINAMI qua Facebook để nhận mã.",
            )
        digest = hashlib.sha256(code.encode()).hexdigest()
        store = await _load_code_store()
        stored = {
            entry.get("hash"): entry
            for entry in store.get("codes", [])
            if isinstance(entry, dict) and entry.get("hash")
        }
        configured = _configured_code_hashes()
        if digest in stored:
            if stored[digest].get("used_at") or digest in used_code_hashes:
                raise HTTPException(
                    status_code=403,
                    detail="Mã xác nhận này đã dùng cho một lần render rồi. Liên hệ MINAMI qua Facebook nếu cần render thêm.",
                )
            return digest
        if not configured and not stored:
            raise HTTPException(
                status_code=402,
                detail="Render 3D cần đặt cọc trước vì mỗi lần tạo mô hình tốn phí AI. Vui lòng liên hệ MINAMI qua Facebook để đặt cọc và nhận mã xác nhận render.",
            )
        if not any(hmac.compare_digest(digest, item) for item in configured):
            raise HTTPException(
                status_code=403,
                detail="Mã xác nhận render không đúng. Kiểm tra lại mã MINAMI đã gửi qua Facebook.",
            )
        if digest in used_code_hashes:
            raise HTTPException(
                status_code=403,
                detail="Mã xác nhận này đã dùng cho một lần render rồi. Liên hệ MINAMI qua Facebook nếu cần render thêm.",
            )
        return digest

    async def _mark_code_used(digest: str, job_id: str) -> None:
        used_code_hashes.add(digest)
        try:
            store = await _load_code_store()
            codes = store.get("codes", [])
            found = False
            for entry in codes:
                if isinstance(entry, dict) and entry.get("hash") == digest:
                    entry["used_at"] = dt.datetime.now(dt.timezone.utc).isoformat()
                    entry["job_id"] = job_id
                    found = True
            if not found:
                codes.append({
                    "hash": digest,
                    "created_at": None,
                    "used_at": dt.datetime.now(dt.timezone.utc).isoformat(),
                    "job_id": job_id,
                    "source": "env",
                })
            store["codes"] = codes[-500:]
            await _save_code_store(store)
        except Exception:
            # Job already accepted by the provider; in-memory set still
            # blocks reuse for this process lifetime.
            pass

    def _storage() -> StorageBackend:
        return storage or StorageBackend()

    def _provider() -> Human3DProviderAdapter:
        return provider or create_provider_adapter()

    @app.get("/health")
    async def health() -> Dict[str, object]:
        st = _storage()
        return {
            "status": "ok",
            "storage_backend": st.backend,
            "provider": os.getenv("MINAMI_3D_PROVIDER", "tripo"),
            "missing_storage_env": st.missing_env_vars(),
            "allowed_origins": allowed_origins,
            "provider_key_configured": bool(os.getenv("MINAMI_3D_PROVIDER_API_KEY", "").strip()),
            "provider_base_url": os.getenv("MINAMI_3D_PROVIDER_BASE_URL", "https://openapi.tripo3d.ai/v3"),
            "provider_model": os.getenv("TRIPO_MODEL_VERSION", "v3.5-20261108"),
            "render_gate": "approval_code",
            "render_codes_configured": bool(_configured_code_hashes()),
            "admin_render_codes_configured": bool(_admin_emails()),
        }

    @app.post("/api/3d/uploads/sign")
    async def sign_upload(payload: SignUploadRequest) -> Dict[str, object]:
        if payload.file_size > MAX_UPLOAD_BYTES:
            raise HTTPException(
                status_code=413,
                detail=(
                    f"Tệp vượt giới hạn an toàn máy chủ ({MAX_UPLOAD_BYTES // (1024 * 1024)} MB)."
                ),
            )
        try:
            order_code = validate_order_code(payload.order_code)
            content_type = validate_content_type(payload.content_type)
            storage_key = build_storage_key(order_code, payload.role, payload.file_name)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

        try:
            signed = await _storage().sign_upload(
                storage_key=storage_key,
                content_type=content_type,
            )
        except RuntimeError as exc:
            raise HTTPException(status_code=503, detail=str(exc)) from exc

        return {
            "storage_key": signed.storage_key,
            "upload_url": signed.upload_url,
            "method": signed.method,
            "headers": signed.headers,
            "expires_in": signed.expires_in,
        }

    @app.get("/api/3d/admin/status")
    async def admin_status(request: Request) -> Dict[str, object]:
        allowlist = _admin_emails()
        if not allowlist:
            return {"is_admin": False, "configured": False}
        auth = request.headers.get("authorization", "")
        token = auth[7:].strip() if auth.lower().startswith("bearer ") else ""
        if not token:
            return {"is_admin": False, "configured": True}
        email = await _verify_admin_email(token)
        return {"is_admin": bool(email and email in allowlist), "configured": True}

    @app.post("/api/3d/admin/render-codes")
    async def create_render_code(request: Request) -> Dict[str, object]:
        await _require_admin(request)
        alphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
        code = "MINAMI-" + "".join(secrets.choice(alphabet) for _ in range(4)) + "-" + "".join(
            secrets.choice(alphabet) for _ in range(4)
        )
        digest = hashlib.sha256(code.encode()).hexdigest()
        async with render_lock:
            store = await _load_code_store()
            codes = store.get("codes", [])
            codes.append({
                "hash": digest,
                "created_at": dt.datetime.now(dt.timezone.utc).isoformat(),
                "used_at": None,
                "job_id": None,
                "source": "admin_button",
            })
            store["codes"] = codes[-500:]
            try:
                await _save_code_store(store)
            except Exception as exc:
                raise HTTPException(
                    status_code=503,
                    detail="Chưa lưu được mã render bền vững. Hãy thử lại sau ít phút.",
                ) from exc
        return {"code": code, "single_use": True}

    async def _generate_locked(payload: GenerateRequest, request: Request) -> Dict[str, object]:
        code_digest = await _check_render_gate(request, payload.approval_code)
        raw_primary = payload.primary_storage_key or payload.storage_key
        if not raw_primary:
            raise HTTPException(status_code=400, detail="Thiếu ảnh đã tải lên. Hãy chọn ảnh và thử lại.")

        try:
            order_code = validate_order_code(payload.order_code)
            primary_key = validate_storage_key(raw_primary)
            secondary_key = (
                validate_storage_key(payload.secondary_storage_key)
                if payload.secondary_storage_key
                else None
            )
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

        st = _storage()
        try:
            primary_url = await st.sign_download(primary_key)
            secondary_url = await st.sign_download(secondary_key) if secondary_key else None
            job = await _provider().submit(
                GenerationJobInput(
                    order_code=order_code,
                    primary_image_url=primary_url,
                    primary_storage_key=primary_key,
                    secondary_image_url=secondary_url,
                    secondary_storage_key=secondary_key,
                    secondary_angle=payload.secondary_angle if secondary_key else None,
                    height_cm=payload.height_cm,
                    style=payload.style,
                    notes=payload.notes,
                )
            )
        except ProviderUpstreamError as exc:
            raise HTTPException(status_code=502, detail=f"AI 3D từ chối yêu cầu (Tripo {exc.status_code}, mã {exc.code}): {exc.upstream_message}") from exc
        except RuntimeError as exc:
            raise HTTPException(status_code=503, detail=str(exc)) from exc
        except httpx.HTTPError as exc:
            raise HTTPException(status_code=502, detail=f"Máy chủ AI 3D tạm thời không phản hồi ({type(exc).__name__}). Hãy thử lại sau ít phút.") from exc

        await _mark_code_used(code_digest, job.job_id)
        job_metadata[job.job_id] = {
            "order_code": order_code,
            "primary_storage_key": primary_key,
            "secondary_storage_key": secondary_key,
        }
        response = job.to_dict()
        response["order_code"] = order_code
        response["primary_storage_key"] = primary_key
        if secondary_key:
            response["secondary_storage_key"] = secondary_key
        return response

    @app.post("/api/3d/generate")
    async def generate_3d(payload: GenerateRequest, request: Request) -> Dict[str, object]:
        async with render_lock:
            return await _generate_locked(payload, request)

    @app.get("/api/3d/jobs/{job_id}")
    async def get_job_status(job_id: str) -> Dict[str, object]:
        try:
            status = await _provider().poll(job_id)
        except ProviderUpstreamError as exc:
            raise HTTPException(status_code=502, detail=f"AI 3D từ chối đọc trạng thái (Tripo {exc.status_code}, mã {exc.code}): {exc.upstream_message}") from exc
        except RuntimeError as exc:
            raise HTTPException(status_code=503, detail=str(exc)) from exc
        except httpx.HTTPError as exc:
            raise HTTPException(status_code=502, detail="Chưa đọc được trạng thái mô hình. Hãy thử lại sau ít phút.") from exc

        result = status.to_dict()
        meta = job_metadata.get(job_id)
        if meta:
            if meta.get("primary_storage_key"):
                result["primary_storage_key"] = meta["primary_storage_key"]
            if meta.get("secondary_storage_key"):
                result["secondary_storage_key"] = meta["secondary_storage_key"]
        return result

    @app.post("/api/3d/orders/notify")
    async def notify_order(payload: NotifyOrderRequest) -> Dict[str, object]:
        try:
            order_code = validate_order_code(payload.order_code)
            raw_primary = payload.primary_storage_key or payload.storage_key
            if not raw_primary:
                raise HTTPException(status_code=400, detail="Thiếu thông tin ảnh của đơn hàng.")
            validate_storage_key(raw_primary)
            if payload.secondary_storage_key:
                validate_storage_key(payload.secondary_storage_key)
        except ValueError as exc:
            raise HTTPException(status_code=400, detail=str(exc)) from exc

        webhook_url = os.getenv("MINAMI_3D_WEBHOOK_URL", "").strip()
        webhook_secret = os.getenv("MINAMI_3D_WEBHOOK_SECRET", "").strip()
        telegram_token = os.getenv("TELEGRAM_BOT_TOKEN", "").strip()
        telegram_chat_id = os.getenv("TELEGRAM_CHAT_ID", "").strip()

        if not webhook_url and not (telegram_token and telegram_chat_id):
            raise HTTPException(
                status_code=503,
                detail="Chưa cấu hình MINAMI_3D_WEBHOOK_URL hoặc TELEGRAM_BOT_TOKEN/TELEGRAM_CHAT_ID.",
            )

        delivered: List[str] = []
        message_text = format_order_message(payload)
        try:
            await _deliver_notification(webhook_url, webhook_secret, telegram_token, telegram_chat_id, payload, message_text, delivered)
        except httpx.HTTPError as exc:
            raise HTTPException(status_code=502, detail="Chưa gửi được thông báo đơn. Hãy liên hệ MINAMI qua Facebook kèm mã đơn.") from exc
        return {"status": "sent", "order_code": order_code, "delivered": delivered}

    async def _deliver_notification(webhook_url, webhook_secret, telegram_token, telegram_chat_id, payload, message_text, delivered):
        async with httpx.AsyncClient(timeout=20.0) as client:
            if webhook_url:
                body_bytes = json.dumps(payload.model_dump(), ensure_ascii=False).encode("utf-8")
                headers = {"Content-Type": "application/json"}
                if webhook_secret:
                    signature = hmac.new(
                        webhook_secret.encode("utf-8"),
                        body_bytes,
                        hashlib.sha256,
                    ).hexdigest()
                    headers["X-Minami-Signature"] = f"sha256={signature}"
                resp = await client.post(webhook_url, content=body_bytes, headers=headers)
                resp.raise_for_status()
                delivered.append("webhook")

            if telegram_token and telegram_chat_id:
                tg_url = f"https://api.telegram.org/bot{telegram_token}/sendMessage"
                resp = await client.post(
                    tg_url,
                    json={
                        "chat_id": telegram_chat_id,
                        "text": message_text,
                        "disable_web_page_preview": True,
                    },
                )
                resp.raise_for_status()
                delivered.append("telegram")

    return app


app = create_app()
