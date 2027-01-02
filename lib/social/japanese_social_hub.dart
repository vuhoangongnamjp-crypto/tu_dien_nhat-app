import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';
import 'package:url_launcher/url_launcher.dart';

import '../user_account_auth.dart';
import 'supabase_social_service.dart';
import 'minami_profile_page.dart';
import 'minami_browser_info.dart';
import 'minami_facebook_login_button.dart';
import '../widgets/minami_logo_mark.dart';

// ============================================================
// ĐĂNG NHẬP / ĐĂNG KÝ CỘNG ĐỒNG
// ============================================================

class SocialAuthDialog extends StatefulWidget {
  final bool startWithSignUp;

  /// When true, show the Google sign-in entry used by MINAMI RPG.
  /// Other MINAMI account entry points keep their existing login methods.
  final bool googleOnly;

  /// Override Facebook/Instagram webview detection (used in tests).
  final bool? socialInAppBrowser;

  const SocialAuthDialog({
    super.key,
    this.startWithSignUp = false,
    this.socialInAppBrowser,
    this.googleOnly = false,
  });

  @override
  State<SocialAuthDialog> createState() => _SocialAuthDialogState();
}

class _SocialAuthDialogState extends State<SocialAuthDialog> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  String _jlptLevel = 'N5';
  bool _isSignUp = false;
  bool _loading = false;
  String? _error;
  String? _notice;

  bool get _inAppBrowser =>
      widget.socialInAppBrowser ?? isMinamiSocialInAppBrowser;

  @override
  void initState() {
    super.initState();
    _isSignUp = widget.startWithSignUp;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    if (_emailCtrl.text.trim().isEmpty || _passCtrl.text.isEmpty) {
      setState(() => _error = 'Vui lòng nhập email và mật khẩu.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _notice = null;
    });

    try {
      if (_isSignUp) {
        final hasSession =
            await SupabaseSocialService.instance.signUpWithEmail(
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
          displayName: _nameCtrl.text.trim().isEmpty
              ? 'Học viên JLPT'
              : _nameCtrl.text.trim(),
          jlptLevel: _jlptLevel,
        );
        if (!hasSession) {
          // Email confirmation required by server config: keep the dialog
          // open in sign-in mode with clear return guidance instead of
          // pretending the member is signed in.
          if (mounted) {
            setState(() {
              _isSignUp = false;
              _notice =
                  'Đã tạo tài khoản. MINAMI đã gửi email xác nhận — mở hộp thư, bấm link xác nhận rồi quay lại đây đăng nhập bằng Email. Bạn không cần rời khỏi trang này lâu đâu.';
            });
          }
          return;
        }
      } else {
        await SupabaseSocialService.instance.signInWithEmail(
          _emailCtrl.text.trim(),
          _passCtrl.text,
        );
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() =>
            _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _oauth(OAuthProvider provider) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await SupabaseSocialService.instance.signInWithOAuth(provider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildGoogleOnlyDialog(User? user) {
    return AlertDialog(
      title: const Text('Đăng nhập MINAMI RPG'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Dùng tài khoản Google để đăng nhập hoặc tạo tài khoản thành viên mới. '
              'Bạn không cần tạo mật khẩu email riêng.',
            ),
            if (_inAppBrowser) ...[
              const SizedBox(height: 12),
              const Text(
                'Bạn đang mở MINAMI trong trình duyệt Facebook/Instagram. '
                'Hãy thử Google; nếu trình duyệt chặn đăng nhập, nhấn dấu ⋯ '
                'và chọn “Mở trong Safari” hoặc “Mở trong Chrome”.',
                style: TextStyle(color: Colors.deepOrange),
              ),
            ],
            if (!SupabaseSocialService.isConfigured)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Dịch vụ đăng nhập MINAMI chưa được cấu hình.',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            if (user != null) ...[
              const SizedBox(height: 12),
              Text('Đã đăng nhập: ${user.email ?? user.id}'),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _loading
                    ? null
                    : () async {
                        await SupabaseSocialService.instance.signOut();
                        if (mounted) setState(() {});
                      },
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất tài khoản này'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
            if (user == null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _loading || !SupabaseSocialService.isConfigured
                    ? null
                    : () => _oauth(OAuthProvider.google),
                icon: const Icon(Icons.g_mobiledata, size: 26),
                label: Text(
                  _loading ? 'Đang kết nối Google…' : 'Tiếp tục với Google',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Đóng'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseSocialService.instance.currentUser;
    if (widget.googleOnly) return _buildGoogleOnlyDialog(user);

    return AlertDialog(
      title: Text(
        user != null
            ? 'Tài khoản cộng đồng'
            : (_isSignUp ? 'Đăng ký tài khoản' : 'Đăng nhập cộng đồng'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_inAppBrowser) ...[
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.14),
                  border: Border.all(color: Colors.amber.shade700),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đăng nhập Google hoặc Email ngay tại đây',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Bạn đang mở MINAMI từ Facebook: bấm Đăng nhập Google ở dưới để thử ngay, hoặc tạo tài khoản/đăng nhập bằng Email tại đây — không cần qua trình duyệt ngoài. Nếu Google báo lỗi, dùng Email ngay tại chỗ. Đăng nhập Facebook sắp mở.',
                    ),
                  ],
                ),
              ),
            ],
            if (!SupabaseSocialService.isConfigured)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Chưa cấu hình SUPABASE_URL / SUPABASE_ANON_KEY.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
            if (user != null) ...[
              Text('Đã đăng nhập: ${user.email ?? user.id}'),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () async {
                  await SupabaseSocialService.instance.signOut();
                  if (context.mounted) {
                    Navigator.of(context).pop(true);
                  }
                },
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất'),
              ),
            ] else ...[
              if (_isSignUp) ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tên hiển thị',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _jlptLevel,
                  decoration: const InputDecoration(
                    labelText: 'Cấp độ JLPT',
                  ),
                  items: const ['N5', 'N4', 'N3', 'N2', 'N1']
                      .map(
                        (lv) => DropdownMenuItem(
                          value: lv,
                          child: Text(lv),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    setState(() => _jlptLevel = v ?? 'N5');
                  },
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                key: const Key('auth-email-field'),
                controller: _emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'ban@example.com',
                  prefixIcon: Icon(Icons.email_rounded),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('auth-password-field'),
                controller: _passCtrl,
                decoration: InputDecoration(
                  labelText: 'Mật khẩu',
                  hintText:
                      _isSignUp ? 'Ít nhất 6 ký tự' : 'Mật khẩu của bạn',
                  prefixIcon: const Icon(Icons.lock_rounded),
                  border: const OutlineInputBorder(),
                ),
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) {
                  if (!_loading) _submitEmail();
                },
              ),
              if (_notice != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.12),
                    border: Border.all(color: Colors.green.shade700),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(_notice!),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('auth-email-submit-button'),
                onPressed: _loading ? null : _submitEmail,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: Icon(
                  _isSignUp
                      ? Icons.person_add_alt_1_rounded
                      : Icons.login_rounded,
                ),
                label: Text(
                  _loading
                      ? 'Đang xử lý...'
                      : (_isSignUp
                          ? 'Tạo tài khoản bằng Email'
                          : 'Đăng nhập bằng Email'),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('auth-toggle-signup-button'),
                onPressed: _loading
                    ? null
                    : () => setState(() {
                          _isSignUp = !_isSignUp;
                          _error = null;
                          _notice = null;
                        }),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  _isSignUp
                      ? 'Đã có tài khoản? Đăng nhập'
                      : 'Chưa có tài khoản? Tạo tài khoản',
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const Divider(),
              if (_inAppBrowser)
                OutlinedButton.icon(
                  key: const Key('auth-google-button'),
                  onPressed:
                      _loading ? null : () => _oauth(OAuthProvider.google),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.g_mobiledata, size: 24),
                  label: const Text(
                    'Đăng nhập Google',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                )
              else
                FilledButton.icon(
                  onPressed:
                      _loading ? null : () => _oauth(OAuthProvider.google),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.g_mobiledata, size: 26),
                  label: const Text(
                    'Đăng nhập Google',
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              const SizedBox(height: 8),
              MinamiFacebookLoginButton(
                loading: _loading,
                onPressed: _loading ? null : () => _oauth(OAuthProvider.facebook),
              ),
              const SizedBox(height: 8),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Đóng'),
        ),
      ],
    );
  }
}

// ============================================================
// TRANG CỘNG ĐỒNG MINAMI
// ============================================================

class JapaneseSocialHub extends StatefulWidget {
  const JapaneseSocialHub({super.key, this.initialTab = 0});

  /// Tab mở đầu: 0 Bảng tin, 1 Thành viên, 2 Tìm quanh đây,
  /// 3 Bạn bè, 4 Tin nhắn (chat).
  final int initialTab;

  static const int tabFeed = 0;
  static const int tabMembers = 1;
  static const int tabNearby = 2;
  static const int tabFriends = 3;
  static const int tabChat = 4;

  @override
  State<JapaneseSocialHub> createState() => _JapaneseSocialHubState();
}

class _JapaneseSocialHubState extends State<JapaneseSocialHub>
    with SingleTickerProviderStateMixin {
  final Set<String> _reportedPosts = <String>{};
  final Set<String> _blockedAuthors = <String>{};

  UserAccountProfile? _localAccount;

  String _levelFilter = 'ALL';
  String _tag = 'N5';

  late final TabController _tabController = TabController(
    length: 5,
    vsync: this,
    initialIndex: widget.initialTab.clamp(0, 4),
  );

  final _postCtrl = TextEditingController();
  final _imgUrlCtrl = TextEditingController();
  final _docUrlCtrl = TextEditingController();
  final _docNameCtrl = TextEditingController();
  final _chatCtrl = TextEditingController();

  final List<fp.PlatformFile> _selectedImages = [];
  final List<fp.PlatformFile> _selectedVideos = [];
  final List<fp.PlatformFile> _selectedDocuments = [];

  List<Map<String, dynamic>> _posts = [];
  List<Map<String, dynamic>> _profiles = [];
  List<Map<String, dynamic>> _friendships = [];
  List<Map<String, dynamic>> _nearbyProfiles = [];
  bool _findingNearby = false;

  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _unreadSubscription;
  final Set<String> _knownUnreadMessageIds = <String>{};
  String? _lastAuthUserId;
  int _unreadCount = 0;
  bool _hasUnreadInitialSnapshot = false;
  int _reloadRequestId = 0;

  String? _selectedPeerId;
  String? _selectedPeerName;

  bool _loading = false;
  bool _uploading = false;

  // ----------------------------------------------------------
  // KHỞI TẠO
  // ----------------------------------------------------------

  @override
  void initState() {
    super.initState();
    _loadLocalAccount();

    final service = SupabaseSocialService.instance;
    _lastAuthUserId = service.currentUser?.id;

    _authSubscription = service.authStateChanges?.listen((authState) {
      final nextUserId = authState.session?.user.id;
      if (nextUserId == _lastAuthUserId) return;

      _lastAuthUserId = nextUserId;
      _startUnreadWatcher();
      _reloadAll();
    });

    _reloadAll();
    _startUnreadWatcher();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _unreadSubscription?.cancel();
    _tabController.dispose();
    _postCtrl.dispose();
    _imgUrlCtrl.dispose();
    _docUrlCtrl.dispose();
    _docNameCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  void _startUnreadWatcher() {
    _unreadSubscription?.cancel();
    _unreadSubscription = null;
    _knownUnreadMessageIds.clear();
    _hasUnreadInitialSnapshot = false;

    final service = SupabaseSocialService.instance;

    if (service.currentUser == null) {
      if (mounted) setState(() => _unreadCount = 0);
      return;
    }

    _unreadSubscription = service.watchUnreadMessages().listen(
      (rows) {
        if (!mounted) return;

        final currentIds = rows
            .map((row) => row['id']?.toString())
            .whereType<String>()
            .toSet();

        if (!_hasUnreadInitialSnapshot) {
          _hasUnreadInitialSnapshot = true;
          _knownUnreadMessageIds.addAll(currentIds);

          setState(() => _unreadCount = currentIds.length);
          return;
        }

        final newMessages = rows.where((row) {
          final id = row['id']?.toString();
          return id != null && !_knownUnreadMessageIds.contains(id);
        }).toList();

        _knownUnreadMessageIds.addAll(currentIds);

        if (_knownUnreadMessageIds.length > 5000) {
          _knownUnreadMessageIds
            ..clear()
            ..addAll(currentIds);
        }

        setState(() => _unreadCount = currentIds.length);

        for (final message in newMessages) {
          final senderId = message['sender_id']?.toString();
          if (senderId == null) continue;

          final isCurrentChat =
              _tabController.index == 4 && _selectedPeerId == senderId;

          if (isCurrentChat) {
            service.markMessagesRead(senderId).catchError((error) {
              debugPrint('MINAMI mark read error: $error');
              return 0;
            });
          } else {
            final sender = _profiles.firstWhere(
              (profile) => profile['id']?.toString() == senderId,
              orElse: () => <String, dynamic>{},
            );
            final senderName =
                (sender['display_name'] ?? 'Thành viên').toString();

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Tin nhắn mới từ $senderName'),
                duration: const Duration(seconds: 4),
                action: SnackBarAction(
                  label: 'Xem',
                  onPressed: () {
                    setState(() {
                      _selectedPeerId = senderId;
                      _selectedPeerName = senderName;
                    });
                    _tabController.animateTo(4);
                    service.markMessagesRead(senderId).catchError((error) {
                      debugPrint('MINAMI mark read error: $error');
                      return 0;
                    });
                  },
                ),
              ),
            );
          }
        }
      },
      onError: (error) {
        debugPrint('MINAMI unread stream error: $error');
      },
    );
  }

  Future<void> _loadLocalAccount() async {
    try {
      final acc = await AccountStore.loadProfile();

      if (!mounted) return;

      setState(() {
        _localAccount = acc;
      });
    } catch (_) {}
  }

  Future<void> _reloadAll() async {
    if (!mounted) return;

    final requestId = ++_reloadRequestId;
    final service = SupabaseSocialService.instance;
    final userId = service.currentUser?.id;

    if (userId == null) {
      setState(() {
        _posts = [];
        _profiles = [];
        _friendships = [];
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);

    List<Map<String, dynamic>>? posts;
    List<Map<String, dynamic>>? profiles;
    List<Map<String, dynamic>>? friendships;
    final errors = <String>[];

    Future<void> loadPosts() async {
      try {
        posts = await service.fetchPosts();
      } catch (e) {
        errors.add('bài viết: $e');
      }
    }

    Future<void> loadProfiles() async {
      try {
        profiles = await service.fetchProfiles();
      } catch (e) {
        errors.add('thành viên: $e');
      }
    }

    Future<void> loadFriendships() async {
      try {
        friendships = await service.fetchFriendships();
      } catch (e) {
        errors.add('bạn bè: $e');
      }
    }

    await Future.wait([
      loadPosts(),
      loadProfiles(),
      loadFriendships(),
    ]);

    if (!mounted ||
        requestId != _reloadRequestId ||
        service.currentUser?.id != userId) {
      return;
    }

    setState(() {
      if (posts != null) _posts = posts!;
      if (profiles != null) _profiles = profiles!;
      if (friendships != null) _friendships = friendships!;
      _loading = false;
    });

    if (errors.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Một số dữ liệu chưa tải được: ${errors.join('; ')}'),
        ),
      );
    }
  }

  // ----------------------------------------------------------
  // CHỌN NHIỀU ẢNH / VIDEO / TÀI LIỆU
  // ----------------------------------------------------------

  Future<void> _pickImages() async {
    try {
      final files = await fp.FilePicker.pickFiles(
        type: fp.FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'gif'],
      );
      if (files.isEmpty) return;
      for (final file in files) {
        final size = await file.length();
        if (size == null || size == 0) continue;
        if (size > 15 * 1024 * 1024) {
          throw Exception('Ảnh ${file.name} vượt quá 15 MB.');
        }
      }
      if (!mounted) return;
      setState(() {
        for (final file in files) {
          if (!_selectedImages.any((item) => item.name == file.name)) {
            _selectedImages.add(file);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi chọn ảnh: $e')),
      );
    }
  }

  Future<void> _pickVideos() async {
    try {
      final files = await fp.FilePicker.pickFiles(
        type: fp.FileType.custom,
        allowedExtensions: ['mp4', 'mov', 'webm', 'm4v'],
      );
      if (files.isEmpty) return;
      for (final file in files) {
        final size = await file.length();
        if (size == null || size == 0) continue;
        if (size > 50 * 1024 * 1024) {
          throw Exception('Video ${file.name} vượt quá 50 MB.');
        }
      }
      if (!mounted) return;
      setState(() {
        for (final file in files) {
          if (!_selectedVideos.any((item) => item.name == file.name)) {
            _selectedVideos.add(file);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi chọn video: $e')),
      );
    }
  }

  Future<void> _pickDocuments() async {
    try {
      final files = await fp.FilePicker.pickFiles(
        type: fp.FileType.custom,
        allowedExtensions: [
          'pdf',
          'doc',
          'docx',
          'xls',
          'xlsx',
          'ppt',
          'pptx',
          'txt',
          'csv',
          'zip',
        ],
      );
      if (files.isEmpty) return;
      for (final file in files) {
        final size = await file.length();
        if (size == null || size == 0) continue;
        if (size > 30 * 1024 * 1024) {
          throw Exception('Tài liệu ${file.name} vượt quá 30 MB.');
        }
      }
      if (!mounted) return;
      setState(() {
        for (final file in files) {
          if (!_selectedDocuments.any((item) => item.name == file.name)) {
            _selectedDocuments.add(file);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi chọn tài liệu: $e')),
      );
    }
  }

  Future<void> _publishPost() async {
    if (_uploading) return;

    final user = SupabaseSocialService.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn cần đăng nhập trước khi đăng bài.')),
      );
      return;
    }

    final hasAttachments = _selectedImages.isNotEmpty ||
        _selectedVideos.isNotEmpty ||
        _selectedDocuments.isNotEmpty ||
        _imgUrlCtrl.text.trim().isNotEmpty ||
        _docUrlCtrl.text.trim().isNotEmpty;

    if (_postCtrl.text.trim().isEmpty && !hasAttachments) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hãy nhập nội dung hoặc đính kèm file.')),
      );
      return;
    }

    setState(() => _uploading = true);

    try {
      final service = SupabaseSocialService.instance;
      final List<Map<String, dynamic>> attachments = [];

      Future<void> uploadGroup(
        List<fp.PlatformFile> files,
        String type,
        String folder,
      ) async {
        for (final file in files) {
          final url = await service.uploadFile(
            bytes: await file.readAsBytes(),
            fileName: file.name,
            folder: folder,
          );
          attachments.add({
            'type': type,
            'url': url,
            'name': file.name,
            'size': await file.length(),
          });
        }
      }

      await uploadGroup(_selectedImages, 'image', 'images');
      await uploadGroup(_selectedVideos, 'video', 'videos');
      await uploadGroup(_selectedDocuments, 'document', 'documents');

      final externalImage = _imgUrlCtrl.text.trim();
      if (externalImage.isNotEmpty) {
        attachments.add({
          'type': 'image',
          'url': externalImage,
          'name': 'Ảnh từ liên kết',
        });
      }

      final externalDocument = _docUrlCtrl.text.trim();
      if (externalDocument.isNotEmpty) {
        attachments.add({
          'type': 'document',
          'url': externalDocument,
          'name': _docNameCtrl.text.trim().isEmpty
              ? 'Tài liệu'
              : _docNameCtrl.text.trim(),
        });
      }

      final firstImage = attachments.where((a) => a['type'] == 'image');
      final firstDocument = attachments.where((a) => a['type'] == 'document');

      await service.createPost(
        content: _postCtrl.text.trim(),
        jlptTag: _tag,
        imageUrl: firstImage.isEmpty ? null : firstImage.first['url'] as String,
        docUrl:
            firstDocument.isEmpty ? null : firstDocument.first['url'] as String,
        docName: firstDocument.isEmpty
            ? null
            : firstDocument.first['name'] as String,
        attachments: attachments,
      );

      if (!mounted) return;
      _postCtrl.clear();
      _imgUrlCtrl.clear();
      _docUrlCtrl.clear();
      _docNameCtrl.clear();
      setState(() {
        _selectedImages.clear();
        _selectedVideos.clear();
        _selectedDocuments.clear();
      });

      await _reloadAll();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đăng bài thành công!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể đăng bài: $e')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Widget _buildSelectedFiles() {
    final entries = <({fp.PlatformFile file, String type})>[
      for (final file in _selectedImages) (file: file, type: 'Ảnh'),
      for (final file in _selectedVideos) (file: file, type: 'Video'),
      for (final file in _selectedDocuments) (file: file, type: 'Tài liệu'),
    ];

    if (entries.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: entries.map((entry) {
          final list = entry.type == 'Ảnh'
              ? _selectedImages
              : entry.type == 'Video'
                  ? _selectedVideos
                  : _selectedDocuments;
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              entry.type == 'Ảnh'
                  ? Icons.image
                  : entry.type == 'Video'
                      ? Icons.videocam
                      : Icons.insert_drive_file,
            ),
            title: Text(entry.file.name,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(entry.type),
            trailing: IconButton(
              tooltip: 'Bỏ file',
              onPressed: _uploading
                  ? null
                  : () => setState(() => list.remove(entry.file)),
              icon: const Icon(Icons.close),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ----------------------------------------------------------
  // GIAO DIỆN CHÍNH
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: SupabaseSocialService.instance.authStateChanges,
      builder: (context, snapshot) {
        final user = SupabaseSocialService.instance.currentUser;

        final bodyContent = Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF963D43),
                        Color(0xFFC75B60),
                        Color(0xFFD9867F),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF963D43).withValues(alpha: 0.18),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Image.asset(
                          'assets/images/nhatnguminami_logo.webp',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return const Icon(
                              Icons.language_rounded,
                              color: Colors.white,
                              size: 29,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'MINAMI',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Kết nối · Chia sẻ · Cùng học tiếng Nhật',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              user != null
                                  ? 'Xin chào ${user.email ?? 'thành viên MINAMI'}'
                                  : 'Cộng đồng học tiếng Nhật dành cho bạn',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: user != null ? 'Tài khoản' : 'Đăng nhập',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          if (user != null) {
                            await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => const MinamiProfilePage(),
                            ));
                          } else {
                            await showDialog<bool>(
                              context: context,
                              builder: (_) => const SocialAuthDialog(),
                            );
                          }
                          if (!mounted) return;
                          setState(() {});
                          await _reloadAll();
                        },
                        icon: Icon(
                          user != null
                              ? Icons.person_rounded
                              : Icons.login_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFDFC),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: const Color(0xFFE9E1DE),
                    ),
                  ),
                  child: TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      indicatorSize: TabBarIndicatorSize.tab,
                      dividerColor: Colors.transparent,
                      indicator: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      labelColor: Colors.white,
                      unselectedLabelColor:
                          Theme.of(context).colorScheme.onSurfaceVariant,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      tabs: [
                        const Tab(
                          icon: Icon(Icons.dynamic_feed_rounded, size: 19),
                          text: 'Bảng tin',
                        ),
                        const Tab(
                          icon: Icon(Icons.people_alt_rounded, size: 19),
                          text: 'Thành viên',
                        ),
                        const Tab(
                          icon: Icon(Icons.location_on_rounded, size: 19),
                          text: 'Tìm quanh đây',
                        ),
                        const Tab(
                          icon: Icon(Icons.people_alt_outlined, size: 19),
                          text: 'Bạn bè',
                        ),
                        Tab(
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(Icons.chat_bubble_rounded, size: 19),
                              if (_unreadCount > 0)
                                Positioned(
                                  right: -11,
                                  top: -8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 17,
                                      minHeight: 17,
                                    ),
                                    child: Text(
                                      _unreadCount > 99
                                          ? '99+'
                                          : '$_unreadCount',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          text: 'Tin nhắn',
                        ),
                      ]),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildFeedTab(),
                    _buildMembersTab(),
                    _buildNearbyTab(),
                    _buildFriendsTab(),
                    _buildChatTab(),
                  ],
                ),
              ),
            ],
          ),
        );

        final hasScaffold = Scaffold.maybeOf(context) != null;

        if (hasScaffold) return bodyContent;

        return Scaffold(
          appBar: AppBar(
            title: const MinamiAppBarTitle('Cộng đồng học tiếng Nhật'),
            backgroundColor: const Color(0xFF963D43),
            foregroundColor: Colors.white,
          ),
          body: bodyContent,
        );
      },
    );
  }

  // ----------------------------------------------------------
  // BẢNG TIN
  // ----------------------------------------------------------

  Widget _buildFeedTab() {
    final visiblePosts = _posts.where((post) {
      final id = (post['id'] ?? '').toString();
      final author = (post['author_id'] ?? '').toString();

      return !_reportedPosts.contains(id) && !_blockedAuthors.contains(author);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildRulesBanner(),
        Card(
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 4),
          color: const Color(0xFFFFFDFC),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE9E1DE)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Chia sẻ với cộng đồng',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                TextField(
                  controller: _postCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText:
                        'Chia sẻ ghi chép, Kanji, câu hỏi học tiếng Nhật...',
                    filled: true,
                    fillColor: const Color(0xFFFFFDFC),
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFFE9E1DE),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFFE9E1DE),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFF963D43),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    const Text('Trình độ: '),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _tag,
                      items: const [
                        'N5',
                        'N4',
                        'N3',
                        'N2',
                        'N1',
                        'LIFE',
                        'GENERAL',
                      ]
                          .map(
                            (tag) => DropdownMenuItem(
                              value: tag,
                              child: Text(tag),
                            ),
                          )
                          .toList(),
                      onChanged: _uploading
                          ? null
                          : (value) {
                              setState(() => _tag = value ?? 'N5');
                            },
                    ),
                  ],
                ),

                const Divider(),

                // ĐÍNH KÈM NHIỀU LOẠI FILE TRONG CÙNG MỘT BÀI
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7F6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: const Color(0xFFEBD2D1),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ĐÍNH KÈM ẢNH, VIDEO HOẶC TÀI LIỆU',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _uploading ? null : _pickImages,
                            icon: const Icon(Icons.add_photo_alternate),
                            label: const Text('Chọn ảnh'),
                          ),
                          ElevatedButton.icon(
                            onPressed: _uploading ? null : _pickVideos,
                            icon: const Icon(Icons.video_library),
                            label: const Text('Chọn video'),
                          ),
                          ElevatedButton.icon(
                            onPressed: _uploading ? null : _pickDocuments,
                            icon: const Icon(Icons.attach_file),
                            label: const Text('Chọn tài liệu'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                _buildSelectedFiles(),

                // LINK FILE CŨ NẾU MUỐN DÙNG
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text(
                    'Hoặc nhập đường dẫn ảnh / tài liệu',
                    style: TextStyle(fontSize: 13),
                  ),
                  children: [
                    TextField(
                      controller: _imgUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Link ảnh',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _docNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên tài liệu',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _docUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Link tài liệu',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: _uploading ? null : _publishPost,
                    icon: _uploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.send),
                    label: Text(
                      _uploading ? 'Đang tải tệp lên...' : 'Đăng bài',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Bài viết cộng đồng',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tải lại',
              onPressed: _reloadAll,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          )
        else if (visiblePosts.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('Chưa có bài đăng nào.'),
            ),
          )
        else
          ...visiblePosts.map(_buildPostCard),
      ],
    );
  }

  // ----------------------------------------------------------
  // THẺ BÀI VIẾT
  // ----------------------------------------------------------

  Widget _buildPostCard(Map<String, dynamic> post) {
    final content = (post['content'] ?? '').toString();
    final imageUrl = (post['image_url'] ?? '').toString();
    final docUrl = (post['doc_url'] ?? '').toString();
    final docName = (post['doc_name'] ?? 'Tài liệu').toString();
    final rawAttachments = post['attachments'];
    final attachments = <Map<String, dynamic>>[];
    if (rawAttachments is List) {
      for (final item in rawAttachments) {
        if (item is Map) {
          attachments.add(Map<String, dynamic>.from(item));
        }
      }
    }
    // Hỗ trợ các bài cũ trước khi có trường attachments.
    if (attachments.isEmpty && imageUrl.isNotEmpty) {
      attachments.add({'type': 'image', 'url': imageUrl, 'name': 'Ảnh'});
    }
    if (attachments.every((item) => item['type'] != 'document') &&
        docUrl.isNotEmpty) {
      attachments.add({
        'type': 'document',
        'url': docUrl,
        'name': docName,
      });
    }

    return Card(
      elevation: 1,
      color: const Color(0xFFFFFDFC),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE9E1DE)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFF7E8E7),
                  foregroundColor: Color(0xFF963D43),
                  child: Icon(Icons.person),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Thành viên • ${post['jlpt_tag'] ?? 'JLPT'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Báo cáo / Chặn',
                  onPressed: () => _showReportBlockMenu(post),
                  icon: const Icon(Icons.more_vert),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (content.isNotEmpty)
              Text(
                content,
                style: const TextStyle(fontSize: 15),
              ),
            if (attachments.isNotEmpty) ...[
              const SizedBox(height: 10),
              ...attachments.map(_buildPostAttachment),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPostAttachment(Map<String, dynamic> attachment) {
    final type = (attachment['type'] ?? '').toString();
    final url = (attachment['url'] ?? '').toString();
    final name = (attachment['name'] ?? 'Tệp đính kèm').toString();

    if (url.isEmpty) return const SizedBox.shrink();

    if (type == 'image') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            url,
            width: double.infinity,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Không thể hiển thị ảnh.'),
            ),
          ),
        ),
      );
    }

    if (type == 'video') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SocialVideoPreview(url: url, name: name),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () async {
          final uri = Uri.tryParse(url);
          if (uri == null || !await canLaunchUrl(uri)) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Không mở được tài liệu này.')),
            );
            return;
          }
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const Icon(Icons.insert_drive_file, color: Colors.blue, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.open_in_new),
            ],
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------
  // QUY TẮC CỘNG ĐỒNG
  // ----------------------------------------------------------

  Widget _buildRulesBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Quy tắc cộng đồng: Tôn trọng người học, không đăng nội dung vi phạm bản quyền hoặc thông tin cá nhân nhạy cảm. Dùng Báo cáo / Chặn khi cần.',
        style: TextStyle(fontSize: 12),
      ),
    );
  }

  // ----------------------------------------------------------
  // BÁO CÁO / CHẶN
  // ----------------------------------------------------------

  Future<void> _deleteOwnPost(String postId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa bài viết?'),
        content: const Text(
          'Bài viết sẽ bị xóa vĩnh viễn. Bạn có chắc chắn không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Xóa bài'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await SupabaseSocialService.instance.deletePost(postId);
      await _reloadAll();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa bài viết.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không xóa được bài viết: $e')),
      );
    }
  }

  Future<void> _showReportBlockMenu(
    Map<String, dynamic> post,
  ) async {
    final pid = (post['id'] ?? '').toString();
    final aid = (post['author_id'] ?? '').toString();

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (aid.isNotEmpty &&
                  aid == SupabaseSocialService.instance.currentUser?.id)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                  ),
                  title: const Text('Xóa bài viết của tôi'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    if (pid.isNotEmpty) {
                      await _deleteOwnPost(pid);
                    }
                  },
                ),
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: Colors.orange,
                ),
                title: const Text('Báo cáo bài viết'),
                onTap: () {
                  Navigator.of(ctx).pop();

                  setState(() {
                    if (pid.isNotEmpty) {
                      _reportedPosts.add(pid);
                    }
                  });

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đã báo cáo và ẩn bài viết.'),
                    ),
                  );
                },
              ),
              if (aid.isNotEmpty)
                ListTile(
                  leading: const Icon(
                    Icons.block,
                    color: Colors.red,
                  ),
                  title: const Text('Chặn người dùng này'),
                  onTap: () {
                    Navigator.of(ctx).pop();

                    setState(() {
                      _blockedAuthors.add(aid);
                    });

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã chặn người dùng.'),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------
  // KẾT BẠN
  // ----------------------------------------------------------

  Widget _buildMembersTab() => _buildPeopleTab(friendsOnly: false);

  Widget _buildFriendsTab() => _buildPeopleTab(friendsOnly: true);

  Future<void> _findNearbyLearners() async {
    final service = SupabaseSocialService.instance;
    if (service.currentUser == null) {
      await showDialog<bool>(context: context, builder: (_) => const SocialAuthDialog());
      if (!mounted || service.currentUser == null) return;
    }
    setState(() => _findingNearby = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) throw Exception('Hãy bật dịch vụ định vị trên thiết bị rồi thử lại.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Bạn chưa cấp quyền vị trí. Có thể bật trong cài đặt trình duyệt.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
      );
      await service.updateMyNearbyLocation(latitude: position.latitude, longitude: position.longitude);
      final people = await service.findNearbyProfiles();
      if (!mounted) return;
      setState(() => _nearbyProfiles = people);
      if (people.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Chưa tìm thấy học viên nào đang bật Tìm quanh đây.')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể tìm quanh đây: $e')));
    } finally {
      if (mounted) setState(() => _findingNearby = false);
    }
  }

  Widget _buildNearbyTab() {
    final signedIn = SupabaseSocialService.instance.currentUser != null;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_rounded, size: 38, color: Color(0xFF963D43)),
                const SizedBox(height: 12),
                const Text('Tìm học viên MINAMI quanh bạn', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Đăng nhập để tìm bạn học gần đây. MINAMI chỉ lấy vị trí khi bạn bấm nút bên dưới; không theo dõi nền và không hiển thị tọa độ hoặc địa chỉ chính xác cho người khác.'),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _findingNearby ? null : _findNearbyLearners,
                    icon: _findingNearby
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                    label: Text(_findingNearby ? 'Đang tìm học viên...' : signedIn ? 'Bật định vị và tìm quanh đây' : 'Đăng nhập để tìm quanh đây'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Bạn có thể tắt chia sẻ vị trí bất cứ lúc nào. Vị trí chỉ phục vụ tính khoảng cách gần đúng.', style: TextStyle(fontSize: 12, color: Colors.black54)),
                if (signedIn) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _findingNearby
                          ? null
                          : () async {
                              try {
                                await SupabaseSocialService.instance.disableNearbySharing();
                                if (!mounted) return;
                                setState(() => _nearbyProfiles = []);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Đã tắt chia sẻ vị trí và xóa tọa độ đã lưu.')),
                                );
                              } catch (e) {
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text('Không thể tắt chia sẻ vị trí: $e')),
                                );
                              }
                            },
                      icon: const Icon(Icons.location_off_outlined, size: 18),
                      label: const Text('Tắt chia sẻ vị trí'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_nearbyProfiles.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Học viên ở gần (' + _nearbyProfiles.length.toString() + ')', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._nearbyProfiles.map((person) {
            final name = (person['display_name'] ?? 'Học viên MINAMI').toString();
            final level = (person['jlpt_level'] ?? 'N5').toString();
            final distance = (person['distance_km'] as num?)?.toDouble();
            return Card(child: ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text(name),
              subtitle: Text('Mục tiêu JLPT: $level'),
              trailing: distance == null ? null : Text(distance.toStringAsFixed(1) + ' km'),
            ));
          }),
        ],
      ],
    );
  }

  Widget _buildPeopleTab({required bool friendsOnly}) {
    final uid = SupabaseSocialService.instance.currentUser?.id;

    if (uid == null) {
      return _buildLoginPrompt(
        icon: Icons.people_alt_rounded,
        title: 'Đăng nhập để kết bạn học',
        message:
            'Bạn cần đăng nhập thành viên MINAMI (Google hoặc Email; Facebook sắp mở) để xem thành viên, kết bạn và nhắn tin.',
        buttonLabel: 'Đăng nhập thành viên',
      );
    }

    final filteredProfiles = _levelFilter == 'ALL'
        ? _profiles
        : _profiles.where((profile) {
            return (profile['jlpt_level'] ?? 'N5').toString().toUpperCase() ==
                _levelFilter.toUpperCase();
          }).toList();

    var others = filteredProfiles
        .where((profile) => profile['id']?.toString() != uid)
        .toList();

    final incoming = friendsOnly
        ? _friendships.where((f) {
            return f['addressee_id']?.toString() == uid &&
                f['status'] == 'pending';
          }).toList()
        : <Map<String, dynamic>>[];

    Map<String, dynamic>? relationWith(String peerId) {
      for (final f in _friendships) {
        final a = f['requester_id']?.toString();
        final b = f['addressee_id']?.toString();
        if ((a == uid && b == peerId) || (a == peerId && b == uid)) {
          return f;
        }
      }
      return null;
    }

    if (friendsOnly) {
      others = others.where((profile) {
        final relation = relationWith(profile['id'].toString());
        return relation?['status'] == 'accepted';
      }).toList();
    }

    Future<void> refresh() async {
      await _reloadAll();
    }

    Future<void> handleRequest(
      Future<void> Function() action,
      String successMessage,
    ) async {
      try {
        await action();
        await refresh();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Thao tác thất bại: $e')),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: const Text('Tất cả level'),
                selected: _levelFilter == 'ALL',
                onSelected: (_) => setState(() => _levelFilter = 'ALL'),
              ),
              for (final lv in ['N5', 'N4', 'N3', 'N2', 'N1'])
                ChoiceChip(
                  label: Text(
                    _localAccount?.jlptGoal == lv ? '$lv (Của bạn)' : lv,
                  ),
                  selected: _levelFilter == lv,
                  onSelected: (_) => setState(() => _levelFilter = lv),
                ),
            ],
          ),
        ),
        if (incoming.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              'LỜI MỜI KẾT BẠN (${incoming.length})',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        Expanded(
          child: ListView(
            children: [
              for (final request in incoming)
                Builder(builder: (context) {
                  final requesterId = request['requester_id']?.toString() ?? '';
                  Map<String, dynamic>? profile;
                  for (final item in _profiles) {
                    if (item['id']?.toString() == requesterId) {
                      profile = item;
                      break;
                    }
                  }
                  final name =
                      (profile?['display_name'] ?? 'Học viên').toString();
                  final requestId = request['id'];

                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_add_alt_1),
                      ),
                      title: Text(name),
                      subtitle: const Text('Muốn kết bạn với bạn'),
                      trailing: Wrap(
                        spacing: 2,
                        children: [
                          IconButton(
                            tooltip: 'Chấp nhận',
                            color: Colors.green,
                            icon: const Icon(Icons.check_circle),
                            onPressed: () => handleRequest(
                              () => SupabaseSocialService.instance
                                  .acceptFriendRequest(requestId),
                              'Đã chấp nhận lời mời kết bạn.',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Từ chối',
                            color: Colors.red,
                            icon: const Icon(Icons.cancel_outlined),
                            onPressed: () => handleRequest(
                              () => SupabaseSocialService.instance
                                  .rejectFriendRequest(requestId),
                              'Đã từ chối lời mời kết bạn.',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              if (incoming.isNotEmpty) const Divider(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Text(
                  friendsOnly ? 'BẠN BÈ MINAMI' : 'THÀNH VIÊN MINAMI',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              for (final profile in others)
                Builder(builder: (context) {
                  final pid = profile['id'].toString();
                  final name =
                      (profile['display_name'] ?? 'Học viên').toString();
                  final level = (profile['jlpt_level'] ?? 'N5').toString();
                  final relation = relationWith(pid);
                  final status = relation?['status']?.toString();
                  final isIncoming = status == 'pending' &&
                      relation?['addressee_id']?.toString() == uid;
                  final isOutgoing = status == 'pending' &&
                      relation?['requester_id']?.toString() == uid;
                  final isFriend = status == 'accepted';

                  Widget action;
                  if (isFriend) {
                    action = const Chip(
                      avatar: Icon(Icons.people, size: 18),
                      label: Text('Bạn bè'),
                    );
                  } else if (isIncoming) {
                    action = TextButton(
                      onPressed: () => handleRequest(
                        () => SupabaseSocialService.instance
                            .acceptFriendRequest(relation!['id']),
                        'Đã chấp nhận lời mời kết bạn.',
                      ),
                      child: const Text('Chấp nhận'),
                    );
                  } else if (isOutgoing) {
                    action = const Chip(
                      label: Text('Đã gửi lời mời'),
                    );
                  } else if (status == 'rejected') {
                    action = const Chip(
                      label: Text('Đã từ chối'),
                    );
                  } else {
                    action = IconButton(
                      tooltip: 'Kết bạn',
                      icon: const Icon(Icons.person_add_alt_1),
                      onPressed: () => handleRequest(
                        () => SupabaseSocialService.instance
                            .sendFriendRequest(pid),
                        'Đã gửi lời mời kết bạn.',
                      ),
                    );
                  }

                  final avatarUrl = profile['avatar_url']?.toString();
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE7D7D7),
                        backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                            ? NetworkImage(avatarUrl)
                            : null,
                        child: avatarUrl == null || avatarUrl.isEmpty
                            ? const Icon(Icons.person, color: Color(0xFF963D43))
                            : null,
                      ),
                      title: Text('$name ($level)'),
                      subtitle: Text((profile['bio'] ?? '').toString()),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          action,
                          IconButton(
                            tooltip: 'Nhắn tin',
                            icon: const Icon(Icons.chat_bubble_outline),
                            onPressed: () {
                              setState(() {
                                _selectedPeerId = pid;
                                _selectedPeerName = name;
                              });
                              _tabController.animateTo(4);

                              SupabaseSocialService.instance
                                  .markMessagesRead(pid)
                                  .catchError((error) {
                                debugPrint(
                                  'MINAMI mark read error: $error',
                                );
                                return 0;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              if (others.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text('Chưa có thành viên khác trong danh sách.'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // CHAT REALTIME
  // ----------------------------------------------------------

  Widget _buildLoginPrompt({
    required IconData icon,
    required String title,
    required String message,
    required String buttonLabel,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: const Color(0xFF963D43)),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await showDialog<bool>(
                        context: context,
                        builder: (_) => const SocialAuthDialog(),
                      );
                      if (!mounted) return;
                      setState(() {});
                      await _reloadAll();
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: Text(buttonLabel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChatTab() {
    final uid = SupabaseSocialService.instance.currentUser?.id;

    if (uid == null) {
      return _buildLoginPrompt(
        icon: Icons.chat_bubble_rounded,
        title: 'Đăng nhập để chat với bạn học',
        message:
            'Bạn cần đăng nhập thành viên MINAMI (Google hoặc Email; Facebook sắp mở) để nhắn tin và kết bạn. Đăng nhập xong quay lại đây là chat được ngay.',
        buttonLabel: 'Đăng nhập để chat',
      );
    }

    // Chưa chọn người chat: hiển thị hộp thư các người gửi tin chưa đọc.
    if (_selectedPeerId == null) {
      return StreamBuilder<List<Map<String, dynamic>>>(
        stream: SupabaseSocialService.instance.watchUnreadMessages(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('Không tải được hộp thư. Vui lòng thử lại.'),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final unreadMessages =
              snapshot.data ?? const <Map<String, dynamic>>[];

          final grouped = <String, List<Map<String, dynamic>>>{};

          for (final message in unreadMessages) {
            final senderId = message['sender_id']?.toString();
            if (senderId == null || senderId.isEmpty) continue;

            grouped.putIfAbsent(senderId, () => []).add(message);
          }

          final senderIds = grouped.keys.toList()
            ..sort((a, b) {
              final aMessages = grouped[a]!;
              final bMessages = grouped[b]!;

              aMessages
                  .sort((x, y) => (y['created_at'] ?? '').toString().compareTo(
                        (x['created_at'] ?? '').toString(),
                      ));
              bMessages
                  .sort((x, y) => (y['created_at'] ?? '').toString().compareTo(
                        (x['created_at'] ?? '').toString(),
                      ));

              return (bMessages.first['created_at'] ?? '').toString().compareTo(
                    (aMessages.first['created_at'] ?? '').toString(),
                  );
            });

          if (senderIds.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.mark_chat_read_outlined,
                      size: 56,
                      color: Colors.grey.shade500,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Hộp thư của bạn đang trống',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tin nhắn mới sẽ xuất hiện tại đây.',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _tabController.animateTo(1),
                      icon: const Icon(Icons.people_outline),
                      label: const Text('Tìm thành viên để nhắn tin'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                child: Text(
                  'TIN NHẮN CHƯA ĐỌC (${unreadMessages.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              for (final senderId in senderIds)
                Builder(builder: (context) {
                  final messages = grouped[senderId]!;
                  messages.sort(
                      (a, b) => (b['created_at'] ?? '').toString().compareTo(
                            (a['created_at'] ?? '').toString(),
                          ));

                  final latest = messages.first;
                  final profile = _profiles.firstWhere(
                    (item) => item['id']?.toString() == senderId,
                    orElse: () => <String, dynamic>{},
                  );

                  final name =
                      (profile['display_name'] ?? 'Thành viên').toString();
                  final preview =
                      (latest['content'] ?? 'Tin nhắn mới').toString();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: Colors.redAccent.shade100,
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        name,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      trailing: CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.red,
                        child: Text(
                          messages.length > 99
                              ? '99+'
                              : messages.length.toString(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      onTap: () {
                        setState(() {
                          _selectedPeerId = senderId;
                          _selectedPeerName = name;
                        });

                        SupabaseSocialService.instance
                            .markMessagesRead(senderId)
                            .catchError((error) {
                          debugPrint('MINAMI mark read error: $error');
                          return 0;
                        });
                      },
                    ),
                  );
                }),
            ],
          );
        },
      );
    }

    // Đã chọn người chat: giữ nguyên luồng hội thoại realtime.
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          color: Colors.grey.shade200,
          width: double.infinity,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Quay lại hộp thư',
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  setState(() {
                    _selectedPeerId = null;
                    _selectedPeerName = null;
                  });
                },
              ),
              Expanded(
                child: Text(
                  'Đang chat với: ${_selectedPeerName ?? _selectedPeerId}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: SupabaseSocialService.instance
                .watchMessagesWith(_selectedPeerId!),
            builder: (context, snapshot) {
              final messages = snapshot.data ?? const [];

              if (snapshot.hasError) {
                return const Center(
                  child: Text('Không tải được tin nhắn.'),
                );
              }

              if (messages.isEmpty) {
                return const Center(
                  child: Text('Chưa có tin nhắn. Hãy gửi lời chào nhé!'),
                );
              }

              return ListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final mine = message['sender_id']?.toString() == uid;

                  return Align(
                    alignment:
                        mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color:
                            mine ? Colors.blue.shade100 : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        (message['content'] ?? '').toString(),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Nhập tin nhắn...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                icon: const Icon(Icons.send),
                onPressed: () async {
                  final content = _chatCtrl.text.trim();
                  if (content.isEmpty) return;

                  try {
                    await SupabaseSocialService.instance.sendMessage(
                      receiverId: _selectedPeerId!,
                      content: content,
                    );
                    _chatCtrl.clear();
                  } catch (e) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Không gửi được tin nhắn: $e'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SocialVideoPreview extends StatefulWidget {
  const SocialVideoPreview({
    super.key,
    required this.url,
    required this.name,
  });

  final String url;
  final String name;

  @override
  State<SocialVideoPreview> createState() => _SocialVideoPreviewState();
}

class _SocialVideoPreviewState extends State<SocialVideoPreview> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialized;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialized = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: FutureBuilder<void>(
              future: _initialized,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(
                    height: 190,
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return const SizedBox(
                    height: 100,
                    child: Center(child: Text('Không tải được video.')),
                  );
                }
                return AspectRatio(
                  aspectRatio: _controller.value.aspectRatio > 0
                      ? _controller.value.aspectRatio
                      : 16 / 9,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      VideoPlayer(_controller),
                      IconButton.filled(
                        onPressed: () {
                          setState(() {
                            _controller.value.isPlaying
                                ? _controller.pause()
                                : _controller.play();
                          });
                        },
                        icon: Icon(
                          _controller.value.isPlaying
                              ? Icons.pause
                              : Icons.play_arrow,
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 4,
                        child: VideoProgressIndicator(
                          _controller,
                          allowScrubbing: true,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
