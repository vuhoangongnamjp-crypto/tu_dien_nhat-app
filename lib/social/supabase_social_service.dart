import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseSocialService {
  SupabaseSocialService._();

  static final SupabaseSocialService instance =
      SupabaseSocialService._();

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

  static Future<void> initialize() async {
    if (_initialized) return;

    if (!isConfigured) {
      initializationError =
          'Supabase URL hoặc Publishable Key không hợp lệ.';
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
      initializationError = e.toString();

      debugPrint('SUPABASE ERROR: $e');
      debugPrintStack(stackTrace: stack);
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

  Stream<AuthState>? get authStateChanges =>
      client?.auth.onAuthStateChange;

  // ==========================================
  // 4. EMAIL LOGIN
  // ==========================================

  Future<void> signInWithEmail(
    String email,
    String password,
  ) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw Exception('Vui lòng nhập Email và mật khẩu.');
    }

    await _requireClient.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  // ==========================================
  // 5. EMAIL REGISTER
  // ==========================================

  Future<void> signUpWithEmail({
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

    final response = await c.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': displayName.trim(),
        'jlpt_level': jlptLevel,
      },
    );

    final user = response.user;

    if (user != null) {
      await c.from('profiles').upsert({
        'id': user.id,
        'display_name': displayName.trim(),
        'jlpt_level': jlptLevel,
      });
    }
  }

  // ==========================================
  // 6. GOOGLE / FACEBOOK LOGIN
  // ==========================================

  Future<void> signInWithOAuth(OAuthProvider provider) async {
    await _requireClient.auth.signInWithOAuth(
      provider,
      redirectTo: kIsWeb ? Uri.base.origin : null,
    );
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
  // 9. UPLOAD FILE / IMAGE
  // ==========================================

  Future<String?> uploadFile({
    required Uint8List bytes,
    required String fileName,
    required String folder,
  }) async {
    final c = _requireClient;
    final uid = currentUser?.id;

    if (uid == null) {
      throw Exception('Vui lòng đăng nhập trước.');
    }

    final safeName = fileName.replaceAll(
      RegExp(r'[^a-zA-Z0-9._-]'),
      '_',
    );

    final safeFolder = folder.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    final path =
        '$uid/$safeFolder/${DateTime.now().millisecondsSinceEpoch}_$safeName';

    await c.storage
        .from('community-media')
        .uploadBinary(path, bytes);

    return c.storage
        .from('community-media')
        .getPublicUrl(path);
  }

  // ==========================================
  // 10. FETCH POSTS
  // ==========================================

  Future<List<Map<String, dynamic>>> fetchPosts() async {
    final rows = await _requireClient
        .from('posts')
        .select(
          'id, author_id, content, jlpt_tag, image_url, doc_url, doc_name, created_at',
        )
        .order('created_at', ascending: false)
        .limit(50);

    return List<Map<String, dynamic>>.from(rows);
  }

  // ==========================================
  // 11. FETCH PROFILES
  // ==========================================

  Future<List<Map<String, dynamic>>> fetchProfiles() async {
    final rows = await _requireClient
        .from('profiles')
        .select('id, display_name, jlpt_level, bio')
        .order('display_name');

    return List<Map<String, dynamic>>.from(rows);
  }

  // ==========================================
  // 12. CREATE POST
  // ==========================================

  Future<void> createPost({
    required String content,
    String? jlptTag,
    String? imageUrl,
    String? docUrl,
    String? docName,
  }) async {
    final uid = currentUser?.id;

    if (uid == null) {
      throw Exception('Vui lòng đăng nhập.');
    }

    await _requireClient.from('posts').insert({
      'author_id': uid,
      'content': content.trim(),
      'jlpt_tag': jlptTag,
      'image_url': _nullableText(imageUrl),
      'doc_url': _nullableText(docUrl),
      'doc_name': _nullableText(docName),
    });
  }

  static String? _nullableText(String? value) {
    final result = value?.trim() ?? '';
    return result.isEmpty ? null : result;
  }

  // ==========================================
  // 13. FRIEND REQUEST
  // ==========================================

  Future<void> sendFriendRequest(String targetId) async {
    final uid = currentUser?.id;

    if (uid == null) {
      throw Exception('Vui lòng đăng nhập.');
    }

    if (uid == targetId) return;

    await _requireClient.from('friendships').upsert({
      'requester_id': uid,
      'addressee_id': targetId,
      'status': 'pending',
    });
  }

  // ==========================================
  // 14. REALTIME MESSAGES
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
  // 15. SEND MESSAGE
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
