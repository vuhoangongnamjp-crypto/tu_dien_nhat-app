# MINAMI 3D Studio — backend contract and deployment

The Flutter client adds the `/3d-studio` route (the legacy `/studio-3d` route remains). The client does not contain provider credentials and does not implement a generation provider itself. A separately deployed backend/proxy is required before generation and Telegram notifications can work.

## Client build configuration

Public, non-secret build-time variable:

- `MINAMI_3D_API_BASE_URL`: HTTPS origin of the backend, for example `https://api.example.com`. If omitted, the client calls same-origin `/api/...`; this only works when the web host reverse-proxies that path. GitHub Pages is static and cannot implement the API.

Example:

```sh
flutter build web --release --base-href "/" \
  --dart-define=MINAMI_3D_API_BASE_URL=https://api.example.com
```

For a subpath deployment, set the GitHub Actions repository variable `MINAMI_WEB_BASE_HREF` to `/your-subpath/`; the deployment workflow uses it for `flutter build web --base-href` and substitutes the same value into the generated `404.html` SPA fallback. The default is `/`. The API base URL remains the backend origin and is independent of Flutter asset paths. Do not replace the source `<base href="$FLUTTER_BASE_HREF">` placeholders manually. The model-viewer script is referenced relative to that base in both `web/index.html` and `web/404.html`.

## API contract

All endpoints must use HTTPS and return JSON.

### POST /api/3d/generate

Accept either multipart form data with one `image` file (the current client sends this) plus `order_code`, `file_name`, and `content_type`, OR JSON containing an already-uploaded `storage_key` plus `order_code`. Supported source formats: JPG/JPEG, PNG, WEBP, TIFF. 100 MB is a client-side soft guidance threshold, not a hard rejection; enforce a configurable server-side safety limit and return HTTP 413 with a useful message if exceeded.

Response:

```json
{ "job_id": "provider-job-id", "status": "queued" }
```

The backend must validate file signatures (not only extensions), authenticate/authorize the request, apply rate limits, store uploads privately, and enqueue the generation job.

### GET /api/3d/jobs/{job_id}

Queued/running response:

```json
{ "job_id": "provider-job-id", "status": "processing", "progress": 42, "message": "Đang dựng mô hình" }
```

Completed response:

```json
{
  "job_id": "provider-job-id",
  "status": "completed",
  "progress": 100,
  "glb_url": "https://signed-or-cors-enabled-host/model.glb",
  "preview_url": "https://signed-or-cors-enabled-host/model.glb",
  "obj_url": "https://signed-or-cors-enabled-host/model.obj"
}
```

Failure response should use `status: "failed"` and a safe user-facing `message`. File URLs must be short-lived signed URLs or otherwise access-controlled; do not expose a private bucket. GLB/OBJ download responses should set `Content-Disposition: attachment; filename="minami-model.glb"` (and the matching `.obj` name) so the shop's download buttons save the original file instead of relying on browser inline display.

### POST /api/3d/orders/notify

JSON request:

```json
{
  "order_code": "MINAMI-3D-1234561234",
  "job_id": "provider-job-id",
  "glb_url": "https://...",
  "obj_url": "https://...",
  "message": "Yêu cầu MINAMI 3D cần được chủ shop kiểm tra."
}
```

The backend should verify the job/order association, then send the notification to the configured Telegram chat or webhook. Return 2xx only after the notification is accepted; never send the Telegram bot token to the browser.

## Backend-only environment variables

Set these in the backend host's secret manager, never in Flutter `--dart-define`, GitHub Pages, or browser JavaScript:

- `MINAMI_3D_PROVIDER_BASE_URL`: server-side API origin for the chosen image-to-3D provider.
- `MINAMI_3D_PROVIDER_API_KEY`: secret key for the chosen image-to-3D provider.
- `MINAMI_3D_WEBHOOK_SECRET`: secret used to authenticate internal notification/webhook calls.
- `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID`: only if Telegram is the notification target.
- If using Supabase Storage: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY` (server only), and a private bucket name such as `MINAMI_3D_BUCKET`.
- If using Cloudflare R2: `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET`, and optionally `R2_PUBLIC_BASE_URL` if deliberately serving public assets. Prefer private objects and signed URLs.

The actual provider/model endpoint and storage policy must be selected and configured by the backend operator. No provider key or Telegram token is required by the Flutter app.

## CORS and storage

- Backend API CORS: allow only the production MINAMI origin (currently `https://tudien.nhatnguminami.online`) and explicit development origins. Allow `POST, GET, OPTIONS`; allow request headers `Content-Type, Authorization` as needed; expose only required response headers. Do not use wildcard origins with credentials.
- Supabase Storage: keep the bucket private. Generate short-lived signed download URLs on the server. Configure bucket/storage policies so each job can access only its own upload/output. The service-role key stays server-side. If the browser uploads directly to Supabase, configure Storage CORS for the exact MINAMI origin and required methods/headers; the current implementation uploads to the API proxy instead.
- Cloudflare R2: configure the bucket CORS AllowedOrigins to the exact MINAMI origin(s), AllowedMethods `GET, HEAD, PUT` only if direct browser upload is enabled, and AllowedHeaders for the headers actually sent (for example `Content-Type`). Expose `ETag` only if the upload flow needs it. The current proxy-upload flow does not require browser PUT to R2. Serve model files with correct GLB MIME type and `Access-Control-Allow-Origin` for the MINAMI site so the 3D viewer can fetch them.
- Never make user uploads or generated customer models publicly listable. Set retention/deletion policy for source photos and generated files.

## Route, base href, and fallback safeguards

- Existing `<base href="$FLUTTER_BASE_HREF">` placeholders are intentionally unchanged.
- Existing `flutter_bootstrap.js` loading is retained.
- Android allows cleartext only for the local WebView bridge hosts (`localhost` and `127.0.0.1`); remote API and model URLs must use HTTPS.
- iOS embedded-view support is enabled for the model viewer.
- The model-viewer package script is added to both the normal entry page and the existing 404/SPA fallback.
- `/studio-3d` remains as a backward-compatible alias; `/3d-studio` is the new route.
- Verify the final built `index.html` and `404.html` for root and subpath builds. Static GitHub Pages does not host API routes; configure `MINAMI_3D_API_BASE_URL` to a separate HTTPS backend or a reverse proxy.

## Current implementation boundary

The Flutter route, upload UI, job polling, 360-degree GLB preview, GLB/OBJ download links, and order-notification request are implemented in the app. The backend endpoints, generation provider, storage bucket, Telegram webhook, CORS policy, and production secrets are external deployment prerequisites; they are not created by a Flutter/GitHub Pages build.
