import 'dart:typed_data';

import 'package:http/http.dart' as http;

typedef UploadProgressCallback = void Function(double progress);

Future<void> uploadBytesWithPut({
  required Uri uploadUrl,
  required Uint8List bytes,
  required String method,
  required Map<String, String> headers,
  UploadProgressCallback? onProgress,
  Duration timeout = const Duration(minutes: 5),
}) async {
  onProgress?.call(0.05);
  final request = http.Request(method, uploadUrl);
  request.headers.addAll(headers);
  request.bodyBytes = bytes;
  final client = http.Client();
  try {
    final streamed = await client.send(request).timeout(timeout);
    await streamed.stream.drain<void>();
    if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
      throw Exception('Upload trực tiếp thất bại (HTTP ${streamed.statusCode}).');
    }
    onProgress?.call(1.0);
  } finally {
    client.close();
  }
}
