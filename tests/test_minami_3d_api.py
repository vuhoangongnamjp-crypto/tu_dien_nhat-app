import datetime as dt
import os
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from backend.minami_3d_api.app import (  # noqa: E402
    NotifyOrderRequest,
    format_order_message,
    parse_allowed_origins,
)
from backend.minami_3d_api.providers import (  # noqa: E402
    CustomHumanGpuAdapter,
    GenerationJobInput,
    MockHumanAdapter,
    TripoHumanAdapter,
)
from backend.minami_3d_api.storage import (  # noqa: E402
    build_storage_key,
    presign_r2_url,
    sanitize_filename,
    validate_content_type,
    validate_order_code,
    validate_storage_key,
)


class TestStorageHelpers(unittest.TestCase):
    def test_sanitize_filename_and_storage_key(self):
        self.assertEqual(sanitize_filename("My Portrait!.JPG"), "My_Portrait.jpg")
        key = build_storage_key("MINAMI-3D-1234", "primary", "face front.png")
        self.assertTrue(key.startswith("uploads/MINAMI-3D-1234/primary_"))
        self.assertTrue(key.endswith("_face_front.png"))
        self.assertEqual(validate_storage_key(key), key)

    def test_rejects_traversal_and_invalid_inputs(self):
        with self.assertRaises(ValueError):
            validate_order_code("BAD-CODE")
        with self.assertRaises(ValueError):
            validate_content_type("application/pdf")
        with self.assertRaises(ValueError):
            validate_storage_key("../secret.png")
        with self.assertRaises(ValueError):
            validate_storage_key("uploads/MINAMI-3D-1234/file.exe")
        with self.assertRaises(ValueError):
            sanitize_filename("script.sh")

    def test_presign_r2_url_contains_sigv4_params_and_attachment(self):
        fixed_now = dt.datetime(2026, 12, 30, 1, 0, 0, tzinfo=dt.timezone.utc)
        url = presign_r2_url(
            method="GET",
            account_id="acct123",
            bucket="minami-3d-private",
            object_key="outputs/job1/model.glb",
            access_key_id="AKTEST",
            secret_access_key="SKTEST",
            expires_in=600,
            extra_query={
                "response-content-disposition": 'attachment; filename="minami-model.glb"'
            },
            now=fixed_now,
        )
        self.assertIn("https://acct123.r2.cloudflarestorage.com/minami-3d-private/outputs/job1/model.glb?", url)
        self.assertIn("X-Amz-Algorithm=AWS4-HMAC-SHA256", url)
        self.assertIn("X-Amz-Expires=600", url)
        self.assertIn("X-Amz-Signature=", url)
        self.assertIn("response-content-disposition=", url)


class TestProviderAdapters(unittest.IsolatedAsyncioTestCase):
    def test_tripo_single_and_multiview_payloads(self):
        adapter = TripoHumanAdapter(api_key="test-key", model_version="v3.1-20260211")
        single = adapter.build_task_payload(
            GenerationJobInput(
                order_code="MINAMI-3D-1234",
                primary_image_url="https://example.com/front.jpg",
                primary_storage_key="uploads/MINAMI-3D-1234/primary_a_front.jpg",
                height_cm=15,
                style="photorealistic_human",
            )
        )
        # Tripo v3 image-to-model accepts the image URL directly as
        # "input" and the model identifier as "model". The adapter's
        # default texture quality is "standard" unless configured otherwise.
        self.assertEqual(single["input"], "https://example.com/front.jpg")
        self.assertEqual(single["model"], "v3.1-20260211")
        self.assertTrue(single["texture"])
        self.assertTrue(single["pbr"])
        self.assertTrue(single["export_uv"])
        self.assertEqual(single["texture_quality"], "standard")

        multi = adapter.build_task_payload(
            GenerationJobInput(
                order_code="MINAMI-3D-1234",
                primary_image_url="https://example.com/front.jpg",
                primary_storage_key="uploads/MINAMI-3D-1234/primary_a_front.jpg",
                secondary_image_url="https://example.com/back.jpg",
                secondary_storage_key="uploads/MINAMI-3D-1234/secondary_b_back.jpg",
                secondary_angle="back",
                height_cm=20,
                style="photorealistic_human",
            )
        )
        # The current Tripo v3 adapter intentionally uses the primary
        # image only; secondary-angle uploads remain stored but are not sent
        # to this single-image endpoint.
        self.assertEqual(multi["input"], "https://example.com/front.jpg")
        self.assertEqual(multi["model"], "v3.1-20260211")
        self.assertNotIn("files", multi)

    def test_custom_human_gpu_payload(self):
        adapter = CustomHumanGpuAdapter(api_key="k", base_url="https://gpu.example.com")
        payload = adapter.build_payload(
            GenerationJobInput(
                order_code="MINAMI-3D-9999",
                primary_image_url="https://example.com/p.jpg",
                primary_storage_key="uploads/MINAMI-3D-9999/primary_p.jpg",
                secondary_image_url="https://example.com/s.jpg",
                secondary_storage_key="uploads/MINAMI-3D-9999/secondary_s.jpg",
                secondary_angle="side_45",
                height_cm=12,
                style="photorealistic_human",
                notes="giu ao khoac",
            )
        )
        self.assertEqual(payload["mode"], "photorealistic_human")
        self.assertEqual(payload["export_formats"], ["glb", "obj"])
        self.assertEqual(payload["texture_resolution"], 2048)
        self.assertEqual(payload["secondary_angle"], "side_45")

    async def test_mock_adapter_flow(self):
        adapter = MockHumanAdapter()
        created = await adapter.submit(
            GenerationJobInput(
                order_code="MINAMI-3D-2000",
                primary_image_url="https://example.com/p.jpg",
                primary_storage_key="uploads/MINAMI-3D-2000/primary_p.jpg",
            )
        )
        self.assertEqual(created.status, "queued")
        done = await adapter.poll(created.job_id)
        self.assertEqual(done.status, "completed")
        self.assertTrue(done.glb_url.endswith(".glb"))
        self.assertTrue(done.obj_url.endswith(".obj"))


class TestAppHelpers(unittest.TestCase):
    def test_allowed_origins_parsing_defaults_to_minami(self):
        with patch.dict(os.environ, {}, clear=True):
            self.assertEqual(
                parse_allowed_origins(),
                ["https://tudien.nhatnguminami.online"],
            )
        self.assertEqual(
            parse_allowed_origins("https://a.example.com/, https://b.example.com"),
            ["https://a.example.com", "https://b.example.com"],
        )

    def test_order_message_includes_code_and_storage_keys(self):
        msg = format_order_message(
            NotifyOrderRequest(
                order_code="MINAMI-3D-4821",
                job_id="job-1",
                primary_storage_key="uploads/MINAMI-3D-4821/primary_a.jpg",
                secondary_storage_key="uploads/MINAMI-3D-4821/secondary_b.jpg",
                secondary_angle="side_45",
                height_cm=15,
                style="photorealistic_human",
                contact_channel="zalo",
                contact_value="090-1234-5678",
                glb_url="https://cdn.example.com/model.glb",
                obj_url="https://cdn.example.com/model.obj",
            )
        )
        self.assertIn("MINAMI-3D-4821", msg)
        self.assertIn("uploads/MINAMI-3D-4821/primary_a.jpg", msg)
        self.assertIn("uploads/MINAMI-3D-4821/secondary_b.jpg", msg)
        self.assertIn("side_45", msg)
        self.assertIn("15cm", msg)


if __name__ == "__main__":
    unittest.main()
