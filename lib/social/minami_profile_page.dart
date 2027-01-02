import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:url_launcher/url_launcher.dart';
import 'supabase_social_service.dart';
import 'minami_auth_config.dart';
import '../services/minami_ui_copy.dart';
import 'minami_facebook_login_button.dart';
import '../widgets/minami_logo_mark.dart';

/// Extracts the profile id from a shareable deep link such as
/// `/profile/<id>?utm_source=facebook`. Returns null for `/profile`.
String? minamiProfileIdFromUri(Uri uri) {
  final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  if (segments.length == 2 && segments.first == 'profile') {
    return Uri.decodeComponent(segments[1]);
  }
  return null;
}

/// Public, Facebook-shareable URL for a member profile, with UTM so
/// shared-link traffic can be measured.
String minamiProfileShareUrl(String userId) =>
    'https://tudien.nhatnguminami.online/profile/$userId'
    '?utm_source=facebook&utm_medium=share&utm_campaign=profile';

class MinamiProfilePage extends StatefulWidget {
  const MinamiProfilePage({super.key, this.userId});

  /// Null opens the signed-in member's own profile. A value opens that
  /// member's public profile (shareable deep link, no login needed to view).
  final String? userId;
  @override
  State<MinamiProfilePage> createState() => _MinamiProfilePageState();
}

class _MinamiProfilePageState extends State<MinamiProfilePage> {
  final service = SupabaseSocialService.instance;
  Map<String, dynamic> profile = {};
  List<Map<String, dynamic>> myPosts = [];
  List<Map<String, dynamic>> friends = [];
  int _tab = 0;
  bool busy = true;
  bool _facebookLoginLoading = false;
  String? error;
  StreamSubscription<AuthState>? _authSubscription;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    // Listen before the first read: OAuth callbacks can restore the session
    // immediately after Supabase.initialize() completes on Flutter Web.
    _authSubscription = service.authStateChanges?.listen(
      (state) {
        if (!mounted) return;
        final hasSession = state.session != null || service.currentSession != null;
        if (hasSession &&
            (state.event == AuthChangeEvent.initialSession ||
                state.event == AuthChangeEvent.signedIn ||
                state.event == AuthChangeEvent.tokenRefreshed)) {
          load();
        } else if (state.event == AuthChangeEvent.signedOut) {
          ++_loadGeneration;
          setState(() {
            profile = {};
            busy = false;
            error = 'Phiên đăng nhập đã kết thúc. Vui lòng đăng nhập lại.';
          });
        }
      },
      onError: (Object e) {
        debugPrint('MINAMI profile auth stream error: $e');
      },
    );
    load();
  }

  bool get _isOwnProfile =>
      widget.userId == null || widget.userId == service.currentUser?.id;

  Future<void> load() async {
    final generation = ++_loadGeneration;
    final uid = widget.userId ?? service.currentUser?.id;
    if (uid == null) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Đăng nhập để xem và chỉnh sửa trang cá nhân của bạn.';
        });
      }
      return;
    }

    if (mounted) setState(() { busy = true; error = null; });
    try {
      final row = await service.client!
          .from('profiles')
          .select()
          .eq('id', uid)
          .maybeSingle();
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        profile = row ?? {};
        busy = false;
        error = null;
      });
      await _loadSocial(uid, generation);
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        busy = false;
        error = e.toString();
      });
    }
  }
  /// Own posts + accepted friends for the Facebook-style profile shell.
  /// Failures here never hide the profile itself.
  Future<void> _loadSocial(String uid, int generation) async {
    try {
      final posts = await service.client!
          .from('posts')
          .select('id, author_id, content, jlpt_tag, image_url, created_at')
          .eq('author_id', uid)
          .order('created_at', ascending: false)
          .limit(30);
      final friendships = _isOwnProfile
          ? await service.fetchFriendships()
          : const <Map<String, dynamic>>[];
      final friendIds = <String>{};
      for (final row in friendships) {
        if (row['status'] != 'accepted') continue;
        final other = row['requester_id'] == uid
            ? row['addressee_id']
            : row['requester_id'];
        if (other != null) friendIds.add(other.toString());
      }
      var friendProfiles = <Map<String, dynamic>>[];
      if (friendIds.isNotEmpty) {
        final all = await service.fetchProfiles();
        friendProfiles =
            all.where((row) => friendIds.contains(row['id']?.toString())).toList();
      }
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        myPosts = List<Map<String, dynamic>>.from(posts);
        friends = friendProfiles;
      });
    } catch (e) {
      debugPrint('MINAMI profile social load error: $e');
    }
  }

  Future<void> _composePost() async {
    final ctrl = TextEditingController();
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Tạo bài viết'),
      content: TextField(
        controller: ctrl,
        maxLines: 5,
        maxLength: 1000,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Bạn đang nghĩ gì?'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Đăng')),
      ],
    ));
    ctrl.dispose();
    if (value == null || value.isEmpty || !mounted) return;
    setState(() => busy = true);
    try {
      await service.createPost(
        content: value,
        jlptTag: profile['jlpt_level']?.toString(),
      );
      await load();
    } catch (e) {
      if (mounted) setState(() { busy = false; error = 'Không đăng được bài: $e'; });
    }
  }

  String _postTime(dynamic raw) {
    final time = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (time == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)}/${time.year} ${two(time.hour)}:${two(time.minute)}';
  }

  Future<void> _continueWithGoogle() async {
    try {
      await SupabaseSocialService.initialize();
      await service.signInWithGoogle();
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _continueWithFacebook() async {
    if (!minamiFacebookLoginEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(minamiTr(minamiFacebookLoginComingSoonMessage)),
          duration: Duration(seconds: 6),
        ),
      );
      return;
    }
    if (_facebookLoginLoading) return;
    setState(() {
      _facebookLoginLoading = true;
      error = null;
    });
    try {
      await SupabaseSocialService.initialize();
      await service.signInWithFacebook();
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _facebookLoginLoading = false);
    }
  }

  Future<void> _shareProfile() async {
    final uid = widget.userId ?? service.currentUser?.id;
    if (uid == null) return;
    final url = minamiProfileShareUrl(uid);
    final sharer = Uri.parse(
      'https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(url)}',
    );
    var opened = false;
    try {
      opened = await launchUrl(sharer, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã sao chép link trang cá nhân. Dán vào Facebook để chia sẻ nhé!')),
        );
      }
    }
  }

  Future<void> _addFriend() async {
    final targetId = widget.userId;
    if (targetId == null) return;
    if (service.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Đăng nhập Google là dùng được ngay, không cần tạo tài khoản, để kết bạn và nhắn tin nhé (Facebook sắp mở). Bạn vẫn xem được trang cá nhân này mà không cần đăng nhập.'),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'Đăng nhập Google',
            onPressed: _continueWithGoogle,
          ),
        ),
      );
      return;
    }
    try {
      await service.sendFriendRequest(targetId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi lời mời kết bạn.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> changePhoto(String field) async {
    if (busy) return;
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > 50 * 1024 * 1024) {
        throw Exception('Chọn ảnh hợp lệ, tối đa 50 MB.');
      }
      if (!mounted) return;
      setState(() { busy = true; error = null; });
      final uid = service.currentUser?.id;
      if (uid == null) throw Exception('Vui lòng đăng nhập.');
      final url = await service.uploadFile(bytes: bytes, fileName: file.name, folder: 'images');
      await service.client!.from('profiles').update({field: url}).eq('id', uid);
      await load();
    } catch (e) {
      if (mounted) setState(() { busy = false; error = 'Không lưu được ảnh: $e'; });
    }
  }
  Future<void> editBio() async {
    final ctrl = TextEditingController(text: profile['bio']?.toString() ?? '');
    final value = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Giới thiệu bản thân'),
      content: TextField(controller: ctrl, maxLines: 3, maxLength: 300),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
        TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Lưu')),
      ],
    ));
    ctrl.dispose();
    if (value == null || !mounted) return;
    setState(() => busy = true);
    try {
      final uid = service.currentUser?.id;
      if (uid == null) throw Exception('Vui lòng đăng nhập.');
      await service.client!.from('profiles').update({'bio': value}).eq('id', uid);
      await load();
    } catch (e) {
      if (mounted) setState(() { busy = false; error = e.toString(); });
    }
  }
  Widget photo(String? url, {bool avatar = false}) {
    final fallback = ColoredBox(color: const Color(0xFFE7D7D7), child: Center(child: Icon(avatar ? Icons.person : Icons.landscape, size: avatar ? 48 : 64, color: const Color(0xFF963D43))));
    if (url == null || url.isEmpty) return fallback;
    return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback);
  }

  Widget _stat(String value, String label) => Expanded(
        child: Column(children: [
          Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF686868)), textAlign: TextAlign.center),
        ]),
      );

  List<Widget> _tabContent(String name) {
    switch (_tab) {
      case 1:
        return [
          _infoRow(Icons.school_rounded, 'Đang học JLPT ${profile['jlpt_level'] ?? 'N5'}'),
          _infoRow(Icons.badge_rounded, profile['bio']?.toString().isNotEmpty == true
              ? profile['bio'].toString()
              : 'Chưa có giới thiệu. Bấm “Chỉnh sửa trang cá nhân” để thêm.'),
          if (_isOwnProfile) _infoRow(Icons.groups_rounded, '${friends.length} bạn bè trên MINAMI'),
        ];
      case 2:
        if (friends.isEmpty) {
          return [Text(_isOwnProfile ? 'Chưa có bạn bè nào. Vào Cộng đồng để kết bạn và tìm bạn học gần mình nhé.' : 'Danh sách bạn bè chỉ hiển thị với chủ trang cá nhân.')];
        }
        return [
          for (final friend in friends)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SizedBox(width: 44, height: 44, child: ClipOval(child: photo(friend['avatar_url']?.toString(), avatar: true))),
              title: Text(friend['display_name']?.toString() ?? 'Học viên MINAMI'),
              subtitle: Text('JLPT ${friend['jlpt_level'] ?? 'N5'}'),
              trailing: IconButton(
                tooltip: 'Nhắn tin',
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                onPressed: () => Navigator.of(context).pushNamed('/social'),
              ),
            ),
        ];
      case 3:
        final urls = <String>[
          if (profile['cover_url']?.toString().isNotEmpty == true) profile['cover_url'].toString(),
          if (profile['avatar_url']?.toString().isNotEmpty == true) profile['avatar_url'].toString(),
          for (final post in myPosts)
            if (post['image_url']?.toString().isNotEmpty == true) post['image_url'].toString(),
        ];
        if (urls.isEmpty) return [const Text('Chưa có ảnh nào.')];
        return [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, crossAxisSpacing: 6, mainAxisSpacing: 6),
            itemCount: urls.length,
            itemBuilder: (_, i) => ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: photo(urls[i]),
            ),
          ),
        ];
      default:
        if (myPosts.isEmpty) {
          return [Text(_isOwnProfile ? 'Chưa có bài viết nào. Chia sẻ mục tiêu học tập đầu tiên của bạn nhé!' : 'Chưa có bài viết nào.')];
        }
        return [for (final post in myPosts) _postCard(name, post)];
    }
  }

  Widget _infoRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: const Color(0xFF963D43)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(height: 1.4))),
        ]),
      );

  Widget _postCard(String name, Map<String, dynamic> post) => Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE8E5E2)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SizedBox(width: 40, height: 40, child: ClipOval(child: photo(profile['avatar_url']?.toString(), avatar: true))),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(_postTime(post['created_at']), style: const TextStyle(fontSize: 12, color: Color(0xFF686868))),
              ])),
              if (post['jlpt_tag'] != null)
                Chip(label: Text('${post['jlpt_tag']}'), visualDensity: VisualDensity.compact),
            ]),
            if (post['content']?.toString().isNotEmpty == true) ...[
              const SizedBox(height: 10),
              Text(post['content'].toString(), style: const TextStyle(height: 1.45)),
            ],
            if (post['image_url']?.toString().isNotEmpty == true) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(height: 200, width: double.infinity, child: photo(post['image_url'].toString())),
              ),
            ],
            const Divider(height: 24),
            Row(children: [
              Expanded(child: TextButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/social'),
                icon: const Icon(Icons.thumb_up_alt_outlined, size: 18),
                label: const Text('Thích'),
              )),
              Expanded(child: TextButton.icon(
                onPressed: () => Navigator.of(context).pushNamed('/social'),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                label: const Text('Bình luận'),
              )),
            ]),
          ]),
        ),
      );

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  void _returnToHome() {
    if (!mounted) return;
    // Rebuild the app at its home route without touching the Supabase session.
    // This avoids browser/system Back restoring a stale profile or auth route.
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = service.currentUser;
    final name = profile['display_name']?.toString() ?? user?.userMetadata?['full_name']?.toString() ?? 'Học viên MINAMI';
    return WillPopScope(
      onWillPop: () async {
        _returnToHome();
        return false;
      },
      child: Scaffold(
      appBar: AppBar(
        title: const MinamiAppBarTitle('Trang cá nhân'),
        leading: IconButton(
          tooltip: 'Về trang chủ',
          icon: const Icon(Icons.arrow_back),
          onPressed: _returnToHome,
        ),
      ),
      body: ListView(children: [
        if (busy) const LinearProgressIndicator(),
        Stack(children: [
          SizedBox(height: 224, width: double.infinity, child: Align(alignment: Alignment.topCenter, child: SizedBox(height: 180, width: double.infinity, child: photo(profile['cover_url']?.toString())))),
          if (_isOwnProfile && user != null) Positioned(right: 12, top: 128, child: FilledButton.tonalIcon(onPressed: busy ? null : () => changePhoto('cover_url'), icon: const Icon(Icons.camera_alt), label: const Text('Ảnh bìa'))),
          Positioned(left: 20, top: 136, child: Stack(children: [
            Container(width: 96, height: 96, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)), child: ClipOval(child: photo(profile['avatar_url']?.toString(), avatar: true))),
            if (_isOwnProfile && user != null) Positioned(right: 0, bottom: 0, child: IconButton.filled(onPressed: busy ? null : () => changePhoto('avatar_url'), icon: const Icon(Icons.camera_alt, size: 18))),
          ])),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(20, 6, 20, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          if (profile['bio']?.toString().isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(profile['bio'].toString(), style: const TextStyle(height: 1.4)),
          ],
          const SizedBox(height: 12),
          Row(children: [
            if (_isOwnProfile) _stat('${friends.length}', 'Bạn bè'),
            _stat('${myPosts.length}', 'Bài viết'),
            _stat('${profile['jlpt_level'] ?? 'N5'}', 'Đang học JLPT'),
          ]),
          if (user == null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _continueWithGoogle,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 26),
                label: const Text(
                  'Đăng nhập Google — không cần tạo tài khoản',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 10),
            MinamiFacebookLoginButton(
              loading: _facebookLoginLoading,
              onPressed: _continueWithFacebook,
            ),
            const SizedBox(height: 8),
            const Text(
              'Đăng nhập Google là dùng được ngay, không cần tạo tài khoản, để kết bạn, chat và tìm bạn học gần mình. Đăng nhập Facebook sắp mở.',
              style: TextStyle(color: Color(0xFF686868), height: 1.4),
            ),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: busy
                  ? null
                  : (_isOwnProfile
                      ? (user == null ? _continueWithGoogle : editBio)
                      : _addFriend),
              icon: Icon(_isOwnProfile ? (user == null ? Icons.login_rounded : Icons.edit) : Icons.person_add_alt_1_rounded, size: 18),
              label: Text(_isOwnProfile ? (user == null ? 'Đăng nhập' : 'Chỉnh sửa trang cá nhân') : 'Kết bạn', maxLines: 1, softWrap: false),
            )),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.of(context).pushNamed('/social'),
              icon: Icon(_isOwnProfile ? Icons.groups_rounded : Icons.chat_bubble_outline_rounded, size: 18),
              label: Text(_isOwnProfile ? 'Cộng đồng' : 'Nhắn tin'),
            )),
            const SizedBox(width: 10),
            IconButton.outlined(
              tooltip: 'Chia sẻ trang cá nhân',
              style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _shareProfile,
              icon: const Icon(Icons.share_rounded, size: 20),
            ),
          ]),
          const SizedBox(height: 16),
          // Composer, Facebook-style (own profile only).
          if (_isOwnProfile && user != null) Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8E5E2)),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: busy ? null : _composePost,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  SizedBox(width: 40, height: 40, child: ClipOval(child: photo(profile['avatar_url']?.toString(), avatar: true))),
                  const SizedBox(width: 10),
                  Expanded(child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1ECE9),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text('Bạn đang nghĩ gì?', style: TextStyle(color: Color(0xFF686868))),
                  )),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Tabs: Bài viết / Giới thiệu / Bạn bè / Ảnh
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (index, label) in ['Bài viết', 'Giới thiệu', 'Bạn bè', 'Ảnh'].indexed)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _tab == index,
                    onSelected: (_) => setState(() => _tab = index),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          ..._tabContent(name),
          const SizedBox(height: 20),
          if (_isOwnProfile && user != null) OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Đăng xuất khỏi MINAMI?'),
                        content: const Text(
                          'Bạn chỉ bị đăng xuất khi xác nhận thao tác này. '
                          'Nút quay lại sẽ luôn giữ nguyên phiên đăng nhập.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(dialogContext).pop(false),
                            child: const Text('Ở lại'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.of(dialogContext).pop(true),
                            child: const Text('Đăng xuất'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !mounted) return;
                    try {
                      await service.signOut();
                      if (mounted) Navigator.of(context).pop();
                    } catch (e) {
                      if (mounted) setState(() => error = e.toString());
                    }
                  },
            icon: const Icon(Icons.logout),
            label: const Text('Đăng xuất'),
          ),
          if (error != null) ...[Text(error!, style: const TextStyle(color: Colors.red)), TextButton(onPressed: busy ? null : load, child: const Text('Tải lại'))],
        ])),
      ]),
      ),
    );
  }
}
