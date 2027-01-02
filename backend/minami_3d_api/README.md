# MINAMI 3D Studio Backend Proxy (Reference Adapter)

FastAPI proxy separating secrets from the Flutter web/mobile client. Supports:

- Direct browser/app upload via short-lived signed PUT URLs (`POST /api/3d/uploads/sign`) to **Cloudflare R2** or **Supabase Storage** (never sends base64 through this server).
- Human/Portrait 3D generation dispatch (`POST /api/3d/generate`) using `storage_key`s with pluggable adapters (`tripo`, `custom_human_gpu`, or offline `mock`).
- Normalized job polling (`GET /api/3d/jobs/{job_id}`) returning `.glb`/`.obj` URLs with high-resolution color textures.
- Order notification (`POST /api/3d/orders/notify`) recording each customer order (`MINAMI-3D-XXXXXXXX`, legacy 4-digit codes still accepted) in the private bucket for the admin, plus sending `storage_key` to Telegram and/or a signed webhook when configured.
- Admin (shop owner `vuhoangongnamjp@gmail.com` always; extra emails via `MINAMI_3D_ADMIN_EMAILS`): issue single-use render codes (`POST /api/3d/admin/render-codes`), list customer orders (`GET /api/3d/admin/orders`) and update order status (`POST /api/3d/admin/orders/{order_code}/status`). Admin identity is verified server-side from the Supabase login token.

## Quick start

```bash
cd backend/minami_3d_api
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
# Fill in required env vars in .env
uvicorn backend.minami_3d_api.app:app --host 0.0.0.0 --port 8000
```

Run uvicorn from the repository root (`tu_dien_nhat-app`) so Python imports `backend.minami_3d_api.app:app` cleanly.

See [docs/MINAMI_3D_STUDIO_BACKEND.md](../../docs/MINAMI_3D_STUDIO_BACKEND.md) for CORS configuration, storage bucket policies, and the full list of required environment variables.
