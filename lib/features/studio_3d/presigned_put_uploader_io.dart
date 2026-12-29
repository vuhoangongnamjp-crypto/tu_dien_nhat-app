import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

typedef UploadProgressCallback = void Function(double progress);

Future<void> uploadBytesWithPut({
  required Uri uploadUrl,
  required Uint8List bytes,
  required String method,
  required Map<String, String> headers,
  UploadProgressCallback? onProgress,
  Duration timeout = const Duration(minutes: 5),
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
  try {
    final request = await client.openUrl(method, uploadUrl).timeout(timeout);
    headers.forEach(request.headers.set);
    request.contentLength = bytes.length;

    const chunkSize = 64 * 1024;
    var sent = 0;
    onProgress?.call(0);
    while (sent < bytes.length) {
      final end = (sent + chunkSize < bytes.length) ? sent + chunkSize : bytes.length;
      request.add(Uint8List.sublistView(bytes, sent, end));
      sent = end;
      onProgress?.call((sent / bytes.length).clamp(0, 1).toDouble());
      // Yield briefly so the UI renders incremental upload progress.
      if (bytes.length > chunkSize * 4 && (sent ~/ chunkSize) % 4 == 0) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    final response = await request.close().timeout(timeout);
    await response.drain<void>();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Upload trực tiếp thất bại (HTTP ${response.statusCode}).');
    }
    onProgress?.call(1.0);
  } finally {
    client.close(force: true);
  }
}
