import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseSocialService {
  SupabaseSocialService._();

  static final SupabaseSocialService instance = SupabaseSocialService._();

  // ==========================================
  // 1. SUPABASE CONFIGURATION
  // ==========================================

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://whtxuqdjlwpcrbbptced.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_SJxJ_RVc0iYLF4GhL9ylIA_wHeKoa0f',
  );

  static const String storageBucket = 'community-media';

  static bool _initialized = false;
  static String? initializationError;

  static bool get isInitialized => _initialized;

  static bool get isConfigured {
    final uri = Uri.tryParse(supabaseUrl);

    return uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        supabaseAnonKey.isNotEmpty &&
        !supabaseAnonKey.startsWith('YOUR_');
  }

  // ==========================================
  // 2. INITIALIZE
  // ==========================================

  static Future<void>? _initializationFuture;

  static Future<void> initialize() async {
    if (_initialized) return;

    // Multiple screens can request initialization during the first frame.
    // Share one future so they never race through Supabase.initialize().
    final existing = _initializationFuture;
    if (existing != null) {
      await existing;
      return;
    }

    final pending = _initializeOnce();
    _initializationFuture = pending;
    try {
      await pending;
    } finally {
      if (!_initialized) _initializationFuture = null;
    }
  }

  static Future<void> _initializeOnce() async {
    if (!isConfigured) {
      initializationError = 'Supabase URL hoặc Publishable Key không hợp lệ.';
      debugPrint(initializationError);
      return;
    }

    try {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
      );

      _initialized = true;
      initializationError = null;
      debugPrint('MINAMI SUPABASE CONNECTED');
    } catch (e, stack) {
      // Support an instance initialized by another entry point.
      try {
        Supabase.instance.client;
        _initialized = true;
        initializationError = null;
      } catch (_) {
        initializationError = e.toString();
        debugPrint('SUPABASE ERROR: $e');
        debugPrintStack(stackTrace: stack);
      }
    }
  }

  // ==========================================
  // 3. CLIENT AND USER
  // ==========================================

  SupabaseClient? get client {
    if (!_initialized) return null;
    return Supabase.instance.client;
  }

  SupabaseClient get _requireClient {
    final c = client;

    if (c == null) {
      throw Exception(
        initializationError ?? 'Supabase chưa được khởi tạo.',
      );
    }

    return c;
  }

  User? get currentUser => client?.auth.currentUser;

  Session? get currentSession => client?.auth.currentSession;

  bool get isLoggedIn => currentUser != null;

  Stream<AuthState>? get authStateChanges => client?.auth.onAuthStateChange;

  // ==========================================
  // 4. EMAIL LOGIN
  // ==========================================

  /// Vietnamese, actionable messages for email auth failures so learners
  /// in the Facebook webview never see raw English Supabase errors.
  static String friendlyEmailAuthError(Object error) {
    final raw = error.toString().replaceFirst('Exception: ', '');
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid credentials')) {
      return 'Email hoặc mật khẩu chưa đúng. Kiểm tra lại rồi thử đăng nhập ngay tại đây nhé.';
    }
    if (lower.contains('already registered') ||
        lower.contains('already exists') ||
        lower.contains('user already')) {
      return 'Email này đã có tài khoản MINAMI. Hãy chuyển sang “Đăng nhập” bằng Email ngay tại đây.';
    }
    if (lower.contains('email not confirmed') ||
        lower.contains('not confirmed')) {
      return 'Email chưa được xác nhận. Mở hộp thư, bấm link xác nhận của MINAMI rồi quay lại đây đăng nhập bằng Email.';
    }
    if (lower.contains('password') &&
        (lower.contains('weak') ||
            lower.contains('short') ||
            lower.contains('at least'))) {
      return 'Mật khẩu cần ít nhất 6 ký tự. Hãy đặt mật khẩu dài hơn rồi thử lại.';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'Bạn thử hơi nhiều lần. Chờ ít phút rồi đăng nhập lại ngay tại đây nhé.';
    }
    if (lower.contains('invalid email') ||
        lower.contains('unable to validate email')) {
      return 'Địa chỉ Email chưa đúng định dạng. Kiểm tra lại Email rồi thử lại.';
    }
    if (lower.contains('network') ||
        lower.contains('socket') ||
        lower.contains('failed host lookup')) {
      return 'Mạng đang chập chờn nên chưa đăng nhập được. Kiểm tra mạng rồi thử lại ngay tại đây.';
    }
    return 'Chưa đăng nhập được bằng Email. Kiểm tra lại Email/mật khẩu rồi thử lại. ($raw)';
  }

  Future<void> signInWithEmail(
    String email,
    String password,
  ) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw Exception('Vui lòng nhập Email và mật khẩu.');
    }
    if (!email.trim().contains('@')) {
      throw Exception('Địa chỉ Email chưa đúng định dạng. Kiểm tra lại Email rồi thử lại.');
    }

    try {
      await _requireClient.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      throw Exception(friendlyEmailAuthError(e));
    }
  }

  // ==========================================
  // 5. EMAIL REGISTER
  // ==========================================

  /// Returns true when a session is active right away (current Supabase
  /// mailer_autoconfirm setting), false when email confirmation is needed
  /// before the first sign-in.
  Future<bool> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
    String jlptLevel = 'N5',
  }) async {
    if (email.trim().isEmpty) {
      throw Exception('Vui lòng nhập Email.');
    }

    if (password.length < 6) {
      throw Exception('Mật khẩu phải có ít nhất 6 ký tự.');
    }

    final c = _requireClient;

    final name =
        displayName.trim().isEmpty ? 'Học viên JLPT' : displayName.trim();

    late final AuthResponse response;
    try {
      response = await c.auth.signUp(
        email: email.trim(),
        password: password,
        data: {
          'full_name': name,
          'jlpt_level': jlptLevel,
        },
      );
    } catch (e) {
      throw Exception(friendlyEmailAuthError(e));
    }

    final user = response.user;
    final hasSession = response.session != null;

    // Only write the profile when signed in; without a session (email
    // confirmation pending) RLS would reject the upsert.
    if (user != null && hasSession) {
      await c.from('profiles').upsert({
        'id': user.id,
        'display_name': name,
        'jlpt_level': jlptLevel,
      });
    }
    return hasSession;
  }

  // ==========================================
  // 6. GOOGLE / FACEBOOK LOGIN
  // ==========================================

  /// OAuth must return to a stable, allow-listed URL. Do not append
  /// Facebook click IDs, UTM values, or app-only flags: Supabase matches the
  /// complete redirect URL against its allow list.
  /// Identifies a Supabase OAuth return before the SDK consumes callback data.
  static bool isOAuthCallbackUri(Uri uri) =>
      uri.queryParameters.containsKey('code') ||
      uri.fragment.contains('access_token=') ||
      uri.fragment.contains('refresh_token=') ||
      uri.queryParameters.containsKey('error');

  static Uri webOAuthRedirectUri(Uri currentUri) => Uri(
        scheme: currentUri.scheme,
        host: currentUri.host,
        port: currentUri.hasPort ? currentUri.port : null,
        path: '/',
      );

  static String _providerLabel(OAuthProvider provider) =>
      provider == OAuthProvider.facebook ? 'Facebook' : 'Google';

  /// Converts provider/configuration failures into an actionable message.
  /// In particular, a disabled Supabase provider must not look like a dead
  /// button or leak a raw English AuthException to learners.
  static String friendlyOAuthError(OAuthProvider provider, Object error) {
    final label = _providerLabel(provider);
    final raw = error.toString();
    final lower = raw.toLowerCase();
    if (lower.contains('disallowed_useragent') ||
        lower.contains('disallowed useragent') ||
        lower.contains('403: disallowed')) {
      return 'Google chưa qua được trong trình duyệt Facebook này. '
          'Bạn đăng nhập bằng Email ngay tại đây nhé — không cần qua trình duyệt ngoài.';
    }
    if (lower.contains('unsupported provider') ||
        lower.contains('provider is not enabled') ||
        lower.contains('provider not enabled') ||
        lower.contains('oauth provider') && lower.contains('not enabled')) {
      return 'Đăng nhập $label chưa được bật trên hệ thống MINAMI. '
          'Bạn vẫn học thử miễn phí không cần đăng nhập, hoặc mở Safari/Chrome để dùng Google/Email.';
    }
    if (lower.contains('redirect') &&
        (lower.contains('not allowed') ||
            lower.contains('invalid') ||
            lower.contains('mismatch'))) {
      return 'Địa chỉ quay lại sau đăng nhập $label chưa được cấu hình đúng. '
          'Bạn vẫn học thử miễn phí; vui lòng thử Email hoặc mở MINAMI bằng Safari/Chrome.';
    }
    if (lower.contains('popup') || lower.contains('blocked')) {
      return 'Trình duyệt đã chặn cửa sổ đăng nhập $label. '
          'Hãy thử lại, hoặc nhấn dấu ⋯ rồi chọn “Mở trong Safari/Chrome”.';
    }
    return 'Chưa đăng nhập được bằng $label. Bạn vẫn học thử miễn phí không cần đăng nhập, '
        'hoặc thử Email/Google trong Safari/Chrome. ($raw)';
  }

  /// Supabase may return OAuth failures in the query or fragment after a
  /// full-page redirect. Surface them instead of silently landing on home.
  static String? oauthCallbackErrorMessage(Uri uri) {
    final params = <String, String>{...uri.queryParameters};
    if (uri.fragment.contains('=')) {
      try {
        params.addAll(Uri.splitQueryString(uri.fragment));
      } catch (_) {
        // Ignore malformed fragments; there is no safe message to show.
      }
    }
    final error = params['error'];
    final description = params['error_description'] ?? params['error_code'];
    if ((error == null || error.isEmpty) &&
        (description == null || description.isEmpty)) {
      return null;
    }
    final combined = '${error ?? ''} ${description ?? ''}'.toLowerCase();
    final provider = combined.contains('facebook')
        ? OAuthProvider.facebook
        : OAuthProvider.google;
    return friendlyOAuthError(provider, description ?? error ?? 'OAuth error');
  }

  Future<void> signInWithOAuth(OAuthProvider provider) async {
    final redirectUri =
        kIsWeb ? webOAuthRedirectUri(Uri.base).toString() : null;

    try {
      final launched = await _requireClient.auth.signInWithOAuth(
        provider,
        redirectTo: redirectUri,
      );
      if (!launched) {
        throw Exception(
          'Trình duyệt không mở được cửa sổ đăng nhập. Hãy mở MINAMI bằng Safari hoặc Chrome rồi thử lại.',
        );
      }
    } catch (e) {
      throw Exception(friendlyOAuthError(provider, e));
    }
  }

  Future<void> signInWithGoogle() async {
    await signInWithOAuth(OAuthProvider.google);
  }

  Future<void> signInWithFacebook() async {
    await signInWithOAuth(OAuthProvider.facebook);
  }

  // ==========================================
  // 7. LOGOUT
  // ==========================================

  Future<void> signOut() async {
    await _requireClient.auth.signOut();
  }

  // ==========================================
  // 8. PASSWORD RESET
  // ==========================================

  Future<void> resetPassword(String email) async {
    if (email.trim().isEmpty) {
      throw Exception('Vui lòng nhập Email.');
    }

    await _requireClient.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb ? Uri.base.origin : null,
    );
  }

  // ==========================================
  // 9. FILE CONTENT TYPE
  // ==========================================

  static String _contentType(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();

    const types = <String, String>{
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'gif': 'image/gif',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'm4v': 'video/x-m4v',
      'webm': 'video/webm',
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx':
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx':
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'txt': 'text/plain',
      'csv': 'text/csv',
      'zip': 'application/zip',
    };

    return types[ext] ?? 'application/octet-stream';
  }

  // ==========================================
  // 10. UPLOAD IMAGE / VIDEO / DOCUMENT
  // ==========================================

  Future<String> uploadFile({
    required Uint8List bytes,
    required String fileName,
    required String folder,
  }) async {
    final c = _requireClient;
    final uid = currentUser?.id;

    if (uid == null) {
      throw Exception('Vui lòng đăng nhập trước khi tải tệp.');
    }

    if (bytes.isEmpty) {
      throw Exception('Tệp tải lên không có dữ liệu.');
    }

    if (fileName.trim().isEmpty) {
      throw Exception('Tên tệp không hợp lệ.');
    }

    const maxBytes = 50 * 1024 * 1024;

    if (bytes.length > maxBytes) {
      throw Exception('Tệp vượt quá giới hạn 50 MB.');
    }

    final safeName = fileName
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');

    final safeFolder = folder.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    if (!const ['images', 'videos', 'documents'].contains(safeFolder)) {
      throw Exception('Loại thư mục tải lên không hợp lệ.');
    }

    final timestamp = DateTime.now().microsecondsSinceEpoch;

    final path = '$uid/$safeFolder/${timestamp}_$safeName';

    try {
      await c.storage.from(storageBucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: _contentType(fileName),
              upsert: false,
              cacheControl: '3600',
            ),
          );

      return c.storage.from(storageBucket).getPublicUrl(path);
    } catch (e) {
      throw Exception('Tải tệp "$fileName" thất bại: $e');
    }
  }

  // ==========================================
  // 11. FETCH POSTS
  // ==========================================

  Future<List<Map<String, dynamic>>> fetchPosts() async {
    final rows = await _requireClient
        .from('posts')
        .select(
          'id, author_id, content, jlpt_tag, image_url, '
          'doc_url, doc_name, attachments, created_at',
        )
        .order('created_at', ascending: false)
        .limit(50);

    return List<Map<String, dynamic>>.from(rows);
  }

  // ==========================================
  // 12. FETCH PROFILES
  // ==========================================

  Future<List<Map<String, dynamic>>> fetchProfiles() async {
    final rows = await _requireClient
        .from('profiles')
        .select('id, display_name, jlpt_level, bio, avatar_url')
        .order('display_name');

    return List<Map<String, dynamic>>.from(rows);
  }

  // ==========================================
  // VỊ TRÍ TÌM HỌC VIÊN GẦN ĐÂY
  // ==========================================

  Future<void> updateMyNearbyLocation({required double latitude, required double longitude}) async {
    if (currentUser == null) throw Exception('Vui lòng đăng nhập.');
    await _requireClient.rpc('update_my_nearby_location', params: {
      'p_latitude': latitude, 'p_longitude': longitude,
    });
  }

  Future<List<Map<String, dynamic>>> findNearbyProfiles() async {
    if (currentUser == null) throw Exception('Vui lòng đăng nhập.');
    final rows = await _requireClient.rpc('find_nearby_profiles');
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> disableNearbySharing() async {
    if (currentUser == null) throw Exception('Vui lòng đăng nhập.');
    await _requireClient.rpc('disable_my_nearby_sharing');
  }

  // ==========================================
  // 13. CREATE POST
  // ==========================================

  Future<void> createPost({
    required String content,
    String? jlptTag,
    String? imageUrl,
    String? docUrl,
    String? docName,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    final uid = currentUser?.id;

    if (uid == null) {
      throw Exception('Vui lòng đăng nhập.');
    }

    final cleanContent = content.trim();

    if (cleanContent.isEmpty && attachments.isEmpty) {
      throw Exception('Bài đăng phải có nội dung hoặc tệp đính kèm.');
    }

    final safeAttachments = attachments.map((item) {
      return <String, dynamic>{
        'type': item['type']?.toString() ?? 'document',
        'url': item['url']?.toString() ?? '',
        'name': item['name']?.toString() ?? 'Tệp đính kèm',
        if (item['size'] != null) 'size': item['size'],
      };
    }).where((item) {
      return (item['url'] as String).isNotEmpty;
    }).toList();

    await _requireClient.from('posts').insert({
      'author_id': uid,
      'content': cleanContent,
      'jlpt_tag': jlptTag ?? 'N5',
      'image_url': _nullableText(imageUrl),
      'doc_url': _nullableText(docUrl),
      'doc_name': _nullableText(docName),
      'attachments': safeAttachments,
    });
  }

  Future<void> deletePost(String postId) async {
    final uid = currentUser?.id;
    if (uid == null) {
      throw Exception('Vui lòng đăng nhập.');
    }

    final deleted = await _requireClient
        .from('posts')
        .delete()
        .eq('id', postId)
        .eq('author_id', uid)
        .select('id');

    if (deleted.isEmpty) {
      throw Exception('Không thể xóa bài viết. Bạn chỉ xóa được bài của mình.');
    }
  }

  static String? _nullableText(String? value) {
    final result = value?.trim() ?? '';
    return result.isEmpty ? null : result;
  }

  // ==========================================
  // 14. FRIEND REQUEST
  // ==========================================

  Future<List<Map<String, dynamic>>> fetchFriendships() async {
    final uid = currentUser?.id;
    if (uid == null) throw Exception('Vui lòng đăng nhập.');

    final rows = await _requireClient
        .from('friendships')
        .select()
        .or('requester_id.eq.$uid,addressee_id.eq.$uid');

    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> sendFriendRequest(String targetId) async {
    final uid = currentUser?.id;
    if (uid == null) throw Exception('Vui lòng đăng nhập.');
    if (uid == targetId) {
      throw Exception('Không thể kết bạn với chính mình.');
    }

    final existing = await _requireClient
        .from('friendships')
        .select('id,status,requester_id,addressee_id')
        .or(
          'and(requester_id.eq.$uid,addressee_id.eq.$targetId),'
          'and(requester_id.eq.$targetId,addressee_id.eq.$uid)',
        );

    if (existing.isNotEmpty) {
      final row = Map<String, dynamic>.from(existing.first);
      final status = row['status'];

      if (status == 'accepted') {
        throw Exception('Hai bạn đã là bạn bè.');
      }

      if (row['requester_id'] == targetId &&
          row['addressee_id'] == uid &&
          status == 'pending') {
        await acceptFriendRequest(row['id']);
        return;
      }

      if (status == 'pending') {
        throw Exception('Lời mời kết bạn đã được gửi trước đó.');
      }

      await _requireClient.from('friendships').delete().eq('id', row['id']);
    }

    await _requireClient.from('friendships').insert({
      'requester_id': uid,
      'addressee_id': targetId,
      'status': 'pending',
    });
  }

  Future<void> acceptFriendRequest(dynamic requestId) async {
    final uid = currentUser?.id;
    if (uid == null) throw Exception('Vui lòng đăng nhập.');

    await _requireClient
        .from('friendships')
        .update({
          'status': 'accepted',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', requestId)
        .eq('addressee_id', uid)
        .eq('status', 'pending');
  }

  Future<void> rejectFriendRequest(dynamic requestId) async {
    final uid = currentUser?.id;
    if (uid == null) throw Exception('Vui lòng đăng nhập.');

    await _requireClient
        .from('friendships')
        .update({
          'status': 'rejected',
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', requestId)
        .eq('addressee_id', uid)
        .eq('status', 'pending');
  }

  // ==========================================
  // 15. REALTIME MESSAGES
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchMessagesWith(
    String peerId,
  ) {
    final c = client;
    final uid = currentUser?.id;

    if (c == null || uid == null) {
      return const Stream.empty();
    }

    return c
        .from('messages')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: true)
        .map((rows) {
          return rows.where((message) {
            final sender = message['sender_id']?.toString();
            final receiver = message['receiver_id']?.toString();

            return (sender == uid && receiver == peerId) ||
                (sender == peerId && receiver == uid);
          }).toList();
        });
  }

  // ==========================================
  // 16. UNREAD MESSAGES
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchUnreadMessages() {
    final c = client;
    final uid = currentUser?.id;

    if (c == null || uid == null) {
      return const Stream.empty();
    }

    return c.from('messages').stream(primaryKey: ['id']).map((rows) {
      return rows.where((message) {
        return message['receiver_id']?.toString() == uid &&
            message['read_at'] == null;
      }).toList();
    });
  }

  Future<int> markMessagesRead(String peerId) async {
    if (currentUser == null) {
      throw Exception('Vui lòng đăng nhập.');
    }

    final result = await _requireClient.rpc(
      'mark_messages_read',
      params: {'p_peer_id': peerId},
    );

    if (result is num) return result.toInt();
    return int.tryParse(result.toString()) ?? 0;
  }

  // ==========================================
  // 16. SEND MESSAGE
  // ==========================================

  Future<void> sendMessage({
    required String receiverId,
    required String content,
  }) async {
    final uid = currentUser?.id;

    if (uid == null) {
      throw Exception('Vui lòng đăng nhập.');
    }

    if (content.trim().isEmpty) {
      throw Exception('Tin nhắn không được để trống.');
    }

    await _requireClient.from('messages').insert({
      'sender_id': uid,
      'receiver_id': receiverId,
      'content': content.trim(),
    });
  }
}
