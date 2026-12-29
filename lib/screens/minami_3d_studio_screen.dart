import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// API base URL: --dart-define=MINAMI_3D_API_BASE_URL=https://your-api.example.com
/// Never put provider keys, Telegram tokens, or storage secrets in this client.
class Minami3DStudioScreen extends StatefulWidget {
  const Minami3DStudioScreen({super.key});

  @override
  State<Minami3DStudioScreen> createState() => _Minami3DStudioScreenState();
}

class _Minami3DStudioScreenState extends State<Minami3DStudioScreen> {
  static const _brand = Color(0xFF963D43);
  static const _softLimitBytes = 100 * 1024 * 1024;
  static const _apiBase = String.fromEnvironment('MINAMI_3D_API_BASE_URL');

  PlatformFile? _image;
  Uint8List? _imageBytes;
  int _imageSize = 0;
  bool _busy = false;
  bool _notifying = false;
  String _status = 'Chọn một ảnh để bắt đầu tạo mô hình 3D.';
  String? _error;
  String? _jobId;
  String? _orderCode;
  String? _previewUrl;
  String? _glbUrl;
  String? _objUrl;
  double? _progress;

  Uri? get _baseUri {
    final configured = _apiBase.trim();
    if (configured.isNotEmpty) {
      return Uri.tryParse(configured.endsWith('/')
          ? configured.substring(0, configured.length - 1)
          : configured);
    }
    return Uri.tryParse(Uri.base.origin);
  }

  Uri _endpoint(String path) {
    final base = _baseUri!;
    return base.resolve(path.startsWith('/') ? path.substring(1) : path);
  }

  bool _canPreviewImage(String name) =>
      !const {'tif', 'tiff'}.contains(name.toLowerCase().split('.').last);

  String _mimeFor(String name) {
    switch (name.toLowerCase().split('.').last) {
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

  Future<void> _chooseImage() async {
    if (_busy) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'tif', 'tiff'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _error = 'Không đọc được ảnh. Hãy thử chọn lại tệp.');
        return;
      }
      final size = await file.length() ?? bytes.length;
      setState(() {
        _image = file;
        _imageBytes = bytes;
        _imageSize = size;
        _error = null;
        _jobId = null;
        _previewUrl = null;
        _glbUrl = null;
        _objUrl = null;
        _orderCode = null;
        _progress = null;
        _status = size > _softLimitBytes
            ? 'Ảnh lớn hơn 100 MB. Đây là giới hạn mềm; hãy cân nhắc nén ảnh trước khi tải lên.'
            : 'Đã chọn ảnh. Kiểm tra ảnh rồi nhấn “Tạo mô hình 3D”.';
      });
    } catch (e) {
      setState(() => _error = 'Không thể mở tệp ảnh: $e');
    }
  }

  String _newOrderCode() {
    final suffix = DateTime.now().millisecondsSinceEpoch.toString();
    final random = Random.secure().nextInt(9000) + 1000;
    return 'MINAMI-3D-${suffix.substring(suffix.length - 6)}$random';
  }

  Map<String, dynamic> _decode(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('API response must be a JSON object.');
  }

  String? _string(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  Uri _safeFileUri(String value) {
    final uri = Uri.parse(value);
    if (!uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http')) {
      throw const FormatException('API returned an invalid file URL.');
    }
    return uri;
  }

  Future<void> _generate() async {
    final image = _image;
    if (image == null || _imageBytes == null || _busy) return;
    if (_baseUri == null) {
      setState(() => _error = 'MINAMI 3D API URL chưa hợp lệ.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _progress = 0.04;
      _status = 'Đang tải ảnh lên máy chủ tạo mô hình…';
      _jobId = null;
      _previewUrl = null;
      _glbUrl = null;
      _objUrl = null;
      _orderCode = _newOrderCode();
    });

    try {
      final request = http.MultipartRequest('POST', _endpoint('/api/3d/generate'));
      request.fields['order_code'] = _orderCode!;
      request.fields['file_name'] = image.name;
      request.fields['content_type'] = _mimeFor(image.name);
      request.files.add(http.MultipartFile.fromBytes(
        'image',
        _imageBytes!,
        filename: image.name,
      ));
      final streamed = await request.send().timeout(const Duration(minutes: 3));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Máy chủ trả về HTTP ${response.statusCode}: ${response.body}');
      }
      final data = _decode(response);
      final id = _string(data, const ['job_id', 'jobId', 'id']);
      if (id == null) throw const FormatException('API chưa trả về job_id.');
      if (!mounted) return;
      setState(() {
        _jobId = id;
        _status = 'Đã nhận job $id. MINAMI đang tạo mô hình 3D…';
        _progress = 0.12;
      });
      _applyResult(data);
      if (_glbUrl == null) await _pollJob(id);
      if (mounted && _glbUrl != null) {
        setState(() {
          _status = 'Mô hình đã hoàn tất. Bạn có thể xoay xem và tải tệp gốc.';
          _progress = 1;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Không tạo được mô hình: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _applyResult(Map<String, dynamic> data) {
    final glb = _string(data, const ['glb_url', 'glbUrl', 'model_url', 'modelUrl']);
    final preview = _string(data, const ['preview_url', 'previewUrl']) ?? glb;
    final obj = _string(data, const ['obj_url', 'objUrl']);
    if (glb != null) _glbUrl = _safeFileUri(glb).toString();
    if (preview != null) _previewUrl = _safeFileUri(preview).toString();
    if (obj != null) _objUrl = _safeFileUri(obj).toString();
    final rawProgress = data['progress'];
    if (rawProgress is num) {
      _progress = (rawProgress / (rawProgress > 1 ? 100 : 1)).clamp(0, 1).toDouble();
    }
    if (mounted) setState(() {});
  }

  Future<void> _pollJob(String jobId) async {
    for (var attempt = 0; attempt < 120 && mounted; attempt++) {
      await Future<void>.delayed(const Duration(seconds: 5));
      if (!mounted) return;
      final response = await http
          .get(_endpoint('/api/3d/jobs/${Uri.encodeComponent(jobId)}'))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Không đọc được trạng thái job (HTTP ${response.statusCode}).');
      }
      final data = _decode(response);
      final state = (_string(data, const ['status', 'state']) ?? 'processing').toLowerCase();
      _applyResult(data);
      if (_glbUrl != null &&
          (state == 'completed' || state == 'complete' || state == 'succeeded' || state == 'success')) {
        return;
      }
      if (state == 'failed' || state == 'error' || state == 'cancelled') {
        throw Exception(_string(data, const ['error', 'message']) ?? 'Tác vụ tạo 3D thất bại.');
      }
      if (mounted) {
        setState(() {
          _status = _string(data, const ['message']) ?? 'Đang xử lý mô hình… (${attempt + 1}/120)';
          _progress = ((_progress ?? 0.15) + 0.006).clamp(0.15, 0.94).toDouble();
        });
      }
    }
    throw Exception('Đã chờ quá lâu. Mã job: $jobId. Bạn có thể kiểm tra lại sau.');
  }

  Future<void> _openDownload(String? value, String extension) async {
    if (value == null) return;
    try {
      await launchUrl(_safeFileUri(value), mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) setState(() => _error = 'Không mở được tệp .$extension: $e');
    }
  }

  Future<void> _sendOrder() async {
    if (_jobId == null || _glbUrl == null || _orderCode == null || _notifying) return;
    setState(() {
      _notifying = true;
      _error = null;
    });
    try {
      final response = await http.post(
        _endpoint('/api/3d/orders/notify'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'order_code': _orderCode,
          'job_id': _jobId,
          'glb_url': _glbUrl,
          if (_objUrl != null) 'obj_url': _objUrl,
          'message': 'Yêu cầu MINAMI 3D cần được chủ shop kiểm tra.',
        }),
      ).timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Webhook trả về HTTP ${response.statusCode}.');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi mã đơn đến hệ thống MINAMI 3D.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Chưa gửi được thông báo đơn: $e');
    } finally {
      if (mounted) setState(() => _notifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasModel = _previewUrl != null && _glbUrl != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('MINAMI 3D STUDIO'),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
      ),
      backgroundColor: const Color(0xFFFAF8F6),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_brand, Color(0xFF592D35)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 42),
                SizedBox(height: 12),
                Text('Tạo mô hình 3D từ ảnh chân dung',
                    style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold, height: 1.25)),
                SizedBox(height: 8),
                Text('Tải một ảnh lên, theo dõi quá trình dựng hình và xem mô hình xoay 360° ngay trên MINAMI.',
                    style: TextStyle(color: Colors.white, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle('1. Chọn ảnh người thật'),
          const SizedBox(height: 8),
          InkWell(
            onTap: _chooseImage,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              constraints: const BoxConstraints(minHeight: 180),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE7D9D6)),
              ),
              child: _imageBytes != null
                  ? Column(
                      children: [
                        if (_canPreviewImage(_image!.name))
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(_imageBytes!, height: 210, fit: BoxFit.contain),
                          )
                        else
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Icon(Icons.image_outlined, size: 52, color: _brand),
                          ),
                        const SizedBox(height: 8),
                        Text('${_image!.name} • ${(_imageSize / (1024 * 1024)).toStringAsFixed(1)} MB',
                            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
                        TextButton.icon(
                          onPressed: _busy ? null : _chooseImage,
                          icon: const Icon(Icons.change_circle_outlined),
                          label: const Text('Đổi ảnh'),
                        ),
                      ],
                    )
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate_outlined, size: 44, color: _brand),
                        SizedBox(height: 10),
                        Text('Chạm để tải ảnh lên', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        SizedBox(height: 5),
                        Text('JPG • PNG • WEBP • TIFF', style: TextStyle(color: Colors.black54)),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 10),
          _note(Icons.lightbulb_outline, 'Chụp rõ mặt, đủ sáng, không rung hoặc bị che khuất. Nên để khuôn mặt và phần đầu nằm trọn trong khung hình.'),
          const SizedBox(height: 7),
          _note(Icons.info_outline, 'Chỉ dùng một ảnh nên AI có thể phải suy đoán các chi tiết khuất, đặc biệt là phía sau đầu, tóc, tai và cơ thể. Mặt sau có thể không chính xác như ảnh thật.'),
          const SizedBox(height: 7),
          _note(Icons.lock_outline, 'Chỉ tải ảnh của bạn hoặc người đã đồng ý. Ảnh được gửi đến máy chủ xử lý do MINAMI cấu hình.'),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _busy || _image == null ? null : _generate,
            style: FilledButton.styleFrom(backgroundColor: _brand, padding: const EdgeInsets.symmetric(vertical: 15)),
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'ĐANG TẠO MÔ HÌNH…' : 'TẠO MÔ HÌNH 3D'),
          ),
          if (_busy || _progress != null) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 7),
            Text(_status, style: const TextStyle(fontSize: 13, color: Colors.black54)),
          ] else ...[
            const SizedBox(height: 8),
            Text(_status, style: const TextStyle(fontSize: 13, color: Colors.black54)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFEEEE), borderRadius: BorderRadius.circular(12)),
              child: Text(_error!, style: const TextStyle(color: Color(0xFF9D2929))),
            ),
          ],
          if (hasModel) ...[
            const SizedBox(height: 22),
            _sectionTitle('2. Xem trước mô hình 3D 360°'),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 340,
                child: ModelViewer(
                  key: ValueKey(_previewUrl),
                  src: _previewUrl!,
                  alt: 'Mô hình 3D được tạo từ ảnh của bạn',
                  autoRotate: true,
                  cameraControls: true,
                  disableZoom: false,
                  backgroundColor: const Color(0xFFF0ECE9),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Kéo để xoay mô hình, dùng thao tác chụm/mở để phóng to hoặc thu nhỏ.',
                style: TextStyle(color: Colors.black54, fontSize: 12)),
            const SizedBox(height: 18),
            _sectionTitle('3. Tải tệp gốc cho chủ shop'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openDownload(_glbUrl, 'glb'),
                  icon: const Icon(Icons.download),
                  label: const Text('Tải GLB'),
                ),
                if (_objUrl != null)
                  OutlinedButton.icon(
                    onPressed: () => _openDownload(_objUrl, 'obj'),
                    icon: const Icon(Icons.download),
                    label: const Text('Tải OBJ'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _note(Icons.build_outlined, 'Chủ shop có thể dùng Blender hoặc phần mềm 3D tương thích để vá lỗ, gắn đế, chỉnh nhẹ và xuất STL trước khi in. GLB/OBJ không đảm bảo đã sẵn sàng để in ngay.'),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE7D9D6)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('4. Gửi mã đơn cho MINAMI'),
                  const SizedBox(height: 8),
                  SelectableText(_orderCode ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _brand)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _notifying ? null : _sendOrder,
                      style: FilledButton.styleFrom(backgroundColor: _brand),
                      icon: _notifying
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.send_rounded),
                      label: Text(_notifying ? 'ĐANG GỬI…' : 'GỬI MÃ ĐƠN QUA HỆ THỐNG'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          const Center(
            child: Text('MINAMI • Học hỏi hôm nay, sáng tạo ngày mai',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String value) => Text(
        value,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF713238)),
      );

  Widget _note(IconData icon, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: _brand),
          const SizedBox(width: 8),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF68494B)))),
        ],
      );
}
