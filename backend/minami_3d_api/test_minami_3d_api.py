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

    signed = client.post(
        "/api/3d/uploads/sign",
        json={
            "order_code": "MINAMI-3D-1234",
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
    assert notify.status_code == 503  # no webhook/telegram configured in test env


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
            "role": "primary",
            "file_name": "wedding.jpg",
            "content_type": "image/jpeg",
            "file_size": 1024,
        },
    )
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


if __name__ == "__main__":
    test_tripo_v3_payload_single_photo()
    test_storage_validation()
    test_cors_origins()
    test_api_flow_with_mocks()
    test_admin_render_code_single_use_persistent()
    print("backend tests passed")
