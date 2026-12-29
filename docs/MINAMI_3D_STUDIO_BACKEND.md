# MINAMI 3D Studio — backend contract, CORS, and deployment

The Flutter client serves `/3d-studio` (the legacy `/studio-3d` alias remains). The client **never** embeds provider API keys, storage secrets, or Telegram bot tokens, and **never** sends base64 images through the API server.

A reference FastAPI backend adapter is provided at [backend/minami_3d_api/](../backend/minami_3d_api/) with its env template at [backend/minami_3d_api/.env.example](../backend/minami_3d_api/.env.example).

## Client build configuration

Public, non-secret build-time variable:

- `MINAMI_3D_API_BASE_URL`: HTTPS origin of the backend proxy (e.g. `https://api.example.com`). If omitted, the client calls same-origin `/api/...`; this only works behind a reverse proxy. Static GitHub Pages cannot host API routes.

Example build:

```sh
flutter build web --release --base-href "/" \
  --dart-define=MINAMI_3D_API_BASE_URL=https://api.example.com
```

Keep `<base href="$FLUTTER_BASE_HREF">` untouched in `web/index.html` and `web/404.html`. For subpath deploys, set GitHub Actions variable `MINAMI_WEB_BASE_HREF` (default `/`); the workflow passes it to `flutter build web --base-href` and replaces `$FLUTTER_BASE_HREF` in `build/web/404.html`.

## End-to-end direct upload & generation contract

```
Browser/App
  1. POST /api/3d/uploads/sign  ──►  Backend returns { storage_key, upload_url, method: "PUT", headers }
  2. PUT  upload_url (binary)   ──►  Supabase Storage / Cloudflare R2 (progress bar 0–100%, no base64)
  3. POST /api/3d/generate      ──►  Backend signs GET URLs for storage_key(s) & calls Human 3D provider
  4. GET  /api/3d/jobs/{job_id} ──►  Polls until completed with .glb (and optional .obj) URLs
  5. POST /api/3d/orders/notify ──►  Sends MINAMI-3D-XXXX + storage_key(s) to Telegram / webhook
```

### 1. POST /api/3d/uploads/sign

Request JSON:

```json
{
  "order_code": "MINAMI-3D-1234",
  "role": "primary",
  "file_name": "portrait.jpg",
  "content_type": "image/jpeg",
  "file_size": 4194304,
  "angle": "side_45"
}
```

- Supported formats: `jpg`, `jpeg`, `png`, `webp`, `tif`, `tiff`.
- 100 MB is a client-side soft threshold with warning; server enforces `MINAMI_3D_MAX_UPLOAD_BYTES` (default 120 MB) and returns HTTP `413` if exceeded.
- Response JSON:

```json
{
  "storage_key": "uploads/MINAMI-3D-1234/primary_abc123def456_portrait.jpg",
  "upload_url": "https://<signed-or-presigned-put-url>",
  "method": "PUT",
  "headers": { "Content-Type": "image/jpeg" },
  "expires_in": 900
}
```

### 2. POST /api/3d/generate

Request JSON (no raw bytes, no base64):

```json
{
  "order_code": "MINAMI-3D-1234",
  "storage_key": "uploads/MINAMI-3D-1234/primary_abc123def456_portrait.jpg",
  "primary_storage_key": "uploads/MINAMI-3D-1234/primary_abc123def456_portrait.jpg",
  "secondary_storage_key": "uploads/MINAMI-3D-1234/secondary_987654fedcba_side.jpg",
  "secondary_angle": "side_45",
  "height_cm": 15,
  "style": "photorealistic_human",
  "notes": "Giữ dáng tóc sau gáy",
  "contact_channel": "zalo",
  "contact_value": "090-1234-5678"
}
```

Response JSON:

```json
{
  "job_id": "provider-job-id",
  "status": "queued",
  "progress": 10,
  "order_code": "MINAMI-3D-1234",
  "primary_storage_key": "uploads/MINAMI-3D-1234/primary_abc123def456_portrait.jpg"
}
```

### 3. GET /api/3d/jobs/{job_id}

Completed response:

```json
{
  "job_id": "provider-job-id",
  "status": "completed",
  "progress": 100,
  "glb_url": "https://signed-host/model.glb",
  "preview_url": "https://signed-host/model.glb",
  "obj_url": "https://signed-host/model.obj",
  "primary_storage_key": "uploads/MINAMI-3D-1234/primary_...",
  "secondary_storage_key": "uploads/MINAMI-3D-1234/secondary_..."
}
```

GLB/OBJ download responses should include `Content-Disposition: attachment; filename="minami-model.glb"` (and `.obj`) so the shop owner downloads original files directly. The reference `StorageBackend.sign_download(..., attachment_filename=...)` helper sets this automatically for both R2 and Supabase.

### 4. POST /api/3d/orders/notify

Request JSON:

```json
{
  "order_code": "MINAMI-3D-1234",
  "job_id": "provider-job-id",
  "storage_key": "uploads/MINAMI-3D-1234/primary_...",
  "primary_storage_key": "uploads/MINAMI-3D-1234/primary_...",
  "secondary_storage_key": "uploads/MINAMI-3D-1234/secondary_...",
  "secondary_angle": "side_45",
  "height_cm": 15,
  "style": "photorealistic_human",
  "notes": "Giữ dáng tóc sau gáy",
  "contact_channel": "zalo",
  "contact_value": "090-1234-5678",
  "glb_url": "https://...",
  "obj_url": "https://...",
  "message": "Yêu cầu MINAMI 3D cần được chủ shop kiểm tra trước khi in resin."
}
```

## Human/Portrait 3D provider adapters

Configured via `MINAMI_3D_PROVIDER`:

- `tripo` (default): Uses Tripo3D OpenAPI v2 (`v3.1-20260211`) tuned for photorealistic fidelity with `texture: true`, `pbr: true`, `export_uv: true`, and `detailed` quality for `photorealistic_human`. Automatically switches to `multiview_to_model` when a secondary `side_45` or `back` photo is supplied.
- `custom_human_gpu`: Forwards `{ order_code, mode, primary_image_url, secondary_image_url, secondary_angle, height_cm, export_formats: ["glb", "obj"], texture_resolution }` to your dedicated GPU human/portrait 3D service (`POST /v1/human-3d/jobs`, `GET /v1/human-3d/jobs/{job_id}`).
- `mock`: Explicit offline mock adapter for automated tests / staging UI smoke tests only.

## Required backend environment variables

Copy [backend/minami_3d_api/.env.example](../backend/minami_3d_api/.env.example) to `.env` or set in your secret manager (never in Flutter `--dart-define`):

| Variable | Purpose |
| --- | --- |
| `MINAMI_3D_ALLOWED_ORIGINS` | Comma-separated exact origins, e.g. `https://tudien.nhatnguminami.online,http://localhost:8080` |
| `MINAMI_3D_MAX_UPLOAD_BYTES` | Server safety limit (default `125829120` = 120 MB) |
| `MINAMI_3D_SIGNED_URL_TTL_SECONDS` | TTL for signed upload/download URLs (default `900`) |
| `MINAMI_3D_STORAGE_BACKEND` | `r2` or `supabase` |
| `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET` | Required when `MINAMI_3D_STORAGE_BACKEND=r2` |
| `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `MINAMI_3D_BUCKET` | Required when `MINAMI_3D_STORAGE_BACKEND=supabase` |
| `MINAMI_3D_PROVIDER` | `tripo`, `custom_human_gpu`, or `mock` |
| `MINAMI_3D_PROVIDER_BASE_URL` | Upstream Tripo or GPU API base URL |
| `MINAMI_3D_PROVIDER_API_KEY` | Secret key for upstream 3D provider |
| `TRIPO_MODEL_VERSION` | Optional override (default `v3.1-20260211`) |
| `MINAMI_3D_WEBHOOK_URL` | Optional order webhook URL (receives `X-Minami-Signature` HMAC-SHA256 if secret set) |
| `MINAMI_3D_WEBHOOK_SECRET` | Optional HMAC signing secret for webhook |
| `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` | Optional Telegram Bot notification target |

## CORS configuration

### Backend API CORS

Allow only exact production/dev origins (`MINAMI_3D_ALLOWED_ORIGINS`), methods `GET, POST, OPTIONS`, headers `Content-Type, Authorization`. Do not combine wildcard `*` with credentials.

### Cloudflare R2 bucket CORS (required for direct browser PUT)

Apply this CORS policy to your private R2 bucket (replace dev origin as needed):

```json
[
  {
    "AllowedOrigins": [
      "https://tudien.nhatnguminami.online",
      "http://localhost:8080"
    ],
    "AllowedMethods": ["GET", "HEAD", "PUT"],
    "AllowedHeaders": ["Content-Type"],
    "ExposeHeaders": ["ETag"],
    "MaxAgeSeconds": 3600
  }
]
```

### Supabase Storage CORS & policy

- Keep the bucket (`MINAMI_3D_BUCKET`) **private**; never make customer photos or generated models publicly listable.
- Keep `SUPABASE_SERVICE_ROLE_KEY` strictly on the backend.
- Allow direct browser `PUT` from `https://tudien.nhatnguminami.online` with header `Content-Type` and `x-upsert` (Supabase signed upload URLs handle scoped authorization).
- Configure lifecycle/retention deletion for uploaded customer photos and finished `.glb`/`.obj` outputs.

## Route, base href, and fallback safeguards

- `<base href="$FLUTTER_BASE_HREF">` remains intact in both `web/index.html` and `web/404.html`.
- `assets/packages/model_viewer_plus/assets/model-viewer.min.js` is loaded in both entry pages.
- `/studio-3d` stays as a backward-compatible alias; `/3d-studio` is the primary route.
- Verify both root (`/`) and subpath (`/minami/`) builds produce valid `index.html`, `404.html`, and model-viewer assets.
