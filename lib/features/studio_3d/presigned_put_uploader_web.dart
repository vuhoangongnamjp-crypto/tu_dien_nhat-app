import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

typedef UploadProgressCallback = void Function(double progress);

@JS('XMLHttpRequest')
extension type _JSXmlHttpRequest._(JSObject _) implements JSObject {
  external factory _JSXmlHttpRequest();
  external void open(String method, String url, bool async);
  external void setRequestHeader(String name, String value);
  external void send(JSAny? body);
  external void abort();
  external int get status;
  external set timeout(int value);
  external _JSXmlHttpRequestUpload get upload;
  external set onload(JSFunction? handler);
  external set onerror(JSFunction? handler);
  external set ontimeout(JSFunction? handler);
  external set onabort(JSFunction? handler);
}

@JS()
extension type _JSXmlHttpRequestUpload._(JSObject _) implements JSObject {
  external set onprogress(JSFunction? handler);
}

@JS()
extension type _JSProgressEvent._(JSObject _) implements JSObject {
  external bool get lengthComputable;
  external num get loaded;
  external num get total;
}

Future<void> uploadBytesWithPut({
  required Uri uploadUrl,
  required Uint8List bytes,
  required String method,
  required Map<String, String> headers,
  UploadProgressCallback? onProgress,
  Duration timeout = const Duration(minutes: 5),
}) {
  final completer = Completer<void>();
  final xhr = _JSXmlHttpRequest();
  xhr.open(method, uploadUrl.toString(), true);
  xhr.timeout = timeout.inMilliseconds;
  headers.forEach((key, value) => xhr.setRequestHeader(key, value));

  xhr.upload.onprogress = ((_JSProgressEvent event) {
    if (onProgress == null) return;
    if (event.lengthComputable && event.total > 0) {
      onProgress((event.loaded / event.total).clamp(0, 1).toDouble());
    }
  }).toJS;

  xhr.onload = (() {
    if (completer.isCompleted) return;
    final code = xhr.status;
    if (code >= 200 && code < 300) {
      onProgress?.call(1.0);
      completer.complete();
    } else {
      completer.completeError(
        Exception('Upload trực tiếp thất bại (HTTP $code).'),
      );
    }
  }).toJS;

  xhr.onerror = (() {
    if (!completer.isCompleted) {
      completer.completeError(
        Exception(
          'Không thể upload trực tiếp lên kho lưu trữ (lỗi mạng hoặc CORS).',
        ),
      );
    }
  }).toJS;

  xhr.ontimeout = (() {
    if (!completer.isCompleted) {
      completer.completeError(
        Exception('Upload trực tiếp quá thời gian chờ.'),
      );
    }
  }).toJS;

  xhr.onabort = (() {
    if (!completer.isCompleted) {
      completer.completeError(Exception('Đã huỷ upload trực tiếp.'));
    }
  }).toJS;

  onProgress?.call(0);
  xhr.send(bytes.toJS);
  return completer.future;
}
