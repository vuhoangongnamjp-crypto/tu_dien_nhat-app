import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../user_account_auth.dart';

class SupabaseSocialService {
  SupabaseSocialService._();
  static final SupabaseSocialService instance = SupabaseSocialService._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'YOUR_SUPABASE_URL',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'YOUR_SUPABASE_ANON_KEY',
  );

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty &&
      !supabaseUrl.contains('YOUR_SUPABASE_URL') &&
      supabaseAnonKey.isNotEmpty &&
      !supabaseAnonKey.contains('YOUR_SUPABASE_ANON_KEY');

  static Future<void> initialize() async {
    if (!isConfigured) return;
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
      );
    } catch (_) {}
  }

  SupabaseClient? get client {
    if (!isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  User? get currentUser => client?.auth.currentUser;
  Stream<AuthState>? get authStateChanges => client?.auth.onAuthStateChange;

  Future<void> signInWithEmail(String email, String password) async {
    final c = client;
    if (c == null) throw Exception('Chua cau hinh Supabase');
    await c.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
    String jlptLevel = 'N5',
  }) async {
    final c = client;
    if (c == null) throw Exception('Chua cau hinh Supabase');
    final res = await c.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': displayName.trim(), 'jlpt_level': jlptLevel},
    );
    final user = res.user;
    if (user != null) {
      await c.from('profiles').upsert({
        'id': user.id,
        'display_name': displayName.trim(),
        'jlpt_level': jlptLevel,
      });
    }
  }

  Future<void> signInWithOAuth(OAuthProvider provider) async {
    final c = client;
    if (c == null) throw Exception('Chua cau hinh Supabase');
    await c.auth.signInWithOAuth(
      provider,
      redirectTo: kIsWeb ? Uri.base.origin : null,
    );
  }

  Future<void> signOut() async {
    await client?.auth.signOut();
  }

  Future<String?> uploadFile({
    required Uint8List bytes,
    required String fileName,
    required String folder,
  }) async {
    final c = client;
    final uid = currentUser?.id;
    if (c == null || uid == null) return null;
    final safe = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final path = '$uid/$folder/${DateTime.now().millisecondsSinceEpoch}_$safe';
    await c.storage.from('community-media').uploadBinary(path, bytes);
    return c.storage.from('community-media').getPublicUrl(path);
  }

  Future<List<Map<String, dynamic>>> fetchPosts() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('posts')
        .select('id, author_id, content, jlpt_tag, image_url, doc_url, doc_name, created_at')
        .order('created_at', ascending: false)
        .limit(50);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> fetchProfiles() async {
    final c = client;
    if (c == null) return const [];
    final rows = await c
        .from('profiles')
        .select('id, display_name, jlpt_level, bio')
        .order('display_name');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> createPost({
    required String content,
    String? jlptTag,
    String? imageUrl,
    String? docUrl,
    String? docName,
  }) async {
    final c = client;
    final uid = currentUser?.id;
    if (c == null || uid == null) throw Exception('Vui long dang nhap');
    await c.from('posts').insert({
      'author_id': uid,
      'content': content.trim(),
      'jlpt_tag': jlptTag,
      'image_url': (imageUrl == null || imageUrl.trim().isEmpty) ? null : imageUrl.trim(),
      'doc_url': (docUrl == null || docUrl.trim().isEmpty) ? null : docUrl.trim(),
      'doc_name': (docName == null || docName.trim().isEmpty) ? null : docName.trim(),
    });
  }

  Future<void> sendFriendRequest(String targetId) async {
    final c = client;
    final uid = currentUser?.id;
    if (c == null || uid == null || uid == targetId) return;
    await c.from('friendships').upsert({
      'requester_id': uid,
      'addressee_id': targetId,
      'status': 'pending',
    });
  }

  Stream<List<Map<String, dynamic>>> watchMessagesWith(String peerId) {
    final c = client;
    final uid = currentUser?.id;
    if (c == null || uid == null) return const Stream.empty();
    return c
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: true)
        .map((rows) => rows.where((m) {
              final s = m['sender_id']?.toString();
              final r = m['receiver_id']?.toString();
              return (s == uid && r == peerId) || (s == peerId && r == uid);
            }).toList());
  }

  Future<void> sendMessage({
    required String receiverId,
    required String content,
  }) async {
    final c = client;
    final uid = currentUser?.id;
    if (c == null || uid == null) throw Exception('Vui long dang nhap');
    await c.from('messages').insert({
      'sender_id': uid,
      'receiver_id': receiverId,
      'content': content.trim(),
    });
  }
}

class SocialAuthDialog extends StatefulWidget {
  const SocialAuthDialog({super.key});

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

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitEmail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isSignUp) {
        await SupabaseSocialService.instance.signUpWithEmail(
          email: _emailCtrl.text,
          password: _passCtrl.text,
          displayName: _nameCtrl.text.trim().isEmpty ? 'Hoc vien JLPT' : _nameCtrl.text,
          jlptLevel: _jlptLevel,
        );
      } else {
        await SupabaseSocialService.instance.signInWithEmail(
          _emailCtrl.text,
          _passCtrl.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = e.toString());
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
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseSocialService.instance.currentUser;
    return AlertDialog(
      title: Text(user != null
          ? 'Tai khoan cong dong'
          : (_isSignUp ? 'Dang ky tai khoan' : 'Dang nhap cong dong')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!SupabaseSocialService.isConfigured)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Chua truyen SUPABASE_URL / SUPABASE_ANON_KEY khi chay app.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
            if (user != null) ...[
              Text('Da dang nhap: ${user.email ?? user.id}'),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () async {
                  await SupabaseSocialService.instance.signOut();
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                icon: const Icon(Icons.logout),
                label: const Text('Dang xuat'),
              ),
            ] else ...[
              if (_isSignUp) ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Ten hien thi'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _jlptLevel,
                  decoration: const InputDecoration(labelText: 'Cap do JLPT'),
                  items: const ['N5', 'N4', 'N3', 'N2', 'N1']
                      .map((lv) => DropdownMenuItem(value: lv, child: Text(lv)))
                      .toList(),
                  onChanged: (v) => setState(() => _jlptLevel = v ?? 'N5'),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                controller: _emailCtrl,
                decoration: const InputDecoration(labelText: 'Email (Gmail)'),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passCtrl,
                decoration: const InputDecoration(labelText: 'Mat khau'),
                obscureText: true,
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loading ? null : _submitEmail,
                child: Text(_loading
                    ? 'Dang xu ly...'
                    : (_isSignUp ? 'Tao tai khoan' : 'Dang nhap Email')),
              ),
              TextButton(
                onPressed: () => setState(() => _isSignUp = !_isSignUp),
                child: Text(_isSignUp
                    ? 'Da co tai khoan? Dang nhap'
                    : 'Chua co tai khoan? Dang ky nhanh'),
              ),
              const Divider(),
              OutlinedButton.icon(
                onPressed: _loading ? null : () => _oauth(OAuthProvider.google),
                icon: const Icon(Icons.g_mobiledata),
                label: const Text('Dang nhap bang Google (Gmail)'),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _loading ? null : () => _oauth(OAuthProvider.facebook),
                icon: const Icon(Icons.facebook),
                label: const Text('Dang nhap bang Facebook'),
              ),
              const SizedBox(height: 8),
              const Text(
                'TikTok Login: Can cau hinh TikTok Developer OAuth tren Supabase truoc khi bat.',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Dong'),
        ),
      ],
    );
  }
}

class JapaneseSocialHub extends StatefulWidget {
  const JapaneseSocialHub({super.key});

  @override
  State<JapaneseSocialHub> createState() => _JapaneseSocialHubState();
}

class _JapaneseSocialHubState extends State<JapaneseSocialHub>
    with SingleTickerProviderStateMixin {
  String _mediaKind = 'none';
  final Set<String> _reportedPosts = <String>{};
  final Set<String> _blockedAuthors = <String>{};
  UserAccountProfile? _localAccount;
  String _levelFilter = 'ALL';
  late final TabController _tabController = TabController(length: 3, vsync: this);
  final _postCtrl = TextEditingController();
  final _imgUrlCtrl = TextEditingController();
  final _docUrlCtrl = TextEditingController();
  final _docNameCtrl = TextEditingController();
  final _chatCtrl = TextEditingController();
  String _tag = 'N5';
  List<Map<String, dynamic>> _posts = const [];
  List<Map<String, dynamic>> _profiles = const [];
  String? _selectedPeerId;
  String? _selectedPeerName;
  bool _loading = false;

    Future<void> _loadLocalAccount() async {
    try {
      final acc = await AccountStore.loadProfile();
      if (!mounted) return;
      setState(() {
        _localAccount = acc;
        if (acc != null && _levelFilter == 'ALL') {
          _levelFilter = acc.jlptGoal;
        }
      });
    } catch (_) {}
  }

@override
  void initState() {
    super.initState();
    _loadLocalAccount();
    _reloadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _postCtrl.dispose();
    _imgUrlCtrl.dispose();
    _docUrlCtrl.dispose();
    _docNameCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  Future<void> _reloadAll() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        SupabaseSocialService.instance.fetchPosts(),
        SupabaseSocialService.instance.fetchProfiles(),
      ]);
      if (mounted) {
        setState(() {
          _posts = results[0];
          _profiles = results[1];
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _publishPost() async {
    if (_postCtrl.text.trim().isEmpty) return;
    try {
      await SupabaseSocialService.instance.createPost(
        content: _postCtrl.text,
        jlptTag: _tag,
        imageUrl: _imgUrlCtrl.text,
        docUrl: _docUrlCtrl.text,
        docName: _docNameCtrl.text,
      );
      _postCtrl.clear();
      _imgUrlCtrl.clear();
      _docUrlCtrl.clear();
      _docNameCtrl.clear();
      await _reloadAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = SupabaseSocialService.instance.currentUser;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  user != null
                      ? 'Cong dong hoc tieng Nhat (${user.email ?? 'Da dang nhap'})'
                      : 'Cong dong hoc tieng Nhat (Chua dang nhap)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  await showDialog<bool>(
                    context: context,
                    builder: (_) => const SocialAuthDialog(),
                  );
                  if (mounted) setState(() {});
                  await _reloadAll();
                },
                icon: Icon(user != null ? Icons.person : Icons.login),
                label: Text(user != null ? 'Tai khoan' : 'Dang nhap'),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Bai dang & Tai lieu'),
            Tab(text: 'Ket ban'),
            Tab(text: 'Chat'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildFeedTab(),
              _buildFriendsTab(),
              _buildChatTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFeedTab() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildRulesBanner(),
        Row(children: [
          ChoiceChip(label: const Text('Không media'), selected: _mediaKind == 'none', onSelected: (_) => setState(() => _mediaKind = 'none')),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Ảnh'), selected: _mediaKind == 'image', onSelected: (_) => setState(() => _mediaKind = 'image')),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Video'), selected: _mediaKind == 'video', onSelected: (_) => setState(() => _mediaKind = 'video')),
        ]),
        _buildMediaPreviewCard({'image_url': _imgUrlCtrl.text.trim(), 'doc_url': _docUrlCtrl.text.trim()}),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () => _showReportBlockMenu(<String, dynamic>{}), icon: const Icon(Icons.flag_outlined, size: 16), label: const Text('Báo cáo / Chặn'))),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _postCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Chia se ghi chep, Kanji, cau hoi hoc tieng Nhat...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    DropdownButton<String>(
                      value: _tag,
                      items: const ['N5', 'N4', 'N3', 'N2', 'N1', 'LIFE', 'GENERAL']
                          .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                          .toList(),
                      onChanged: (v) => setState(() => _tag = v ?? 'N5'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _imgUrlCtrl,
                        decoration: const InputDecoration(labelText: 'Link anh (tuy chon)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _docNameCtrl,
                        decoration: const InputDecoration(labelText: 'Ten tai lieu'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _docUrlCtrl,
                        decoration: const InputDecoration(labelText: 'Link tai lieu'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: _publishPost,
                  child: const Text('Dang bai'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
        else if (_posts.isEmpty)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: Text('Chua co bai dang nao.')))
        else
          ..._posts.map((p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('[${p['jlpt_tag'] ?? 'JLPT'}] ${p['content'] ?? ''}'),
                      if ((p['image_url'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Image.network(
                          p['image_url'].toString(),
                          height: 180,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Text('Anh: ${p['image_url']}'),
                        ),
                      ],
                      if ((p['doc_url'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Tai lieu: ${p['doc_name'] ?? 'Tai lieu'} - ${p['doc_url']}'),
                      ],
                    ],
                  ),
                ),
              )),
      ],
    );
  }
  Widget _buildRulesBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Quy tắc cộng đồng: Tôn trọng người học, không đăng nội dung vi phạm bản quyền hoặc thông tin cá nhân nhạy cảm; dùng Báo cáo / Chặn khi cần.',
        style: TextStyle(fontSize: 12),
      ),
    );
  }

  Widget _buildMediaPreviewCard(Map<String, dynamic> post) {
    final img = (post['image_url'] ?? '').toString().trim();
    final vid = (post['doc_url'] ?? '').toString().trim();
    if (img.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            img,
            height: 170,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Text('Ảnh: $img'),
          ),
        ),
      );
    }
    if (vid.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            const Icon(Icons.videocam, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Video/Tài liệu: $vid',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Future<void> _showReportBlockMenu(Map<String, dynamic> post) async {
    final pid = (post['id'] ?? '').toString();
    final aid = (post['author_id'] ?? '').toString();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: Colors.orange),
              title: const Text('Báo cáo bài viết'),
              onTap: () {
                Navigator.of(ctx).pop();
                setState(() {
                  if (pid.isNotEmpty) _reportedPosts.add(pid);
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Đã báo cáo và ẩn bài viết.')),
                );
              },
            ),
            if (aid.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.block, color: Colors.red),
                title: const Text('Chặn người dùng này'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _blockedAuthors.add(aid));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã chặn người dùng.')),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }


  Widget _buildFriendsTab() {
    final uid = SupabaseSocialService.instance.currentUser?.id;
    final filteredProfiles = _levelFilter == 'ALL'
        ? _profiles
        : _profiles
            .where((p) =>
                (p['jlpt_level'] ?? 'N5').toString().toUpperCase() ==
                _levelFilter.toUpperCase())
            .toList();
    final others =
        filteredProfiles.where((p) => p['id']?.toString() != uid).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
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
                label: Text(_localAccount?.jlptGoal == lv ? '$lv (Của bạn)' : lv),
                selected: _levelFilter == lv,
                onSelected: (_) => setState(() => _levelFilter = lv),
              ),
          ],
        ),
        if (_localAccount != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 4),
            child: Text(
              'Tài khoản nhanh: ${_localAccount!.name} (${_localAccount!.provider}) • Mục tiêu: ${_localAccount!.jlptGoal}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        Expanded(
          child: others.isEmpty
              ? const Center(child: Text('Chua co thanh vien khac trong danh sach.'))
              : ListView.builder(
                  itemCount: others.length,
                  itemBuilder: (context, index) {
                    final prof = others[index];
                    final pid = prof['id'].toString();
                    final name = (prof['display_name'] ?? 'Hoc vien').toString();
                    final lv = (prof['jlpt_level'] ?? 'N5').toString();
                    return Card(
                      child: ListTile(
                        title: Text('$name ($lv)'),
                        subtitle: Text((prof['bio'] ?? '').toString()),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Ket ban',
                              icon: const Icon(Icons.person_add_alt_1),
                              onPressed: () async {
                                try {
                                  await SupabaseSocialService.instance
                                      .sendFriendRequest(pid);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('Da gui loi moi ket ban.')),
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Loi ket ban: $e')),
                                  );
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Nhan tin',
                              icon: const Icon(Icons.chat_bubble_outline),
                              onPressed: () {
                                setState(() {
                                  _selectedPeerId = pid;
                                  _selectedPeerName = name;
                                });
                                _tabController.animateTo(2);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildChatTab() {
    final uid = SupabaseSocialService.instance.currentUser?.id;
    if (uid == null) {
      return const Center(child: Text('Vui long dang nhap de chat realtime.'));
    }
    if (_selectedPeerId == null) {
      return const Center(child: Text('Chon mot thanh vien o tab Ket ban de bat dau chat.'));
    }
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          color: Colors.grey.shade200,
          width: double.infinity,
          child: Text('Dang chat voi: ${_selectedPeerName ?? _selectedPeerId}'),
        ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: SupabaseSocialService.instance.watchMessagesWith(_selectedPeerId!),
            builder: (context, snap) {
              final msgs = snap.data ?? const [];
              return ListView.builder(
                padding: const EdgeInsets.all(10),
                itemCount: msgs.length,
                itemBuilder: (context, i) {
                  final m = msgs[i];
                  final mine = m['sender_id']?.toString() == uid;
                  return Align(
                    alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: mine ? Colors.blue.shade100 : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text((m['content'] ?? '').toString()),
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
                  decoration: const InputDecoration(hintText: 'Nhap tin nhan...'),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send),
                onPressed: () async {
                  if (_chatCtrl.text.trim().isEmpty) return;
                  await SupabaseSocialService.instance.sendMessage(
                    receiverId: _selectedPeerId!,
                    content: _chatCtrl.text.trim(),
                  );
                  _chatCtrl.clear();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
