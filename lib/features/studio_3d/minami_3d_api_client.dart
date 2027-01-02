import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'minami_3d_models.dart';
import 'presigned_put_uploader.dart';

typedef DirectUploadFn = Future<void> Function({
  required Uri uploadUrl,
  required Uint8List bytes,
  required String method,
  required Map<String, String> headers,
  UploadProgressCallback? onProgress,
  Duration timeout,
});

/// Client talking to the MINAMI 3D proxy API.
/// Public non-secret build-time variable:
///   --dart-define=MINAMI_3D_API_BASE_URL=https://your-api.example.com
/// Never put provider keys, Telegram tokens, or storage secrets in this client.
class Minami3DApiClient {
  Minami3DApiClient({
    String? apiBaseUrl,
    http.Client? httpClient,
    DirectUploadFn? directUploader,
  })  : _configuredBaseUrl =
            apiBaseUrl ?? const String.fromEnvironment(
              'MINAMI_3D_API_BASE_URL',
              defaultValue: 'https://minami-3d-api.onrender.com',
            ),
        _http = httpClient ?? http.Client(),
        _directUploader = directUploader ?? uploadBytesWithPut;

  final String _configuredBaseUrl;
  final http.Client _http;
  final DirectUploadFn _directUploader;

  Uri? get baseUri {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) {
      return Uri.tryParse(
        configured.endsWith('/')
            ? configured.substring(0, configured.length - 1)
            : configured,
      );
    }
    return Uri.tryParse('https://minami-3d-api.onrender.com');
  }

  Uri endpoint(String path) {
    final base = baseUri;
    if (base == null) {
      throw const FormatException('MINAMI 3D API URL chưa hợp lệ.');
    }
    return base.resolve(path.startsWith('/') ? path.substring(1) : path);
  }

  /// Requests a short-lived signed/presigned PUT URL for Supabase Storage or Cloudflare R2.
  Future<Minami3DSignedUpload> signUpload({
    required String orderCode,
    required String approvalCode,
    required String role,
    required String fileName,
    required String contentType,
    required int fileSize,
    Minami3DSecondaryAngle? angle,
  }) async {
    final response = await _http
        .post(
          endpoint('/api/3d/uploads/sign'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'order_code': orderCode,
            'approval_code': approvalCode.trim(),
            'role': role,
            'file_name': fileName,
            'content_type': contentType,
            'file_size': fileSize,
            if (angle != null) 'angle': angle.apiValue,
          }),
        )
        .timeout(const Duration(seconds: 30));
    _ensureOk(response, 'Không lấy được link upload trực tiếp');
    return Minami3DSignedUpload.fromJson(_decodeObject(response));
  }

  /// Uploads raw binary bytes directly to the storage signed URL (no base64 via server).
  Future<void> uploadToSignedUrl({
    required Minami3DSignedUpload upload,
    required Uint8List bytes,
    required String contentType,
    UploadProgressCallback? onProgress,
    Duration timeout = const Duration(minutes: 5),
  }) {
    final headers = <String, String>{
      'Content-Type': contentType,
      ...upload.headers,
    };
    return _directUploader(
      uploadUrl: upload.uploadUrl,
      bytes: bytes,
      method: upload.method,
      headers: headers,
      onProgress: onProgress,
      timeout: timeout,
    );
  }

  /// Convenience helper: sign upload URL + direct PUT with progress -> returns storage_key.
  Future<String> directUploadImage({
    required String orderCode,
    required String approvalCode,
    required String role,
    required String fileName,
    required Uint8List bytes,
    required int fileSize,
    Minami3DSecondaryAngle? angle,
    UploadProgressCallback? onProgress,
  }) async {
    final contentType = mimeTypeFor3DImage(fileName);
    final signed = await signUpload(
      orderCode: orderCode,
      approvalCode: approvalCode,
      role: role,
      fileName: fileName,
      contentType: contentType,
      fileSize: fileSize,
      angle: angle,
    );
    await uploadToSignedUrl(
      upload: signed,
      bytes: bytes,
      contentType: contentType,
      onProgress: onProgress,
    );
    return signed.storageKey;
  }

  /// Starts the AI 3D job using already-uploaded storage_key values.
  Future<Minami3DJobResult> generateModel(Minami3DGenerateRequest request) async {
    final response = await _http
        .post(
          endpoint('/api/3d/generate'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(request.toJson()),
        )
        .timeout(const Duration(seconds: 60));
    _ensureOk(response, 'Máy chủ tạo 3D trả về lỗi');
    return Minami3DJobResult.fromJson(_decodeObject(response));
  }

  /// Admin-only: whether the logged-in MINAMI account may issue render codes.
  /// The server verifies the Supabase token + admin email allowlist;
  /// ordinary customers get is_admin=false and never see the button.
  Future<bool> isRenderCodeAdmin(String accessToken) async {
    try {
      final response = await _http.get(
        endpoint('/api/3d/admin/status'),
        headers: {'Authorization': 'Bearer $accessToken'},
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return false;
      return _decodeObject(response)['is_admin'] == true;
    } catch (_) {
      return false;
    }
  }

  /// Admin-only: create a single-use render code to send a customer.
  Future<String> createRenderCode(String accessToken) async {
    final response = await _http.post(
      endpoint('/api/3d/admin/render-codes'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: '{}',
    ).timeout(const Duration(seconds: 30));
    _ensureOk(response, 'Chưa tạo được mã render');
    final code = _decodeObject(response)['code'];
    if (code is! String || code.isEmpty) {
      throw const FormatException('Máy chủ chưa trả mã render.');
    }
    return code;
  }

  /// Admin-only: customer orders recorded by the backend, newest first.
  Future<List<Map<String, dynamic>>> listAdminOrders(
    String accessToken,
  ) async {
    final response = await _http.get(
      endpoint('/api/3d/admin/orders'),
      headers: {'Authorization': 'Bearer $accessToken'},
    ).timeout(const Duration(seconds: 30));
    _ensureOk(response, 'Chưa đọc được danh sách đơn');
    final orders = _decodeObject(response)['orders'];
    if (orders is! List) return const [];
    return orders
        .whereType<Map>()
        .map((order) => order.map(
              (key, value) => MapEntry(key.toString(), value),
            ))
        .toList(growable: false);
  }

  /// Polls a single job status.
  Future<Minami3DJobResult> getJobStatus(String jobId) async {
    final response = await _http
        .get(endpoint('/api/3d/jobs/${Uri.encodeComponent(jobId)}'))
        .timeout(const Duration(seconds: 30));
    _ensureOk(response, 'Không đọc được trạng thái job');
    return Minami3DJobResult.fromJson(_decodeObject(response), fallbackJobId: jobId);
  }

  /// Sends order code MINAMI-3D-XXXXXXXX + storage_key metadata to webhook / Telegram backend.
  Future<void> notifyOrder(Minami3DOrderNotification notification) async {
    final response = await _http
        .post(
          endpoint('/api/3d/orders/notify'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode(notification.toJson()),
        )
        .timeout(const Duration(seconds: 30));
    _ensureOk(response, 'Webhook trả về lỗi');
  }

  void _ensureOk(http.Response response, String prefix) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    String detail = '';
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['detail'] ?? decoded['message'] ?? decoded['error'];
        if (msg is String && msg.trim().isNotEmpty) {
          detail = ': ${msg.trim()}';
        }
      }
    } catch (_) {
      final text = utf8.decode(response.bodyBytes, allowMalformed: true).trim();
      if (text.isNotEmpty) {
        detail = ': ${text.length > 200 ? text.substring(0, 200) : text}';
      }
    }
    throw Exception('$prefix (HTTP ${response.statusCode})$detail');
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('API response must be a JSON object.');
  }
}
