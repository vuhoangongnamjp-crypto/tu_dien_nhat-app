import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'supabase_social_service.dart';
import '../widgets/minami_logo_mark.dart';

class MinamiProfilePage extends StatefulWidget {
  const MinamiProfilePage({super.key});
  @override
  State<MinamiProfilePage> createState() => _MinamiProfilePageState();
}

class _MinamiProfilePageState extends State<MinamiProfilePage> {
  final service = SupabaseSocialService.instance;
  Map<String, dynamic> profile = {};
  bool busy = true;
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

  Future<void> load() async {
    final generation = ++_loadGeneration;
    final uid = service.currentUser?.id;
    if (uid == null) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Đang chờ khôi phục phiên đăng nhập. Vui lòng đợi giây lát.';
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
      if (!mounted || generation != _loadGeneration ||
          service.currentUser?.id != uid) return;
      setState(() {
        profile = row ?? {};
        busy = false;
        error = null;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        busy = false;
        error = e.toString();
      });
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
          Positioned(right: 12, top: 128, child: FilledButton.tonalIcon(onPressed: busy ? null : () => changePhoto('cover_url'), icon: const Icon(Icons.camera_alt), label: const Text('Ảnh bìa'))),
          Positioned(left: 20, top: 136, child: Stack(children: [
            Container(width: 96, height: 96, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4)), child: ClipOval(child: photo(profile['avatar_url']?.toString(), avatar: true))),
            Positioned(right: 0, bottom: 0, child: IconButton.filled(onPressed: busy ? null : () => changePhoto('avatar_url'), icon: const Icon(Icons.camera_alt, size: 18))),
          ])),
        ]),
        Padding(padding: const EdgeInsets.fromLTRB(20, 10, 20, 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          Text('JLPT: ${profile['jlpt_level'] ?? 'N5'}'),
          const SizedBox(height: 16),
          Text(profile['bio']?.toString().isNotEmpty == true ? profile['bio'].toString() : 'Chưa có giới thiệu.'),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: busy ? null : editBio, icon: const Icon(Icons.edit), label: const Text('Sửa giới thiệu')),
          OutlinedButton.icon(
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
