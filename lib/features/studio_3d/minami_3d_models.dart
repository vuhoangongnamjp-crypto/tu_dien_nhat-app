import 'dart:math';

/// Tripo image-to-3D input limit (20 MB).
const int minami3DSoftLimitBytes = 20 * 1024 * 1024;

/// Allowed source image extensions for MINAMI 3D Studio.
const List<String> minami3DAllowedExtensions = [
  'jpg',
  'jpeg',
  'png',
  'webp',
];

enum Minami3DHeight {
  cm12(12, '12cm'),
  cm15(15, '15cm'),
  cm20(20, '20cm');

  const Minami3DHeight(this.valueCm, this.label);
  final int valueCm;
  final String label;
}

enum Minami3DStyle {
  photorealisticHuman('photorealistic_human', 'Giống người thật'),
  stylized('stylized', 'Stylized');

  const Minami3DStyle(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum Minami3DSecondaryAngle {
  side45('side_45', 'Nghiêng 45°'),
  back('back', 'Sau lưng');

  const Minami3DSecondaryAngle(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum Minami3DContactChannel {
  zalo('zalo', 'Zalo', 'Số điện thoại hoặc link Zalo'),
  line('line', 'LINE', 'LINE ID hoặc link kết bạn'),
  facebook('facebook', 'Facebook', 'Link trang cá nhân / Messenger'),
  phone('phone', 'Điện thoại', 'Ví dụ: 090-1234-5678'),
  email('email', 'Email', 'Ví dụ: ban@example.com');

  const Minami3DContactChannel(this.apiValue, this.label, this.hint);
  final String apiValue;
  final String label;
  final String hint;
}

class Minami3DSignedUpload {
  const Minami3DSignedUpload({
    required this.storageKey,
    required this.uploadUrl,
    this.method = 'PUT',
    this.headers = const {},
    this.expiresIn,
  });

  final String storageKey;
  final Uri uploadUrl;
  final String method;
  final Map<String, String> headers;
  final int? expiresIn;

  factory Minami3DSignedUpload.fromJson(Map<String, dynamic> json) {
    final storageKey = _firstString(json, const ['storage_key', 'storageKey', 'key']);
    final rawUrl = _firstString(json, const ['upload_url', 'uploadUrl', 'signed_url', 'signedUrl', 'url']);
    if (storageKey == null || rawUrl == null) {
      throw const FormatException('Phản hồi ký upload thiếu storage_key hoặc upload_url.');
    }
    final method = (_firstString(json, const ['method']) ?? 'PUT').toUpperCase();
    final rawHeaders = json['headers'];
    final headers = <String, String>{};
    if (rawHeaders is Map) {
      rawHeaders.forEach((key, value) {
        if (key is String && value != null) {
          headers[key] = value.toString();
        }
      });
    }
    final expires = json['expires_in'] ?? json['expiresIn'];
    return Minami3DSignedUpload(
      storageKey: storageKey,
      uploadUrl: validateSafeHttpUri(rawUrl),
      method: method,
      headers: headers,
      expiresIn: expires is num ? expires.toInt() : null,
    );
  }
}

class Minami3DJobResult {
  const Minami3DJobResult({
    required this.jobId,
    required this.status,
    this.progress,
    this.message,
    this.error,
    this.glbUrl,
    this.previewUrl,
    this.objUrl,
    this.primaryStorageKey,
    this.secondaryStorageKey,
  });

  final String jobId;
  final String status;
  final double? progress;
  final String? message;
  final String? error;
  final String? glbUrl;
  final String? previewUrl;
  final String? objUrl;
  final String? primaryStorageKey;
  final String? secondaryStorageKey;

  bool get isCompleted =>
      status == 'completed' ||
      status == 'complete' ||
      status == 'succeeded' ||
      status == 'success';

  bool get isFailed =>
      status == 'failed' || status == 'error' || status == 'cancelled';

  factory Minami3DJobResult.fromJson(
    Map<String, dynamic> json, {
    String? fallbackJobId,
  }) {
    final jobId = _firstString(json, const ['job_id', 'jobId', 'id']) ?? fallbackJobId;
    if (jobId == null) {
      throw const FormatException('API chưa trả về job_id.');
    }
    final rawStatus = (_firstString(json, const ['status', 'state']) ?? 'processing').toLowerCase();
    final rawGlb = _firstString(json, const ['glb_url', 'glbUrl', 'model_url', 'modelUrl']);
    final rawPreview = _firstString(json, const ['preview_url', 'previewUrl']) ?? rawGlb;
    final rawObj = _firstString(json, const ['obj_url', 'objUrl']);
    final rawProgress = json['progress'];
    double? progress;
    if (rawProgress is num) {
      progress = (rawProgress / (rawProgress > 1 ? 100 : 1)).clamp(0, 1).toDouble();
    }
    return Minami3DJobResult(
      jobId: jobId,
      status: rawStatus,
      progress: progress,
      message: _firstString(json, const ['message']),
      error: _firstString(json, const ['error', 'detail']),
      glbUrl: rawGlb == null ? null : validateSafeHttpUri(rawGlb).toString(),
      previewUrl: rawPreview == null ? null : validateSafeHttpUri(rawPreview).toString(),
      objUrl: rawObj == null ? null : validateSafeHttpUri(rawObj).toString(),
      primaryStorageKey: _firstString(
        json,
        const ['primary_storage_key', 'primaryStorageKey', 'storage_key', 'storageKey'],
      ),
      secondaryStorageKey: _firstString(
        json,
        const ['secondary_storage_key', 'secondaryStorageKey'],
      ),
    );
  }
}

class Minami3DGenerateRequest {
  const Minami3DGenerateRequest({
    required this.orderCode,
    required this.primaryStorageKey,
    required this.height,
    required this.style,
    required this.contactChannel,
    this.secondaryStorageKey,
    this.secondaryAngle,
    this.notes,
    this.contactValue,
    this.approvalCode,
  });

  final String orderCode;
  final String primaryStorageKey;
  final String? secondaryStorageKey;
  final Minami3DSecondaryAngle? secondaryAngle;
  final Minami3DHeight height;
  final Minami3DStyle style;
  final String? notes;
  final Minami3DContactChannel contactChannel;
  final String? contactValue;
  final String? approvalCode;

  Map<String, dynamic> toJson() {
    final trimmedNotes = notes?.trim();
    final trimmedContact = contactValue?.trim();
    final trimmedCode = approvalCode?.trim();
    return {
      'order_code': orderCode,
      'storage_key': primaryStorageKey,
      'primary_storage_key': primaryStorageKey,
      if (secondaryStorageKey != null && secondaryStorageKey!.isNotEmpty)
        'secondary_storage_key': secondaryStorageKey,
      if (secondaryStorageKey != null &&
          secondaryStorageKey!.isNotEmpty &&
          secondaryAngle != null)
        'secondary_angle': secondaryAngle!.apiValue,
      'height_cm': height.valueCm,
      'style': style.apiValue,
      if (trimmedNotes != null && trimmedNotes.isNotEmpty) 'notes': trimmedNotes,
      'contact_channel': contactChannel.apiValue,
      if (trimmedContact != null && trimmedContact.isNotEmpty)
        'contact_value': trimmedContact,
      if (trimmedCode != null && trimmedCode.isNotEmpty)
        'approval_code': trimmedCode,
    };
  }
}

class Minami3DOrderNotification {
  const Minami3DOrderNotification({
    required this.orderCode,
    required this.jobId,
    required this.primaryStorageKey,
    required this.height,
    required this.style,
    required this.contactChannel,
    this.secondaryStorageKey,
    this.secondaryAngle,
    this.notes,
    this.contactValue,
    this.glbUrl,
    this.objUrl,
    this.message = 'Yêu cầu MINAMI 3D cần được chủ shop kiểm tra trước khi in tượng 1 màu.',
  });

  final String orderCode;
  final String jobId;
  final String primaryStorageKey;
  final String? secondaryStorageKey;
  final Minami3DSecondaryAngle? secondaryAngle;
  final Minami3DHeight height;
  final Minami3DStyle style;
  final String? notes;
  final Minami3DContactChannel contactChannel;
  final String? contactValue;
  final String? glbUrl;
  final String? objUrl;
  final String message;

  Map<String, dynamic> toJson() {
    final trimmedNotes = notes?.trim();
    final trimmedContact = contactValue?.trim();
    return {
      'order_code': orderCode,
      'job_id': jobId,
      'storage_key': primaryStorageKey,
      'primary_storage_key': primaryStorageKey,
      if (secondaryStorageKey != null && secondaryStorageKey!.isNotEmpty)
        'secondary_storage_key': secondaryStorageKey,
      if (secondaryStorageKey != null &&
          secondaryStorageKey!.isNotEmpty &&
          secondaryAngle != null)
        'secondary_angle': secondaryAngle!.apiValue,
      'height_cm': height.valueCm,
      'style': style.apiValue,
      if (trimmedNotes != null && trimmedNotes.isNotEmpty) 'notes': trimmedNotes,
      'contact_channel': contactChannel.apiValue,
      if (trimmedContact != null && trimmedContact.isNotEmpty)
        'contact_value': trimmedContact,
      if (glbUrl != null) 'glb_url': glbUrl,
      if (objUrl != null) 'obj_url': objUrl,
      'message': message,
    };
  }
}

bool canPreview3DImageInline(String fileName) {
  final ext = fileName.toLowerCase().split('.').last;
  return ext != 'tif' && ext != 'tiff';
}

String mimeTypeFor3DImage(String fileName) {
  switch (fileName.toLowerCase().split('.').last) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'tif':
    case 'tiff':
      return 'image/tiff';
    default:
      return 'application/octet-stream';
  }
}

/// Customer order code, e.g. MINAMI-3D-K7QX4M9P. Eight unambiguous
/// characters (no 0/O/1/I/L) keep codes practically unique across
/// customers; the backend still accepts legacy 4-digit codes.
String generateMinami3DOrderCode([Random? random]) {
  final rng = random ?? Random.secure();
  const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  final suffix = List.generate(
    8,
    (_) => alphabet[rng.nextInt(alphabet.length)],
  ).join();
  return 'MINAMI-3D-$suffix';
}

Uri validateSafeHttpUri(String value) {
  final uri = Uri.parse(value);
  if (!uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http')) {
    throw const FormatException('API returned an invalid file URL.');
  }
  return uri;
}

String formatFileSizeMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

String? _firstString(Map<String, dynamic> json, List<String> keys) {
  for (final key in keys) {
    final value = json[key];
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}
