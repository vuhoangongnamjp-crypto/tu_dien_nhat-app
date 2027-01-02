"""Backend tests for MINAMI 3D API (mock provider/storage, no secrets).

Run: python -m pytest backend/minami_3d_api/test_minami_3d_api.py
or:  python backend/minami_3d_api/test_minami_3d_api.py
"""

from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))

from backend.minami_3d_api.app import create_app, parse_allowed_origins
from backend.minami_3d_api.providers import (
    GenerationJobInput,
    MockHumanAdapter,
    ProviderUpstreamError,
    TripoHumanAdapter,
)
from backend.minami_3d_api.storage import (
    SignedUploadResult,
    build_storage_key,
    validate_content_type,
    validate_storage_key,
)


class FakeStorage:
    backend = "supabase"

    def __init__(self):
        self.objects = {}

    async def get_object_text(self, object_key):
        return self.objects.get(object_key)

    async def put_object_text(self, object_key, text):
        self.objects[object_key] = text

    def missing_env_vars(self):
        return []

    async def sign_upload(self, *, storage_key, content_type):
        return SignedUploadResult(storage_key, "https://example.com/upload", "PUT", {}, 900)

    async def sign_download(self, storage_key, *, attachment_filename=None):
        return f"https://example.com/{storage_key}?sig=1"


def test_tripo_v3_payload_single_photo():
    adapter = TripoHumanAdapter(api_key="test", base_url="https://openapi.tripo3d.ai/v3")
    payload = adapter.build_task_payload(
        GenerationJobInput(
            order_code="MINAMI-3D-1234",
            primary_image_url="https://example.com/wedding.jpg?sig=1",
            primary_storage_key="uploads/MINAMI-3D-1234/primary_x_wedding.jpg",
            secondary_image_url="https://example.com/ignored.jpg",
        )
    )
    assert payload["input"] == "https://example.com/wedding.jpg?sig=1"
    assert payload["model"] == "v3.5-20261108"
    assert payload["texture"] is True and payload["pbr"] is True
    assert "files" not in payload and "file" not in payload


def test_storage_validation():
    new_key = build_storage_key("MINAMI-3D-K7QX4M9P", "primary", "photo.jpg")
    assert validate_storage_key(new_key) == new_key
    key = build_storage_key("MINAMI-3D-1234", "primary", "Ảnh cưới.JPG")
    assert validate_storage_key(key) == key
    assert validate_content_type("image/jpeg") == "image/jpeg"
    for bad in ("image/tiff", "application/pdf"):
        try:
            validate_content_type(bad)
            raise AssertionError(bad)
        except ValueError:
            pass
    try:
        validate_storage_key("../etc/passwd")
        raise AssertionError("traversal")
    except ValueError:
        pass


def test_cors_origins():
    assert parse_allowed_origins("https://tudien.nhatnguminami.online/, http://localhost:8080") == [
        "https://tudien.nhatnguminami.online",
        "http://localhost:8080",
    ]


def test_api_flow_with_mocks():
    from fastapi.testclient import TestClient

    os.environ["MINAMI_3D_RENDER_CODES"] = "TEST-CODE-1"
    client = TestClient(create_app(storage=FakeStorage(), provider=MockHumanAdapter()))
    assert client.get("/health").status_code == 200

    # No render code -> no signed upload URL either.
    unsigned = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": "MINAMI-3D-1234",
            "role": "primary",
            "file_name": "wedding.jpg",
            "content_type": "image/jpeg",
            "file_size": 1024,
        },
    )
    assert unsigned.status_code == 402, unsigned.text
    signed = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": "MINAMI-3D-1234",
            "approval_code": "TEST-CODE-1",
            "role": "primary",
            "file_name": "wedding.jpg",
            "content_type": "image/jpeg",
            "file_size": 1024,
        },
    )
    assert signed.status_code == 200, signed.text
    key = signed.json()["storage_key"]

    too_big = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": "MINAMI-3D-1234",
            "role": "primary",
            "file_name": "wedding.jpg",
            "content_type": "image/jpeg",
            "file_size": 21 * 1024 * 1024,
        },
    )
    assert too_big.status_code == 413

    no_code = client.post(
        "/api/3d/generate",
        json={"order_code": "MINAMI-3D-1234", "primary_storage_key": key},
    )
    assert no_code.status_code == 402, no_code.text

    created = client.post(
        "/api/3d/generate",
        json={
            "order_code": "MINAMI-3D-1234",
            "primary_storage_key": key,
            "approval_code": "TEST-CODE-1",
        },
    )
    assert created.status_code == 200, created.text
    reused = client.post(
        "/api/3d/generate",
        json={
            "order_code": "MINAMI-3D-1234",
            "primary_storage_key": key,
            "approval_code": "TEST-CODE-1",
        },
    )
    assert reused.status_code == 403, reused.text
    job_id = created.json()["job_id"]

    status = client.get(f"/api/3d/jobs/{job_id}")
    assert status.status_code == 200
    assert status.json()["status"] == "completed"
    assert status.json()["glb_url"].endswith(".glb")

    notify = client.post(
        "/api/3d/orders/notify",
        json={"order_code": "MINAMI-3D-1234", "job_id": job_id, "primary_storage_key": key},
    )
    # No webhook/telegram in test env: the order is still recorded for
    # the admin instead of being lost.
    assert notify.status_code == 200, notify.text
    assert notify.json()["status"] == "recorded"
    assert notify.json()["recorded"] is True


def test_admin_render_code_single_use_persistent():
    from fastapi.testclient import TestClient

    os.environ["MINAMI_3D_ADMIN_EMAILS"] = "nam@example.com"
    os.environ.pop("MINAMI_3D_RENDER_CODES", None)
    storage = FakeStorage()

    async def verifier(token):
        return {"nam-token": "nam@example.com", "guest-token": "guest@example.com"}.get(token)

    client = TestClient(
        create_app(storage=storage, provider=MockHumanAdapter(), admin_email_verifier=verifier)
    )
    assert client.get("/api/3d/admin/status").json()["is_admin"] is False
    assert client.get(
        "/api/3d/admin/status", headers={"Authorization": "Bearer guest-token"}
    ).json()["is_admin"] is False
    assert client.get(
        "/api/3d/admin/status", headers={"Authorization": "Bearer nam-token"}
    ).json()["is_admin"] is True
    assert client.post("/api/3d/admin/render-codes").status_code == 401
    assert client.post(
        "/api/3d/admin/render-codes", headers={"Authorization": "Bearer guest-token"}
    ).status_code == 403
    made = client.post(
        "/api/3d/admin/render-codes", headers={"Authorization": "Bearer nam-token"}
    )
    assert made.status_code == 200, made.text
    code = made.json()["code"]
    assert code.startswith("MINAMI-") and code not in str(storage.objects)

    signed = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": "MINAMI-3D-1234",
            "approval_code": code,
            "role": "primary",
            "file_name": "wedding.jpg",
            "content_type": "image/jpeg",
            "file_size": 1024,
        },
    )
    assert signed.status_code == 200, signed.text
    key = signed.json()["storage_key"]
    created = client.post(
        "/api/3d/generate",
        json={"order_code": "MINAMI-3d-1234".upper(), "primary_storage_key": key, "approval_code": code},
    )
    assert created.status_code == 200, created.text

    # Fresh app instance (restart) sharing the same private storage:
    # the used code must stay used.
    client2 = TestClient(
        create_app(storage=storage, provider=MockHumanAdapter(), admin_email_verifier=verifier)
    )
    reused = client2.post(
        "/api/3d/generate",
        json={"order_code": "MINAMI-3D-1234", "primary_storage_key": key, "approval_code": code},
    )
    assert reused.status_code == 403, reused.text




def test_owner_admin_and_order_registry():
    from fastapi.testclient import TestClient

    # Owner is admin even with no MINAMI_3D_ADMIN_EMAILS configured;
    # env-configured admins keep working alongside.
    os.environ.pop("MINAMI_3D_ADMIN_EMAILS", None)
    os.environ.pop("MINAMI_3D_RENDER_CODES", None)
    for key in ("MINAMI_3D_WEBHOOK_URL", "TELEGRAM_BOT_TOKEN", "TELEGRAM_CHAT_ID"):
        os.environ.pop(key, None)
    storage = FakeStorage()

    async def verifier(token):
        return {
            "owner-token": "vuhoangongnamjp@gmail.com",
            "guest-token": "guest@example.com",
        }.get(token)

    client = TestClient(
        create_app(storage=storage, provider=MockHumanAdapter(), admin_email_verifier=verifier)
    )
    assert client.get(
        "/api/3d/admin/status", headers={"Authorization": "Bearer owner-token"}
    ).json()["is_admin"] is True
    assert client.get(
        "/api/3d/admin/status", headers={"Authorization": "Bearer guest-token"}
    ).json()["is_admin"] is False

    made = client.post(
        "/api/3d/admin/render-codes",
        json={"order_code": "MINAMI-3D-K7QX4M9P"},
        headers={"Authorization": "Bearer owner-token"},
    )
    assert made.status_code == 200, made.text
    assert made.json()["max_uses"] == 1
    assert made.json()["expires_at"] is None  # owner rule: never expires
    render_code = made.json()["code"]
    signed = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": "MINAMI-3D-K7QX4M9P",
            "approval_code": render_code,
            "role": "primary",
            "file_name": "photo.jpg",
            "content_type": "image/jpeg",
            "file_size": 1024,
        },
    )
    assert signed.status_code == 200, signed.text
    key = signed.json()["storage_key"]
    notify = client.post(
        "/api/3d/orders/notify",
        json={
            "order_code": "MINAMI-3D-K7QX4M9P",
            "job_id": "job-1",
            "primary_storage_key": key,
            "contact_channel": "facebook",
            "contact_value": "khach-a",
        },
    )
    assert notify.status_code == 200 and notify.json()["status"] == "recorded"
    # Re-sending the same order updates it instead of duplicating.
    client.post(
        "/api/3d/orders/notify",
        json={
            "order_code": "MINAMI-3D-K7QX4M9P",
            "job_id": "job-1",
            "primary_storage_key": key,
            "contact_value": "khach-a-2",
        },
    )
    assert client.get("/api/3d/admin/orders").status_code == 401
    assert client.get(
        "/api/3d/admin/orders", headers={"Authorization": "Bearer guest-token"}
    ).status_code == 403
    orders = client.get(
        "/api/3d/admin/orders", headers={"Authorization": "Bearer owner-token"}
    ).json()["orders"]
    assert len(orders) == 1
    assert orders[0]["order_code"] == "MINAMI-3D-K7QX4M9P"
    assert orders[0]["contact_value"] == "khach-a-2"
    assert orders[0]["status"] == "new"

    updated = client.post(
        "/api/3d/admin/orders/MINAMI-3D-K7QX4M9P/status",
        json={"status": "in_progress"},
        headers={"Authorization": "Bearer owner-token"},
    )
    assert updated.status_code == 200, updated.text
    orders = client.get(
        "/api/3d/admin/orders", headers={"Authorization": "Bearer owner-token"}
    ).json()["orders"]
    assert orders[0]["status"] == "in_progress"


class FlakyProvider(MockHumanAdapter):
    """Fails the first submit (like Tripo down), then works."""

    def __init__(self):
        super().__init__()
        self.calls = 0

    async def submit(self, job_input):
        self.calls += 1
        if self.calls == 1:
            raise ProviderUpstreamError("Tripo unavailable")
        return await super().submit(job_input)


def test_render_code_gate():
    from fastapi.testclient import TestClient

    async def verifier(token):
        return "vuhoangongnamjp@gmail.com" if token == "owner-token" else None

    os.environ["MINAMI_3D_GENERATE_RATE_LIMIT"] = "50"
    os.environ["MINAMI_3D_SIGN_RATE_LIMIT"] = "50"
    provider = FlakyProvider()
    app = create_app(
        storage=FakeStorage(), provider=provider, admin_email_verifier=verifier
    )
    client = TestClient(app)
    admin = {"Authorization": "Bearer owner-token"}
    order = "MINAMI-3D-K7QX4M9P"
    key = f"uploads/{order}/primary_x_photo.jpg"
    gen = {"order_code": order, "storage_key": key}

    # No code / wrong code: provider must never be called (no Tripo cost).
    assert client.post("/api/3d/generate", json=gen).status_code == 402
    # (402 while no codes exist yet, 403 once codes are issued.)
    assert client.post(
        "/api/3d/generate", json={**gen, "approval_code": "WRONG-CODE"}
    ).status_code in (402, 403)
    assert provider.calls == 0

    made = client.post(
        "/api/3d/admin/render-codes",
        json={"order_code": order, "note": "khach A"},
        headers=admin,
    ).json()
    code = made["code"]
    assert made["max_uses"] == 1 and made["expires_at"] is None

    # Code bound to another order is rejected before any provider call.
    other = client.post(
        "/api/3d/generate",
        json={
            "order_code": "MINAMI-3D-1234",
            "storage_key": "uploads/MINAMI-3D-1234/primary_x_photo.jpg",
            "approval_code": code,
        },
    )
    assert other.status_code == 403 and provider.calls == 0

    # Provider failure: the single use is NOT consumed.
    failed = client.post("/api/3d/generate", json={**gen, "approval_code": code})
    assert failed.status_code == 502, failed.text
    ok = client.post("/api/3d/generate", json={**gen, "approval_code": code})
    assert ok.status_code == 200, ok.text
    # Used code is locked forever, for generate and for upload signing.
    again = client.post("/api/3d/generate", json={**gen, "approval_code": code})
    assert again.status_code == 403
    sign = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": order,
            "approval_code": code,
            "role": "primary",
            "file_name": "photo.jpg",
            "content_type": "image/jpeg",
            "file_size": 1024,
        },
    )
    assert sign.status_code == 403

    # Admin list shows status/log without the raw code; revoke blocks use.
    codes = client.get("/api/3d/admin/render-codes", headers=admin).json()["render_codes"]
    assert codes[0]["status"] == "used" and codes[0]["uses"] == 1
    assert code not in str(codes)
    assert len(codes[0]["render_log"]) == 2  # failed + submitted
    made2 = client.post(
        "/api/3d/admin/render-codes", json={}, headers=admin
    ).json()
    listing = client.get("/api/3d/admin/render-codes", headers=admin).json()["render_codes"]
    fresh_id = next(c["id"] for c in listing if c["status"] == "unused")
    revoked = client.post(
        f"/api/3d/admin/render-codes/{fresh_id}/revoke", headers=admin
    )
    assert revoked.status_code == 200, revoked.text
    blocked = client.post(
        "/api/3d/generate", json={**gen, "approval_code": made2["code"]}
    )
    assert blocked.status_code == 403


if __name__ == "__main__":
    test_tripo_v3_payload_single_photo()
    test_storage_validation()
    test_cors_origins()
    test_api_flow_with_mocks()
    test_admin_render_code_single_use_persistent()
    test_owner_admin_and_order_registry()
    test_render_code_gate()
    print("backend tests passed")
