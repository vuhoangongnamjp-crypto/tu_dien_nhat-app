import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../features/studio_3d/minami_3d_api_client.dart';
import '../features/studio_3d/minami_3d_models.dart';

/// MINAMI 3D Studio screen for photorealistic custom human figures.
/// API base URL: --dart-define=MINAMI_3D_API_BASE_URL=https://your-api.example.com
/// Never put provider keys, Telegram tokens, or storage secrets in this client.
class Minami3DStudioScreen extends StatefulWidget {
  const Minami3DStudioScreen({
    super.key,
    this.apiClient,
    this.onOpenDownload,
    this.pollInterval = const Duration(seconds: 5),
    this.maxPollAttempts = 120,
  });

  final Minami3DApiClient? apiClient;
  final Future<void> Function(Uri uri)? onOpenDownload;
  final Duration pollInterval;
  final int maxPollAttempts;

  @override
  State<Minami3DStudioScreen> createState() => _Minami3DStudioScreenState();
}

class _SelectedPhoto {
  _SelectedPhoto({
    required this.name,
    required this.bytes,
    required this.sizeBytes,
  });

  final String name;
  final Uint8List bytes;
  final int sizeBytes;
  String? storageKey;
  double? uploadProgress;
  bool uploading = false;

  bool get exceedsSoftLimit => sizeBytes > minami3DSoftLimitBytes;
}

class _Minami3DStudioScreenState extends State<Minami3DStudioScreen> {
  static const _brand = Color(0xFF963D43);
  static const _brandDark = Color(0xFF592D35);
  static const _headingColor = Color(0xFF713238);
  static const _borderColor = Color(0xFFE7D9D6);
  static const _noteTextColor = Color(0xFF68494B);

  late final Minami3DApiClient _api = widget.apiClient ?? Minami3DApiClient();
  final _notesController = TextEditingController();
  final _contactController = TextEditingController();

  _SelectedPhoto? _primaryPhoto;
  _SelectedPhoto? _secondaryPhoto;
  Minami3DSecondaryAngle _secondaryAngle = Minami3DSecondaryAngle.side45;
  Minami3DHeight _height = Minami3DHeight.cm15;
  Minami3DStyle _style = Minami3DStyle.photorealisticHuman;
  Minami3DContactChannel _contactChannel = Minami3DContactChannel.zalo;

  bool _busy = false;
  bool _notifying = false;
  bool _orderSent = false;
  String _status = 'Chọn ảnh chính để bắt đầu tạo preview 3D.';
  String? _error;
  String? _jobId;
  String? _orderCode;
  String? _previewUrl;
  String? _glbUrl;
  String? _objUrl;
  double? _overallProgress;

  @override
  void dispose() {
    _notesController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  void _resetGeneratedModel() {
    _jobId = null;
    _previewUrl = null;
    _glbUrl = null;
    _objUrl = null;
    _overallProgress = null;
    _orderSent = false;
  }

  Future<void> _pickPhoto({required bool isPrimary}) async {
    if (_busy) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: minami3DAllowedExtensions,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _error = 'Không đọc được ảnh. Hãy thử chọn lại tệp.');
        return;
      }
      final size = await file.length() ?? bytes.length;
      final selected = _SelectedPhoto(
        name: file.name,
        bytes: bytes,
        sizeBytes: size,
      );
      setState(() {
        if (isPrimary) {
          _primaryPhoto = selected;
          _orderCode = null;
        } else {
          _secondaryPhoto = selected;
        }
        _error = null;
        _resetGeneratedModel();
        if (selected.exceedsSoftLimit) {
          _status =
              '${isPrimary ? 'Ảnh chính' : 'Ảnh phụ'} lớn hơn 100 MB (giới hạn mềm). Bạn vẫn có thể tải lên, hoặc nén nhẹ trước để nhanh hơn.';
        } else if (isPrimary) {
          _status =
              'Đã chọn ảnh chính. Có thể thêm ảnh phụ 45°/sau lưng hoặc nhấn “Tạo mô hình 3D”.';
        } else {
          _status =
              'Đã thêm ảnh phụ (${_secondaryAngle.label}) để dựng tóc, gáy và quần áo sát hơn.';
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Không thể mở tệp ảnh: $e');
      }
    }
  }

  void _clearSecondaryPhoto() {
    if (_busy) return;
    setState(() {
      _secondaryPhoto = null;
      _error = null;
      _resetGeneratedModel();
      _status = _primaryPhoto == null
          ? 'Chọn ảnh chính để bắt đầu tạo preview 3D.'
          : 'Đã gỡ ảnh phụ. Sẵn sàng tạo preview 3D từ ảnh chính.';
    });
  }

  Future<String> _uploadPhotoIfNeeded({
    required _SelectedPhoto photo,
    required String orderCode,
    required String role,
    Minami3DSecondaryAngle? angle,
  }) async {
    if (photo.storageKey != null && photo.storageKey!.isNotEmpty) {
      return photo.storageKey!;
    }
    setState(() {
      photo.uploading = true;
      photo.uploadProgress = 0;
      _status = role == 'primary'
          ? 'Đang tải ảnh chính trực tiếp lên kho lưu trữ…'
          : 'Đang tải ảnh phụ (${angle?.label ?? ''}) trực tiếp lên kho lưu trữ…';
    });
    try {
      final storageKey = await _api.directUploadImage(
        orderCode: orderCode,
        role: role,
        fileName: photo.name,
        bytes: photo.bytes,
        fileSize: photo.sizeBytes,
        angle: angle,
        onProgress: (value) {
          if (!mounted) return;
          setState(() {
            photo.uploadProgress = value;
            _overallProgress = role == 'primary'
                ? (value * 0.2).clamp(0, 0.2).toDouble()
                : (0.2 + value * 0.1).clamp(0.2, 0.3).toDouble();
          });
        },
      );
      if (mounted) {
        setState(() {
          photo.storageKey = storageKey;
          photo.uploadProgress = 1.0;
          photo.uploading = false;
        });
      }
      return storageKey;
    } catch (_) {
      if (mounted) {
        setState(() => photo.uploading = false);
      }
      rethrow;
    }
  }

  Future<void> _generate() async {
    final primary = _primaryPhoto;
    if (primary == null || _busy) return;
    if (_api.baseUri == null) {
      setState(() => _error = 'MINAMI 3D API URL chưa hợp lệ.');
      return;
    }

    final orderCode = _orderCode ?? generateMinami3DOrderCode();
    setState(() {
      _busy = true;
      _error = null;
      _orderCode = orderCode;
      _overallProgress = 0.02;
      _resetGeneratedModel();
      _status = 'Đang chuẩn bị liên kết tải ảnh trực tiếp…';
    });

    try {
      final primaryKey = await _uploadPhotoIfNeeded(
        photo: primary,
        orderCode: orderCode,
        role: 'primary',
      );

      String? secondaryKey;
      final secondary = _secondaryPhoto;
      if (secondary != null) {
        secondaryKey = await _uploadPhotoIfNeeded(
          photo: secondary,
          orderCode: orderCode,
          role: 'secondary',
          angle: _secondaryAngle,
        );
      }

      if (!mounted) return;
      setState(() {
        _status = 'Đang gửi yêu cầu dựng figure 3D (${_style.label}, ${_height.label})…';
        _overallProgress = secondary == null ? 0.25 : 0.32;
      });

      final created = await _api.generateModel(
        Minami3DGenerateRequest(
          orderCode: orderCode,
          primaryStorageKey: primaryKey,
          secondaryStorageKey: secondaryKey,
          secondaryAngle: secondary == null ? null : _secondaryAngle,
          height: _height,
          style: _style,
          notes: _notesController.text,
          contactChannel: _contactChannel,
          contactValue: _contactController.text,
        ),
      );

      if (!mounted) return;
      setState(() {
        _jobId = created.jobId;
        _status = created.message ?? 'Đã nhận job ${created.jobId}. Đang dựng mô hình 3D…';
        _overallProgress = created.progress ?? 0.36;
      });
      _applyJobResult(created);

      if (_glbUrl == null) {
        await _pollJob(created.jobId);
      }
      if (mounted && _glbUrl != null) {
        setState(() {
          _status =
              'Preview 3D đã hoàn tất. Bạn có thể xoay duyệt dáng, tải .glb/.obj và gửi mã đơn.';
          _overallProgress = 1.0;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Không tạo được mô hình: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _applyJobResult(Minami3DJobResult result) {
    if (!mounted) return;
    setState(() {
      if (result.glbUrl != null) _glbUrl = result.glbUrl;
      if (result.previewUrl != null) _previewUrl = result.previewUrl;
      if (result.objUrl != null) _objUrl = result.objUrl;
      if (result.primaryStorageKey != null && _primaryPhoto != null) {
        _primaryPhoto!.storageKey ??= result.primaryStorageKey;
      }
      if (result.secondaryStorageKey != null && _secondaryPhoto != null) {
        _secondaryPhoto!.storageKey ??= result.secondaryStorageKey;
      }
      if (result.progress != null) {
        _overallProgress = result.progress;
      }
    });
  }

  Future<void> _pollJob(String jobId) async {
    for (var attempt = 0; attempt < widget.maxPollAttempts && mounted; attempt++) {
      await Future<void>.delayed(widget.pollInterval);
      if (!mounted) return;
      final result = await _api.getJobStatus(jobId);
      _applyJobResult(result);
      if (result.isCompleted && _glbUrl != null) {
        return;
      }
      if (result.isFailed) {
        throw Exception(result.error ?? result.message ?? 'Tác vụ tạo 3D thất bại.');
      }
      if (mounted) {
        setState(() {
          _status = result.message ??
              'Đang dựng mô hình 3D… (${attempt + 1}/${widget.maxPollAttempts})';
          _overallProgress =
              ((_overallProgress ?? 0.36) + 0.005).clamp(0.36, 0.95).toDouble();
        });
      }
    }
    throw Exception('Đã chờ quá lâu. Mã job: $jobId. Bạn có thể thử lại sau.');
  }

  Future<void> _openDownload(String? value, String extension) async {
    if (value == null) return;
    try {
      final uri = validateSafeHttpUri(value);
      if (widget.onOpenDownload != null) {
        await widget.onOpenDownload!(uri);
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Không mở được tệp .$extension: $e');
      }
    }
  }

  Future<void> _sendOrder() async {
    final orderCode = _orderCode;
    final jobId = _jobId;
    final primaryKey = _primaryPhoto?.storageKey;
    if (orderCode == null || jobId == null || primaryKey == null || _notifying) {
      return;
    }
    setState(() {
      _notifying = true;
      _error = null;
    });
    try {
      await _api.notifyOrder(
        Minami3DOrderNotification(
          orderCode: orderCode,
          jobId: jobId,
          primaryStorageKey: primaryKey,
          secondaryStorageKey: _secondaryPhoto?.storageKey,
          secondaryAngle: _secondaryPhoto == null ? null : _secondaryAngle,
          height: _height,
          style: _style,
          notes: _notesController.text,
          contactChannel: _contactChannel,
          contactValue: _contactController.text,
          glbUrl: _glbUrl,
          objUrl: _objUrl,
        ),
      );
      if (mounted) {
        setState(() => _orderSent = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã gửi mã đơn $orderCode đến hệ thống MINAMI 3D.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Chưa gửi được thông báo đơn: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _notifying = false);
      }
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _buildHero(),
          const SizedBox(height: 18),
          _sectionTitle('1. Tải ảnh mẫu figure người thật'),
          const SizedBox(height: 8),
          _buildPhotoSlot(
            title: 'Ảnh chính (bắt buộc)',
            subtitle: 'Chụp chính diện • JPG • PNG • WEBP • TIFF (giới hạn mềm 100 MB)',
            photo: _primaryPhoto,
            isPrimary: true,
            buttonKey: const ValueKey('minami-3d-primary-upload'),
          ),
          const SizedBox(height: 12),
          _buildSecondaryAngleSelector(),
          const SizedBox(height: 8),
          _buildPhotoSlot(
            title: 'Ảnh phụ (tùy chọn)',
            subtitle: 'Ảnh ${_secondaryAngle.label.toLowerCase()} để AI/thợ dựng gáy, tóc & quần áo sát hơn',
            photo: _secondaryPhoto,
            isPrimary: false,
            buttonKey: const ValueKey('minami-3d-secondary-upload'),
          ),
          const SizedBox(height: 12),
          _buildShootingGuide(),
          const SizedBox(height: 20),
          _sectionTitle('2. Thông số figure & liên hệ'),
          const SizedBox(height: 10),
          _buildOptionsCard(),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const ValueKey('minami-3d-generate-btn'),
            onPressed: _busy || _primaryPhoto == null ? null : _generate,
            style: FilledButton.styleFrom(
              backgroundColor: _brand,
              padding: const EdgeInsets.symmetric(vertical: 15),
            ),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(_busy ? 'ĐANG XỬ LÝ…' : 'TẠO MÔ HÌNH 3D'),
          ),
          const SizedBox(height: 10),
          if (_busy || _overallProgress != null) ...[
            LinearProgressIndicator(
              value: _overallProgress,
              backgroundColor: const Color(0xFFEDE2E0),
              color: _brand,
            ),
            const SizedBox(height: 6),
          ],
          Text(_status, style: const TextStyle(fontSize: 13, color: Colors.black54)),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEEEE),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF3C6C6)),
              ),
              child: Text(_error!, style: const TextStyle(color: Color(0xFF9D2929))),
            ),
          ],
          if (hasModel) ...[
            const SizedBox(height: 24),
            _sectionTitle('3. Xem trước mô hình 3D xoay 360°'),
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
            const Text(
              'Kéo để xoay mô hình 360°, chụm/mở để phóng to hoặc thu nhỏ duyệt dáng.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
            const SizedBox(height: 18),
            _sectionTitle('4. Tải file gốc cho chủ shop'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openDownload(_glbUrl, 'glb'),
                  icon: const Icon(Icons.download),
                  label: const Text('Tải GLB gốc'),
                ),
                if (_objUrl != null)
                  OutlinedButton.icon(
                    onPressed: () => _openDownload(_objUrl, 'obj'),
                    icon: const Icon(Icons.download),
                    label: const Text('Tải OBJ gốc'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _note(
              Icons.build_outlined,
              'Chủ shop tải .glb/.obj để sửa nhẹ, vá lỗ, chỉnh mặt/tóc, gắn đế và xuất STL trước khi in resin.',
            ),
            const SizedBox(height: 18),
            _buildOrderCard(),
          ],
          const SizedBox(height: 22),
          const Center(
            child: Text(
              'MINAMI • Học hỏi hôm nay, sáng tạo ngày mai',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_brand, _brandDark],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 40),
            SizedBox(height: 10),
            Text(
              'Tạo figure 3D giống người thật',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                height: 1.25,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Upload ảnh trực tiếp an toàn, xem trước 3D xoay 360° để duyệt dáng và gửi mã đơn cho thợ MINAMI hoàn thiện in resin.',
              style: TextStyle(color: Colors.white, height: 1.45),
            ),
          ],
        ),
      );

  Widget _buildSecondaryAngleSelector() => Row(
        children: [
          const Text(
            'Góc ảnh phụ:',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _headingColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: Minami3DSecondaryAngle.values.map((angle) {
                return ChoiceChip(
                  label: Text(angle.label),
                  selected: _secondaryAngle == angle,
                  selectedColor: _brand.withValues(alpha: 0.16),
                  checkmarkColor: _brand,
                  onSelected: _busy
                      ? null
                      : (selected) {
                          if (!selected) return;
                          setState(() {
                            _secondaryAngle = angle;
                            if (_secondaryPhoto != null) {
                              _secondaryPhoto!.storageKey = null;
                            }
                          });
                        },
                );
              }).toList(),
            ),
          ),
        ],
      );

  Widget _buildPhotoSlot({
    required String title,
    required String subtitle,
    required _SelectedPhoto? photo,
    required bool isPrimary,
    required Key buttonKey,
  }) {
    final progress = photo?.uploadProgress;
    return InkWell(
      key: buttonKey,
      onTap: () => _pickPhoto(isPrimary: isPrimary),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: BoxConstraints(minHeight: isPrimary ? 170 : 120),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isPrimary && photo == null ? _brand.withValues(alpha: 0.45) : _borderColor,
            width: isPrimary && photo == null ? 1.4 : 1,
          ),
        ),
        child: photo == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isPrimary
                        ? Icons.add_photo_alternate_outlined
                        : Icons.switch_camera_outlined,
                    size: isPrimary ? 40 : 30,
                    color: _brand,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: canPreview3DImageInline(photo.name)
                            ? Image.memory(
                                photo.bytes,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 72,
                                height: 72,
                                color: const Color(0xFFF3ECEA),
                                child: const Icon(Icons.image_outlined, size: 32, color: _brand),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _headingColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              photo.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatFileSizeMb(photo.sizeBytes)} MB'
                              '${photo.exceedsSoftLimit ? ' • Vượt ngưỡng mềm 100 MB' : ''}',
                              style: TextStyle(
                                fontSize: 12,
                                color: photo.exceedsSoftLimit
                                    ? const Color(0xFF9D2929)
                                    : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (photo.uploading || progress != null) ...[
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: progress,
                      backgroundColor: const Color(0xFFEDE2E0),
                      color: _brand,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      photo.storageKey != null
                          ? 'Đã upload trực tiếp (100%) • ${photo.storageKey}'
                          : 'Đang tải trực tiếp: ${((progress ?? 0) * 100).round()}%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: _noteTextColor),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: _busy ? null : () => _pickPhoto(isPrimary: isPrimary),
                        icon: const Icon(Icons.change_circle_outlined, size: 18),
                        label: const Text('Đổi ảnh'),
                      ),
                      if (!isPrimary)
                        TextButton.icon(
                          onPressed: _busy ? null : _clearSecondaryPhoto,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Gỡ ảnh phụ'),
                        ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildShootingGuide() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.camera_alt_outlined, size: 18, color: _brand),
                SizedBox(width: 8),
                Text(
                  'Hướng dẫn chụp để giống người thật nhất',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _headingColor),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _note(Icons.check_circle_outline, 'Chụp chính diện, ngang tầm mắt, thấy rõ khuôn mặt và vai.'),
            const SizedBox(height: 5),
            _note(Icons.check_circle_outline, 'Ánh sáng đều, nền đơn giản (tường trơn càng tốt).'),
            const SizedBox(height: 5),
            _note(Icons.check_circle_outline, 'Không đeo kính râm/mũ; tóc không che mặt hoặc tai.'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Lưu ý: Bản preview 3D tự động dùng để duyệt dáng tổng thể; thợ sẽ tinh chỉnh lại mặt/tóc/đế trước khi in resin.',
                style: TextStyle(fontSize: 12, height: 1.45, color: _headingColor, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 6),
            _note(
              Icons.lock_outline,
              'Ảnh được tải trực tiếp qua link ký bảo mật (không gửi base64 qua server). Chỉ tải ảnh của bạn hoặc người đã đồng ý.',
            ),
          ],
        ),
      );

  Widget _buildOptionsCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Chiều cao figure', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: Minami3DHeight.values.map((item) {
                return ChoiceChip(
                  label: Text(item.label),
                  selected: _height == item,
                  selectedColor: _brand.withValues(alpha: 0.16),
                  checkmarkColor: _brand,
                  onSelected: _busy
                      ? null
                      : (selected) {
                          if (selected) setState(() => _height = item);
                        },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            const Text('Phong cách dựng hình', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: Minami3DStyle.values.map((item) {
                return ChoiceChip(
                  label: Text(item.label),
                  selected: _style == item,
                  selectedColor: _brand.withValues(alpha: 0.16),
                  checkmarkColor: _brand,
                  onSelected: _busy
                      ? null
                      : (selected) {
                          if (selected) setState(() => _style = item);
                        },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('minami-3d-notes'),
              controller: _notesController,
              enabled: !_busy,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
                hintText: 'Ví dụ: đổi màu áo, kiểu đế tròn, dáng đứng hoặc chi tiết tóc phía sau…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<Minami3DContactChannel>(
              key: const ValueKey('minami-3d-contact-channel'),
              initialValue: _contactChannel,
              decoration: const InputDecoration(
                labelText: 'Kênh liên hệ',
                border: OutlineInputBorder(),
              ),
              items: Minami3DContactChannel.values
                  .map(
                    (channel) => DropdownMenuItem(
                      value: channel,
                      child: Text(channel.label),
                    ),
                  )
                  .toList(),
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => _contactChannel = value);
                    },
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('minami-3d-contact-value'),
              controller: _contactController,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: 'Thông tin liên hệ (${_contactChannel.label})',
                hintText: _contactChannel.hint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      );

  Widget _buildOrderCard() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('5. Gửi mã đơn cho MINAMI'),
            const SizedBox(height: 8),
            SelectableText(
              _orderCode ?? '',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _brand),
            ),
            const SizedBox(height: 6),
            Text(
              'Chiều cao: ${_height.label} • Phong cách: ${_style.label}',
              style: const TextStyle(fontSize: 13, color: _noteTextColor),
            ),
            if (_primaryPhoto?.storageKey != null) ...[
              const SizedBox(height: 4),
              SelectableText(
                'storage_key (ảnh chính): ${_primaryPhoto!.storageKey}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            if (_secondaryPhoto?.storageKey != null) ...[
              const SizedBox(height: 2),
              SelectableText(
                'storage_key (ảnh phụ ${_secondaryAngle.label}): ${_secondaryPhoto!.storageKey}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _notifying ? null : _sendOrder,
                style: FilledButton.styleFrom(backgroundColor: _brand),
                icon: _notifying
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(_orderSent ? Icons.check_circle_outline : Icons.send_rounded),
                label: Text(
                  _notifying
                      ? 'ĐANG GỬI…'
                      : (_orderSent ? 'ĐÃ GỬI MÃ ĐƠN (GỬI LẠI)' : 'GỬI MÃ ĐƠN VỀ HỆ THỐNG'),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _sectionTitle(String value) => Text(
        value,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: _headingColor,
        ),
      );

  Widget _note(IconData icon, String value) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: _brand),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, height: 1.45, color: _noteTextColor),
            ),
          ),
        ],
      );
}
