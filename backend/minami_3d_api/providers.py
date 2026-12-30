"""Human/Portrait 3D provider adapters for MINAMI 3D Studio.

Referenced pattern from Camera-to-Blender/relay_server.py (Tripo3D v2 OpenAPI),
extended for:
- Photorealistic Human mode (high-res PBR color texture, UV export)
- Optional secondary angle photo (45-degree side or back view)
- Custom self-hosted GPU human/portrait 3D backend (Hunyuan3D, ECON, PIFuHD, etc.)
- Explicit mock mode for offline unit testing / staging UI checks
"""

from __future__ import annotations

import os
from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Dict, Optional

import httpx


@dataclass(frozen=True)
class GenerationJobInput:
    order_code: str
    primary_image_url: str
    primary_storage_key: str
    secondary_image_url: Optional[str] = None
    secondary_storage_key: Optional[str] = None
    secondary_angle: Optional[str] = None
    height_cm: int = 15
    style: str = "photorealistic_human"
    notes: Optional[str] = None


@dataclass(frozen=True)
class NormalizedJobStatus:
    job_id: str
    status: str  # queued | processing | completed | failed
    progress: int
    message: Optional[str] = None
    error: Optional[str] = None
    glb_url: Optional[str] = None
    preview_url: Optional[str] = None
    obj_url: Optional[str] = None

    def to_dict(self) -> Dict[str, object]:
        payload: Dict[str, object] = {
            "job_id": self.job_id,
            "status": self.status,
            "progress": self.progress,
        }
        if self.message:
            payload["message"] = self.message
        if self.error:
            payload["error"] = self.error
        if self.glb_url:
            payload["glb_url"] = self.glb_url
        if self.preview_url:
            payload["preview_url"] = self.preview_url
        if self.obj_url:
            payload["obj_url"] = self.obj_url
        return payload


class Human3DProviderAdapter(ABC):
    @abstractmethod
    async def submit(self, job_input: GenerationJobInput) -> NormalizedJobStatus:
        raise NotImplementedError

    @abstractmethod
    async def poll(self, job_id: str) -> NormalizedJobStatus:
        raise NotImplementedError


class TripoHumanAdapter(Human3DProviderAdapter):
    """Tripo3D OpenAPI v2 adapter tuned for photorealistic human figures.

    Uses model v3.1-20260211 (photorealistic fidelity) with PBR textures & UVs.
    Switches to multiview_to_model when a secondary 45-degree or back photo is supplied.
    """

    def __init__(
        self,
        *,
        api_key: Optional[str] = None,
        base_url: Optional[str] = None,
        model_version: Optional[str] = None,
    ) -> None:
        self.api_key = api_key if api_key is not None else os.getenv("MINAMI_3D_PROVIDER_API_KEY", "")
        self.base_url = (
            base_url
            or os.getenv("MINAMI_3D_PROVIDER_BASE_URL", "https://api.tripo3d.ai/v2/openapi")
        ).rstrip("/")
        self.model_version = model_version or os.getenv("TRIPO_MODEL_VERSION", "v3.1-20260211")

    def build_task_payload(self, job_input: GenerationJobInput) -> Dict[str, object]:
        is_human_photo = job_input.style == "photorealistic_human"
        base_options: Dict[str, object] = {
            "model_version": self.model_version,
            "texture": True,
            "pbr": True,
            "export_uv": True,
            "texture_quality": "detailed" if is_human_photo else "standard",
            "geometry_quality": "detailed" if is_human_photo else "standard",
        }
        if job_input.secondary_image_url:
            files = [{"type": "url", "url": job_input.primary_image_url}]
            if job_input.secondary_angle == "back":
                files.extend(
                    [
                        {},
                        {"type": "url", "url": job_input.secondary_image_url},
                        {},
                    ]
                )
            else:
                files.extend(
                    [
                        {"type": "url", "url": job_input.secondary_image_url},
                        {},
                        {},
                    ]
                )
            return {
                "type": "multiview_to_model",
                "files": files,
                **base_options,
            }
        return {
            "type": "image_to_model",
            "file": {"type": "url", "url": job_input.primary_image_url},
            **base_options,
        }

    async def submit(self, job_input: GenerationJobInput) -> NormalizedJobStatus:
        if not self.api_key:
            raise RuntimeError("MINAMI_3D_PROVIDER_API_KEY is not configured")
        payload = self.build_task_payload(job_input)
        headers = {
            "Authorization": f"Bearer {self.api_key}",
            "Content-Type": "application/json",
        }
        async with httpx.AsyncClient(timeout=60.0) as client:
            resp = await client.post(f"{self.base_url}/task", headers=headers, json=payload)
            resp.raise_for_status()
            data = resp.json()
        if data.get("code") != 0:
            raise RuntimeError(data.get("message") or "Tripo rejected task creation")
        task_id = (data.get("data") or {}).get("task_id")
        if not task_id:
            raise RuntimeError("Tripo response missing task_id")
        return NormalizedJobStatus(
            job_id=task_id,
            status="queued",
            progress=10,
            message="Đã đưa vào hàng đợi AI 3D (chế độ Photorealistic Human).",
        )

    async def poll(self, job_id: str) -> NormalizedJobStatus:
        if not self.api_key:
            raise RuntimeError("MINAMI_3D_PROVIDER_API_KEY is not configured")
        headers = {"Authorization": f"Bearer {self.api_key}"}
        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.get(f"{self.base_url}/task/{job_id}", headers=headers)
            resp.raise_for_status()
            body = resp.json()
        if body.get("code") != 0:
            return NormalizedJobStatus(
                job_id=job_id,
                status="failed",
                progress=0,
                error=body.get("message") or "Tripo task check failed",
            )
        task = body.get("data") or {}
        raw_status = str(task.get("status") or "processing").lower()
        progress = int(task.get("progress") or 0)
        output = task.get("output") or {}

        if raw_status == "success":
            glb_url = output.get("pbr_model") or output.get("model") or output.get("base_model")
            obj_url = output.get("obj_model") or output.get("model_obj")
            return NormalizedJobStatus(
                job_id=job_id,
                status="completed",
                progress=100,
                message="Preview 3D đã hoàn tất.",
                glb_url=glb_url,
                preview_url=glb_url,
                obj_url=obj_url,
            )
        if raw_status in {"failed", "cancelled", "banned", "expired"}:
            return NormalizedJobStatus(
                job_id=job_id,
                status="failed",
                progress=progress,
                error=task.get("message") or f"AI 3D job ended with status: {raw_status}",
            )
        return NormalizedJobStatus(
            job_id=job_id,
            status="processing",
            progress=max(progress, 15),
            message="Đang dựng lưới & texture màu độ phân giải cao…",
        )


class CustomHumanGpuAdapter(Human3DProviderAdapter):
    """Adapter for a dedicated self-hosted GPU Human/Portrait 3D endpoint.

    Expected GPU service contract:
      POST {MINAMI_3D_PROVIDER_BASE_URL}/v1/human-3d/jobs -> { job_id, status }
      GET  {MINAMI_3D_PROVIDER_BASE_URL}/v1/human-3d/jobs/{job_id} -> {
        job_id, status, progress, glb_url, obj_url, preview_url, message
      }
    """

    def __init__(
        self,
        *,
        api_key: Optional[str] = None,
        base_url: Optional[str] = None,
    ) -> None:
        self.api_key = api_key if api_key is not None else os.getenv("MINAMI_3D_PROVIDER_API_KEY", "")
        self.base_url = (base_url or os.getenv("MINAMI_3D_PROVIDER_BASE_URL", "")).rstrip("/")

    def build_payload(self, job_input: GenerationJobInput) -> Dict[str, object]:
        return {
            "order_code": job_input.order_code,
            "mode": "photorealistic_human"
            if job_input.style == "photorealistic_human"
            else "stylized",
            "primary_image_url": job_input.primary_image_url,
            "secondary_image_url": job_input.secondary_image_url,
            "secondary_angle": job_input.secondary_angle,
            "height_cm": job_input.height_cm,
            "export_formats": ["glb", "obj"],
            "texture_resolution": 2048 if job_input.style == "photorealistic_human" else 1024,
            "notes": job_input.notes,
        }

    def _headers(self) -> Dict[str, str]:
        headers = {"Content-Type": "application/json"}
        if self.api_key:
            headers["Authorization"] = f"Bearer {self.api_key}"
        return headers

    async def submit(self, job_input: GenerationJobInput) -> NormalizedJobStatus:
        if not self.base_url:
            raise RuntimeError("MINAMI_3D_PROVIDER_BASE_URL is not configured")
        async with httpx.AsyncClient(timeout=60.0) as client:
            resp = await client.post(
                f"{self.base_url}/v1/human-3d/jobs",
                headers=self._headers(),
                json=self.build_payload(job_input),
            )
            resp.raise_for_status()
            data = resp.json()
        job_id = data.get("job_id") or data.get("id")
        if not job_id:
            raise RuntimeError("GPU service response missing job_id")
        return NormalizedJobStatus(
            job_id=str(job_id),
            status=str(data.get("status") or "queued").lower(),
            progress=int(data.get("progress") or 10),
            message=data.get("message") or "Đã gửi tới cụm GPU dựng figure người thật.",
        )

    async def poll(self, job_id: str) -> NormalizedJobStatus:
        if not self.base_url:
            raise RuntimeError("MINAMI_3D_PROVIDER_BASE_URL is not configured")
        async with httpx.AsyncClient(timeout=30.0) as client:
            resp = await client.get(
                f"{self.base_url}/v1/human-3d/jobs/{job_id}",
                headers=self._headers(),
            )
            resp.raise_for_status()
            data = resp.json()
        glb_url = data.get("glb_url")
        return NormalizedJobStatus(
            job_id=job_id,
            status=str(data.get("status") or "processing").lower(),
            progress=int(data.get("progress") or 0),
            message=data.get("message"),
            error=data.get("error"),
            glb_url=glb_url,
            preview_url=data.get("preview_url") or glb_url,
            obj_url=data.get("obj_url"),
        )


class MockHumanAdapter(Human3DProviderAdapter):
    """Explicit offline adapter for local development & automated tests only."""

    def __init__(self, sample_glb_url: Optional[str] = None, sample_obj_url: Optional[str] = None):
        self.sample_glb_url = sample_glb_url or os.getenv(
            "MOCK_GLB_URL",
            "https://example.com/mock/minami-figure.glb",
        )
        self.sample_obj_url = sample_obj_url or os.getenv(
            "MOCK_OBJ_URL",
            "https://example.com/mock/minami-figure.obj",
        )

    async def submit(self, job_input: GenerationJobInput) -> NormalizedJobStatus:
        return NormalizedJobStatus(
            job_id=f"mock-{job_input.order_code.lower()}",
            status="queued",
            progress=20,
            message="[MOCK] Đã tạo job kiểm thử.",
        )

    async def poll(self, job_id: str) -> NormalizedJobStatus:
        return NormalizedJobStatus(
            job_id=job_id,
            status="completed",
            progress=100,
            message="[MOCK] Hoàn tất bản preview kiểm thử.",
            glb_url=self.sample_glb_url,
            preview_url=self.sample_glb_url,
            obj_url=self.sample_obj_url,
        )


def create_provider_adapter(provider_name: Optional[str] = None) -> Human3DProviderAdapter:
    name = (provider_name or os.getenv("MINAMI_3D_PROVIDER", "tripo")).strip().lower()
    if name == "tripo":
        return TripoHumanAdapter()
    if name == "custom_human_gpu":
        return CustomHumanGpuAdapter()
    if name == "mock":
        return MockHumanAdapter()
    raise RuntimeError(f"Unsupported MINAMI_3D_PROVIDER: {name}")
