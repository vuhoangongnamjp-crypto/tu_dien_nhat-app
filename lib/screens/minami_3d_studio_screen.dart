import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../features/studio_3d/minami_3d_api_client.dart';
import '../features/studio_3d/minami_3d_models.dart';
import '../services/minami_ui_copy.dart';
import '../social/supabase_social_service.dart';
import '../widgets/minami_language_switcher.dart';
import '../widgets/minami_logo_mark.dart';

/// MINAMI 3D Studio screen for photorealistic custom human figures.
/// API base URL: --dart-define=MINAMI_3D_API_BASE_URL=https://your-api.example.com
/// Never put provider keys, Telegram tokens, or storage secrets in this client.
class Minami3DStudioScreen extends StatefulWidget {
  const Minami3DStudioScreen({
    super.key,
    this.apiClient,
    this.adminAccessTokenOverride,
    this.onOpenDownload,
    this.pollInterval = const Duration(seconds: 5),
    this.maxPollAttempts = 120,
  });

  final Minami3DApiClient? apiClient;
  /// Test override: access token used for the admin render-code check.
  final String? adminAccessTokenOverride;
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
  static const _messengerUrl = 'https://m.me/nhatnguminami';

  late final Minami3DApiClient _api = widget.apiClient ?? Minami3DApiClient();
  final _notesController = TextEditingController();
  final _contactController = TextEditingController();
  final _approvalCodeController = TextEditingController();

  _SelectedPhoto? _primaryPhoto;
  Minami3DHeight _height = Minami3DHeight.cm15;
  Minami3DStyle _style = Minami3DStyle.photorealisticHuman;
  static const _contactChannel = Minami3DContactChannel.facebook;

  bool _busy = false;
  bool _notifying = false;
  bool _orderSent = false;
  String _status = minamiTr('Chọn một ảnh duy nhất để bắt đầu tạo preview 3D.');
  String? _error;
  String? _jobId;
  String? _orderCode;
  String? _previewUrl;
  String? _glbUrl;
  String? _objUrl;
  double? _overallProgress;
  bool _isRenderAdmin = false;
  bool _creatingRenderCode = false;
  String? _createdRenderCode;
  String? _adminAccessToken;
  bool _loadingAdminOrders = false;
  List<Map<String, dynamic>>? _adminOrders;

  @override
  void initState() {
    super.initState();
    _checkRenderAdmin();
  }

  Future<void> _checkRenderAdmin() async {
    try {
      var token = widget.adminAccessTokenOverride;
      if (token == null) {
        await SupabaseSocialService.initialize();
        token = SupabaseSocialService.instance.currentSession?.accessToken;
      }
      if (token == null || token.isEmpty) return;
      final isAdmin = await _api.isRenderCodeAdmin(token);
      if (!mounted || !isAdmin) return;
      setState(() {
        _isRenderAdmin = true;
        _adminAccessToken = token;
      });
    } catch (_) {
      // Customers simply never see the admin card.
    }
  }

  Future<void> _createRenderCode() async {
    final token = _adminAccessToken;
    if (token == null || _creatingRenderCode) return;
    setState(() {
      _creatingRenderCode = true;
      _error = null;
    });
    try {
      final code = await _api.createRenderCode(token);
      if (!mounted) return;
      setState(() => _createdRenderCode = code);
    } catch (e) {
      if (mounted) setState(() => _error = minamiTrf('Chưa tạo được mã render: {error}', {'error': e}));
    } finally {
      if (mounted) setState(() => _creatingRenderCode = false);
    }
  }

  Future<void> _loadAdminOrders() async {
    final token = _adminAccessToken;
    if (token == null || _loadingAdminOrders) return;
    setState(() {
      _loadingAdminOrders = true;
      _error = null;
    });
    try {
      final orders = await _api.listAdminOrders(token);
      if (!mounted) return;
      setState(() => _adminOrders = orders);
    } catch (e) {
      if (mounted) setState(() => _error = minamiTrf('Chưa đọc được danh sách đơn: {error}', {'error': e}));
    } finally {
      if (mounted) setState(() => _loadingAdminOrders = false);
    }
  }

  Future<void> _copyRenderCode() async {
    final code = _createdRenderCode;
    if (code == null) return;
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(minamiTr('Đã sao chép mã render — dán gửi khách qua Messenger nhé.'))),
    );
  }

  @override
  void dispose() {
    _notesController.dispose();
    _contactController.dispose();
    _approvalCodeController.dispose();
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

  Future<void> _pickPhoto() async {
    if (_busy) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: minami3DAllowedExtensions,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _error = minamiTr('Không đọc được ảnh. Hãy thử chọn lại tệp.'));
        return;
      }
      final size = await file.length() ?? bytes.length;
      final selected = _SelectedPhoto(
        name: file.name,
        bytes: bytes,
        sizeBytes: size,
      );
      setState(() {
        _primaryPhoto = selected;
        _orderCode = null;
        _error = null;
        _resetGeneratedModel();
        _status = selected.exceedsSoftLimit
            ? minamiTr('Ảnh lớn hơn 20 MB, vượt giới hạn của AI 3D. Hãy nén ảnh xuống dưới 20 MB rồi chọn lại.')
            : minamiTr('Đã chọn ảnh. Ảnh mới chỉ hiển thị trên máy của bạn; hãy nhập link Facebook rồi nhấn “Tạo mô hình 3D” để bắt đầu tải lên và dựng mô hình.');
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = minamiTrf('Không thể mở tệp ảnh: {error}', {'error': e}));
      }
    }
  }

  Future<String> _uploadPhotoIfNeeded({
    required _SelectedPhoto photo,
    required String orderCode,
    required String role,
  }) async {
    if (photo.storageKey != null && photo.storageKey!.isNotEmpty) {
      return photo.storageKey!;
    }
    setState(() {
      photo.uploading = true;
      photo.uploadProgress = 0;
      _status = minamiTr('Đang tải ảnh trực tiếp lên kho lưu trữ…');
    });
    try {
      final storageKey = await _api.directUploadImage(
        orderCode: orderCode,
        approvalCode: _approvalCodeController.text,
        role: role,
        fileName: photo.name,
        bytes: photo.bytes,
        fileSize: photo.sizeBytes,
        onProgress: (value) {
          if (!mounted) return;
          setState(() {
            photo.uploadProgress = value;
            _overallProgress = (value * 0.25).clamp(0, 0.25).toDouble();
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
    // Client-side guard (the server gate is the real protection):
    // no render code -> do not even upload, let alone call Tripo.
    if (_approvalCodeController.text.trim().isEmpty) {
      setState(
        () => _error =
            minamiTr('Bạn chưa nhập mã render. Mỗi mã dùng 1 lần; liên hệ MINAMI qua Facebook để đặt cọc và nhận mã trước khi tạo mô hình.'),
      );
      return;
    }
    if (_api.baseUri == null) {
      setState(() => _error = minamiTr('MINAMI 3D API URL chưa hợp lệ.'));
      return;
    }

    final orderCode = _orderCode ?? generateMinami3DOrderCode();
    setState(() {
      _busy = true;
      _error = null;
      _orderCode = orderCode;
      _overallProgress = 0.02;
      _resetGeneratedModel();
      _status = minamiTr('Đang chuẩn bị liên kết tải ảnh trực tiếp…');
    });

    try {
      final primaryKey = await _uploadPhotoIfNeeded(
        photo: primary,
        orderCode: orderCode,
        role: 'primary',
      );

      if (!mounted) return;
      setState(() {
        _status = minamiTrf('Đang gửi yêu cầu dựng figure 3D ({style}, {height})…', {'style': minamiTr(_style.label), 'height': _height.label});
        _overallProgress = 0.32;
      });

      final created = await _api.generateModel(
        Minami3DGenerateRequest(
          orderCode: orderCode,
          primaryStorageKey: primaryKey,
          height: _height,
          style: _style,
          notes: _notesController.text,
          contactChannel: _contactChannel,
          contactValue: _contactController.text,
          approvalCode: _approvalCodeController.text,
        ),
      );

      if (!mounted) return;
      setState(() {
        _jobId = created.jobId;
        _status = created.message ?? minamiTrf('Đã nhận job {jobId}. Đang dựng mô hình 3D…', {'jobId': created.jobId});
        _overallProgress = created.progress ?? 0.36;
      });
      _applyJobResult(created);

      if (_glbUrl == null) {
        await _pollJob(created.jobId);
      }
      if (mounted && _glbUrl != null) {
        setState(() {
          _status = minamiTr(
              'Preview 3D đã hoàn tất. Bạn có thể xoay duyệt dáng, tải .glb/.obj và gửi mã đơn.');
          _overallProgress = 1.0;
        });
      }
    } catch (e) {
      if (mounted) {
        final detail = e.toString();
        setState(
          () => _error = detail.contains('HTTP 404')
              ? minamiTr('Ảnh đã chọn nhưng máy chủ MINAMI 3D chưa được kết nối nên chưa tải lên/tạo mô hình được. Vui lòng liên hệ MINAMI qua Facebook để được hỗ trợ.')
              : minamiTrf('Không tạo được mô hình: {error}', {'error': e}),
        );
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
        throw Exception(result.error ?? result.message ?? minamiTr('Tác vụ tạo 3D thất bại.'));
      }
      if (mounted) {
        setState(() {
          _status = result.message ??
              minamiTrf('Đang dựng mô hình 3D… ({attempt}/{maxAttempts})', {'attempt': attempt + 1, 'maxAttempts': widget.maxPollAttempts});
          _overallProgress =
              ((_overallProgress ?? 0.36) + 0.005).clamp(0.36, 0.95).toDouble();
        });
      }
    }
    throw Exception(minamiTrf('Đã chờ quá lâu. Mã job: {jobId}. Bạn có thể thử lại sau.', {'jobId': jobId}));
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
        setState(() => _error = minamiTrf('Không mở được tệp .{extension}: {error}', {'extension': extension, 'error': e}));
      }
    }
  }

  Future<void> _openMessenger() async {
    final uri = Uri.parse(_messengerUrl);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (opened) return;
      throw Exception('launch failed');
    } catch (_) {
      await Clipboard.setData(const ClipboardData(text: _messengerUrl));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(minamiTr('Đã sao chép link Messenger: m.me/nhatnguminami'))),
        );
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
          SnackBar(content: Text(minamiTrf('Đã gửi mã đơn {orderCode} đến hệ thống MINAMI 3D.', {'orderCode': orderCode}))),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = minamiTrf('Chưa gửi được thông báo đơn: {error}', {'error': e}));
      }
    } finally {
      if (mounted) {
        setState(() => _notifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context); // Rebuild ngay khi đổi ngôn ngữ.
    final hasModel = _previewUrl != null && _glbUrl != null;
    return Scaffold(
      appBar: AppBar(
        title: const MinamiAppBarTitle('MINAMI 3D STUDIO', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: _brand,
        foregroundColor: Colors.white,
        actions: const [MinamiLanguageSwitcher()],
      ),
      backgroundColor: const Color(0xFFFAF8F6),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          _buildHero(),
          const SizedBox(height: 14),
          _buildPricingCard(),
          const SizedBox(height: 18),
          _sectionTitle(minamiTr('1. Tải một ảnh mẫu duy nhất')),
          const SizedBox(height: 8),
          _buildPhotoSlot(
            title: minamiTr('Một ảnh duy nhất (bắt buộc)'),
            subtitle: minamiTr('Ảnh cá nhân hoặc ảnh cưới của hai người • JPG • PNG • WEBP • tối đa 20 MB'),
            photo: _primaryPhoto,
            buttonKey: const ValueKey('minami-3d-primary-upload'),
          ),
          const SizedBox(height: 12),
          _buildShootingGuide(),
          const SizedBox(height: 20),
          _sectionTitle(minamiTr('2. Thông số figure & liên hệ')),
          const SizedBox(height: 10),
          _buildOptionsCard(),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const ValueKey('minami-3d-generate-btn'),
            onPressed: _busy || _primaryPhoto == null || _primaryPhoto!.exceedsSoftLimit ? null : _generate,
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
            label: Text(_busy ? minamiTr('ĐANG XỬ LÝ…') : minamiTr('TẠO MÔ HÌNH 3D')),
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
            _sectionTitle(minamiTr('3. Xem trước mô hình 3D xoay 360°')),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  SizedBox(
                    height: 340,
                    child: ModelViewer(
                      key: ValueKey(_previewUrl),
                      src: _previewUrl!,
                      alt: minamiTr('Mô hình 3D được tạo từ ảnh của bạn'),
                      autoRotate: true,
                      cameraControls: true,
                      disableZoom: false,
                      backgroundColor: const Color(0xFFF0ECE9),
                    ),
                  ),
                  const Positioned(
                    right: 12,
                    bottom: 10,
                    child: IgnorePointer(
                      child: Text(
                        'MINAMI PREVIEW',
                        style: TextStyle(
                          color: Color(0x8A963D43),
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              minamiTr('Kéo để xoay mô hình 360°, chụm/mở để phóng to hoặc thu nhỏ duyệt dáng.'),
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            const SizedBox(height: 18),
            _sectionTitle(minamiTr('4. Tải file gốc cho chủ shop')),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openDownload(_glbUrl, 'glb'),
                  icon: const Icon(Icons.download),
                  label: Text(minamiTr('Tải GLB gốc')),
                ),
                if (_objUrl != null)
                  OutlinedButton.icon(
                    onPressed: () => _openDownload(_objUrl, 'obj'),
                    icon: const Icon(Icons.download),
                    label: Text(minamiTr('Tải OBJ gốc')),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _note(
              Icons.build_outlined,
              minamiTr('Chủ shop tải .glb/.obj để sửa nhẹ, vá lỗ, chỉnh mặt/tóc, gắn đế và xuất STL trước khi in tượng 1 màu cao cấp.'),
            ),
            const SizedBox(height: 18),
            _buildOrderCard(),
          ],
          const SizedBox(height: 22),
          Center(
            child: Text(
              minamiTr('MINAMI • Học hỏi hôm nay, sáng tạo ngày mai'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.view_in_ar_rounded, color: Colors.white, size: 40),
            const SizedBox(height: 10),
            Text(
              minamiTr('Tạo figure 3D giống người thật'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              minamiTr('Chỉ cần một ảnh cá nhân hoặc ảnh cưới. Xem trước 3D xoay 360° để duyệt dáng, sau đó MINAMI in tượng lưu niệm 1 màu cao cấp: trắng ngọc, đen nhám hoặc vàng đồng. MINAMI không sơn tay/sơn màu chi tiết nên màu tượng là 1 màu đồng nhất, không giống màu thật trong ảnh.'),
              style: const TextStyle(color: Colors.white, height: 1.45),
            ),
          ],
        ),
      );


  Widget _priceRow(String label, String onePerson, String twoPeople, {bool header = false, bool promo = false}) {
    final style = TextStyle(
      fontSize: header ? 12 : 14,
      fontWeight: header || promo ? FontWeight.w800 : FontWeight.w600,
      color: promo ? _brand : _headingColor,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(label, style: style)),
          Expanded(flex: 2, child: Text(onePerson, textAlign: TextAlign.right, style: style)),
          Expanded(flex: 2, child: Text(twoPeople, textAlign: TextAlign.right, style: style)),
        ],
      ),
    );
  }

  Widget _buildPricingCard() => Container(
        key: const ValueKey('minami-3d-pricing-card'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const MinamiLogoMark(size: 34),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    minamiTr('Bảng giá tượng MINAMI 3D'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _headingColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              minamiTr('Tượng lưu niệm 1 màu cao cấp (trắng ngọc/đen nhám/vàng đồng), không sơn tay/sơn màu chi tiết.'),
              style: const TextStyle(fontSize: 13, height: 1.4, color: _noteTextColor),
            ),
            const SizedBox(height: 8),
            _priceRow(minamiTr('Kích thước'), minamiTr('1 người'), minamiTr('2 người/ảnh cưới'), header: true),
            const Divider(height: 1),
            _priceRow('12cm', '¥6.980', '¥9.980'),
            _priceRow('15cm', '¥8.980', '¥13.980'),
            _priceRow('20cm', '¥12.980', '¥19.980'),
            const Divider(height: 1),
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    minamiTr('🎉 Ưu đãi 10 khách đầu tiên'),
                    style: const TextStyle(fontWeight: FontWeight.w800, color: _brand),
                  ),
                  _priceRow(minamiTr('12cm ưu đãi'), '¥4.980', '¥7.980', promo: true),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              minamiTr('Đặt cọc ¥2.000 để nhận mã render, số tiền cọc được trừ vào tổng tiền. Giá chưa gồm phí vận chuyển. Mỗi lần render tốn phí AI nên MINAMI chỉ render sau khi đặt cọc.'),
              style: const TextStyle(fontSize: 13, height: 1.45, color: _noteTextColor),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('minami-3d-pricing-messenger-btn'),
                onPressed: _openMessenger,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0084FF),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.chat_bubble_rounded),
                label: Text(minamiTr('Nhắn Messenger đặt cọc ¥2.000')),
              ),
            ),
          ],
        ),
      );

  Widget _buildPhotoSlot({
    required String title,
    required String subtitle,
    required _SelectedPhoto? photo,
    required Key buttonKey,
  }) {
    final progress = photo?.uploadProgress;
    return InkWell(
      key: buttonKey,
      onTap: _pickPhoto,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        constraints: const BoxConstraints(minHeight: 170),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: photo == null ? _brand.withValues(alpha: 0.45) : _borderColor,
            width: photo == null ? 1.4 : 1,
          ),
        ),
        child: photo == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 40,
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
                              photo.exceedsSoftLimit
                                  ? minamiTrf('{size} MB • Vượt giới hạn 20 MB', {'size': formatFileSizeMb(photo.sizeBytes)})
                                  : '${formatFileSizeMb(photo.sizeBytes)} MB',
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
                          ? minamiTrf('Đã upload trực tiếp (100%) • {storageKey}', {'storageKey': photo.storageKey})
                          : minamiTrf('Đang tải trực tiếp: {percent}%', {'percent': ((progress ?? 0) * 100).round()}),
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
                        onPressed: _busy ? null : _pickPhoto,
                        icon: const Icon(Icons.change_circle_outlined, size: 18),
                        label: Text(minamiTr('Đổi ảnh')),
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
            Row(
              children: [
                const Icon(Icons.camera_alt_outlined, size: 18, color: _brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    minamiTr('Hướng dẫn chụp để giống người thật nhất'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: _headingColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _note(Icons.check_circle_outline, minamiTr('Một ảnh rõ nét, thấy rõ khuôn mặt và toàn bộ trang phục; ảnh cưới hai người vẫn dùng được.')),
            const SizedBox(height: 5),
            _note(Icons.check_circle_outline, minamiTr('Ánh sáng đều, nền đơn giản (tường trơn càng tốt).')),
            const SizedBox(height: 5),
            _note(Icons.check_circle_outline, minamiTr('Không đeo kính râm; tóc và váy/áo không che mất khuôn mặt.')),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                minamiTr('Lưu ý: Bản preview 3D tự động chỉ dùng để duyệt dáng tổng thể, không phải màu tượng thật. Tượng hoàn thiện là 1 màu cao cấp (trắng ngọc/đen nhám/vàng đồng), không sơn tay/sơn màu chi tiết; MINAMI tinh chỉnh mặt/tóc/đế trước khi in.'),
                style: const TextStyle(fontSize: 12, height: 1.45, color: _headingColor, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 6),
            _note(
              Icons.lock_outline,
              minamiTr('Ảnh được tải trực tiếp qua link ký bảo mật (không gửi base64 qua server). Chỉ tải ảnh của bạn hoặc người đã đồng ý.'),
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
            Text(minamiTr('Chiều cao figure'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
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
            Text(minamiTr('Phong cách dựng hình'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: Minami3DStyle.values.map((item) {
                return ChoiceChip(
                  label: Text(minamiTr(item.label)),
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
              decoration: InputDecoration(
                labelText: minamiTr('Ghi chú (tùy chọn)'),
                hintText: minamiTr('Ví dụ: chọn màu tượng trắng ngọc/đen nhám/vàng đồng, kiểu đế tròn, dáng đứng…'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('minami-3d-contact-value'),
              controller: _contactController,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: minamiTr('Link Facebook liên hệ'),
                hintText: minamiTr('Dán link trang cá nhân hoặc Messenger của bạn'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _borderColor),
              ),
              child: Text(
                minamiTr('Tượng lưu niệm 1 màu cao cấp (trắng ngọc/đen nhám/vàng đồng), không sơn tay/sơn màu chi tiết. Đặt cọc ¥2.000 (trừ vào tổng tiền, chưa gồm ship) để nhận mã render. Mỗi lần render tốn phí AI nên MINAMI chỉ render sau khi đặt cọc; mỗi mã dùng cho 1 lần render.'),
                style: const TextStyle(fontSize: 12, height: 1.45, color: _headingColor),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('minami-3d-messenger-btn'),
                onPressed: _openMessenger,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0084FF),
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.chat_bubble_rounded),
                label: Text(minamiTr('Nhắn Messenger cho MINAMI để đặt cọc')),
              ),
            ),
            const SizedBox(height: 12),
            if (_isRenderAdmin) ...[
              const SizedBox(height: 12),
              Container(
                key: const ValueKey('minami-3d-admin-code-card'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      minamiTr('Dành riêng cho admin MINAMI'),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      minamiTr('Khách đặt cọc xong thì bấm tạo mã, sao chép gửi khách qua Messenger. Mỗi mã chỉ render được đúng 1 lần thành công.'),
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('minami-3d-admin-create-code-btn'),
                        onPressed: _creatingRenderCode ? null : _createRenderCode,
                        icon: _creatingRenderCode
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.vpn_key_rounded),
                        label: Text(_creatingRenderCode ? minamiTr('Đang tạo mã…') : minamiTr('Tạo mã render cho khách')),
                      ),
                    ),
                    if (_createdRenderCode != null) ...[
                      const SizedBox(height: 10),
                      SelectableText(
                        _createdRenderCode!,
                        key: const ValueKey('minami-3d-admin-created-code'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const ValueKey('minami-3d-admin-copy-code-btn'),
                        onPressed: _copyRenderCode,
                        icon: const Icon(Icons.copy_rounded),
                        label: Text(minamiTr('Sao chép mã gửi Messenger')),
                      ),
                    ],
                  ],
                ),
              ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Text(
                      minamiTr('Đơn khách đã đặt'),
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      minamiTr('Mỗi khách gửi đơn, hệ thống ghi mã đơn vào sổ này để admin đối chiếu và xử lý.'),
                      style: const TextStyle(fontSize: 12, height: 1.4),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const ValueKey('minami-3d-admin-load-orders-btn'),
                        onPressed: _loadingAdminOrders ? null : _loadAdminOrders,
                        icon: _loadingAdminOrders
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.receipt_long_rounded),
                        label: Text(
                          _loadingAdminOrders ? minamiTr('Đang tải đơn…') : minamiTr('Xem đơn gần nhất'),
                        ),
                      ),
                    ),
                    if (_adminOrders != null) ...[
                      const SizedBox(height: 10),
                      if (_adminOrders!.isEmpty)
                        Text(
                          minamiTr('Chưa có đơn nào được ghi.'),
                          style: const TextStyle(fontSize: 12),
                        )
                      else
                        ..._adminOrders!.take(10).map(
                          (order) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: SelectableText(
                              '${order['order_code'] ?? ''} • ${order['status'] ?? 'new'}'
                              '${(order['contact_value'] ?? '').toString().isEmpty ? '' : ' • ${order['contact_value']}'}',
                              style: const TextStyle(fontSize: 12.5, height: 1.4),
                            ),
                          ),
                        ),
                    ],
            ],
            TextField(
              key: const ValueKey('minami-3d-approval-code'),
              controller: _approvalCodeController,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: minamiTr('Mã xác nhận render (sau đặt cọc)'),
                hintText: minamiTr('Nhập mã MINAMI gửi qua Facebook'),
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
            _sectionTitle(minamiTr('5. Gửi mã đơn cho MINAMI')),
            const SizedBox(height: 8),
            SelectableText(
              _orderCode ?? '',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: _brand),
            ),
            const SizedBox(height: 6),
            Text(
              minamiTrf('Chiều cao: {height} • Phong cách: {style}', {'height': _height.label, 'style': minamiTr(_style.label)}),
              style: const TextStyle(fontSize: 13, color: _noteTextColor),
            ),
            if (_primaryPhoto?.storageKey != null) ...[
              const SizedBox(height: 4),
              SelectableText(
                'storage_key: ${_primaryPhoto!.storageKey}',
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
                      ? minamiTr('ĐANG GỬI…')
                      : (_orderSent ? minamiTr('ĐÃ GỬI MÃ ĐƠN (GỬI LẠI)') : minamiTr('GỬI MÃ ĐƠN VỀ HỆ THỐNG')),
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
