import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart'
    show
        rootBundle,
        Clipboard,
        ClipboardData,
        LogicalKeyboardKey,
        KeyDownEvent,
        KeyUpEvent,
        HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthState, User, FileOptions;

import '../features/kagoshima_roleplay/game_sfx.dart';
import '../features/kagoshima_roleplay/minami_rpg_multiplayer.dart';
import '../social/japanese_social_hub.dart' show SocialAuthDialog;
import '../social/supabase_social_service.dart';
import '../features/kagoshima_roleplay/hybrid_kagoshima_3d_preview.dart';
import '../features/kagoshima_roleplay/kagoshima_roleplay_data.dart';
import '../features/kagoshima_roleplay/roleplay_world.dart';
import '../tts_reader.dart';
import '../utils/browser_environment.dart';
import '../widgets/minami_logo_mark.dart';
import 'minami_section_navigation.dart';

/// Kagoshima roleplay street: walk a stylized 2D street, tap a location,
/// and hold a scripted Japanese conversation with an AI-roleplay local.
/// Tap choices always work (including the Facebook in-app browser);
/// microphone replies need Safari/Chrome and degrade to guidance text.
class MinamiKagoshimaRoleplayScreen extends StatefulWidget {
  const MinamiKagoshimaRoleplayScreen({
    super.key,
    this.micEnabled = true,
    this.facebookWebview,
    @visibleForTesting this.testAuthenticated = false,
    @visibleForTesting this.testUnauthenticated = false,
    @visibleForTesting this.testCharacterSetup = false,
  });

  /// False forces the microphone-unavailable guidance (used in tests).
  final bool micEnabled;

  /// Override Facebook in-app detection (used in tests).
  final bool? facebookWebview;

  /// Allows existing widget tests to exercise gameplay without a live OAuth session.
  /// Production entry points must leave this false; the member gate remains the default.
  @visibleForTesting
  final bool testAuthenticated;

  /// Renders the locked member gate in widget tests without starting Supabase timers.
  @visibleForTesting
  final bool testUnauthenticated;

  @visibleForTesting
  final bool testCharacterSetup;

  @override
  State<MinamiKagoshimaRoleplayScreen> createState() =>
      _MinamiKagoshimaRoleplayScreenState();
}

class _MinamiKagoshimaRoleplayScreenState
    extends State<MinamiKagoshimaRoleplayScreen> {
  static const _pointsKey = 'kagoshima_roleplay_points';
  static const _doneKey = 'kagoshima_roleplay_done';

  final stt.SpeechToText _speech = stt.SpeechToText();
  StreamSubscription<AuthState>? _gameAuthSubscription;
  bool _authReady = false;
  User? _gameUser;
  String? _gameUserName;
  String? _gameCharacterGender;
  String? _gameAvatarUrl;
  Uint8List? _selectedAvatarBytes;
  String? _selectedAvatarName;
  bool _savingCharacterSetup = false;
  MinamiRpgMultiplayerService? _rpgMultiplayer;
  Duration _lastRpgBroadcast = Duration.zero;
  String? _lastShownRpgGreeting;

  bool _authInitializationFailed = false;

  Future<void> _initializeGameAccess() async {
    final auth = SupabaseSocialService.instance;
    if (mounted) {
      setState(() {
        _authReady = false;
        _authInitializationFailed = false;
      });
    }
    try {
      await SupabaseSocialService.initialize().timeout(
        const Duration(seconds: 10),
      );
      if (!mounted) return;
      if (auth.client == null) {
        setState(() {
          _authReady = true;
          _authInitializationFailed = true;
        });
        return;
      }
      await _gameAuthSubscription?.cancel();
      _gameAuthSubscription = auth.authStateChanges?.listen(
        (state) => unawaited(_setGameUser(state.session?.user)),
        onError: (_) {
          if (mounted) {
            setState(() {
              _authReady = true;
              _authInitializationFailed = true;
            });
          }
        },
      );
      await _setGameUser(auth.currentUser);
    } on TimeoutException {
      if (mounted) {
        setState(() {
          _authReady = true;
          _authInitializationFailed = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _authReady = true;
          _authInitializationFailed = true;
        });
      }
    }
  }

  Future<void> _setGameUser(User? user) async {
    String? displayName;
    if (user != null) {
      _gameCharacterGender = null;
      _gameAvatarUrl = null;
      final metadata = user.userMetadata ?? const <String, dynamic>{};
      for (final key in ['full_name', 'name', 'display_name', 'preferred_username']) {
        final value = metadata[key]?.toString().trim();
        if (value != null && value.isNotEmpty) {
          displayName = value;
          break;
        }
      }
      try {
        final profile = await SupabaseSocialService.instance.client!
            .from('profiles')
            .select('display_name, game_character_gender, avatar_url')
            .eq('id', user.id)
            .maybeSingle();
        final value = profile?['display_name']?.toString().trim();
        if (displayName == null && value != null && value.isNotEmpty) {
          displayName = value;
        }
        _gameCharacterGender = profile?['game_character_gender']?.toString();
        _gameAvatarUrl = profile?['avatar_url']?.toString();
      } catch (_) {
        // OAuth-only accounts may not have a profiles row yet.
      }
      displayName ??= user.email?.split('@').first;
      displayName ??= 'Thành viên MINAMI';
    }
    if (!mounted) return;
    if (user == null) {
      _gameCharacterGender = null;
      _gameAvatarUrl = null;
      _selectedAvatarBytes = null;
      _selectedAvatarName = null;
      _joyInput = const Vec(0, 0);
      _keys.clear();
      _stopAllAudio();
      _stopMicSession();
    }
    setState(() {
      _gameUser = user;
      _gameUserName = displayName;
      _authReady = true;
    });
    if (user == null) {
      final service = _rpgMultiplayer;
      _rpgMultiplayer = null;
      if (service != null) {
        service.removeListener(_onRpgPlayersChanged);
        service.dispose();
      }
    } else if (_gameCharacterGender != null) {
      unawaited(_connectRpgMultiplayer());
    }
  }

  Future<void> _connectRpgMultiplayer() async {
    final user = _gameUser;
    final gender = _gameCharacterGender;
    if (user == null || gender == null) return;
    final client = SupabaseSocialService.instance.client;
    if (client == null) return;
    final service = _rpgMultiplayer ??= MinamiRpgMultiplayerService(
      client: client,
      user: user,
    );
    service.removeListener(_onRpgPlayersChanged);
    service.addListener(_onRpgPlayersChanged);
    try {
      await service.joinScene(
        sceneId: _world.scene.id,
        displayName: _gameUserName ?? 'Thành viên MINAMI',
        gender: gender,
        avatarUrl: _gameAvatarUrl,
        x: _world.player.position.x,
        y: _world.player.position.y,
      );
      await service.sendPosition(
        x: _world.player.position.x,
        y: _world.player.position.y,
      );
    } catch (_) {
      // Realtime is optional: connection failures must never block local play.
    }
  }

  void _onRpgPlayersChanged() {
    if (!mounted) return;
    setState(() {});
    final greeting = _rpgMultiplayer?.latestGreeting;
    if (greeting != null && greeting != _lastShownRpgGreeting) {
      _lastShownRpgGreeting = greeting;
      _showGameMessage('$greeting gửi lời chào đến bạn!');
    }
  }

  Future<void> _pickGameAvatar() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;
      final fileSize = file.lengthSync() ?? await file.length();
      if (fileSize != null && fileSize > 5 * 1024 * 1024) {
        _showGameMessage('Ảnh đại diện tối đa 5 MB nhé.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _showGameMessage('Không đọc được ảnh. Bạn có thể thử ảnh JPG hoặc PNG khác.');
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        _showGameMessage('Ảnh đại diện tối đa 5 MB nhé.');
        return;
      }
      setState(() {
        _selectedAvatarBytes = bytes;
        _selectedAvatarName = file.name;
      });
    } catch (_) {
      _showGameMessage('Chưa thể chọn ảnh trên thiết bị này. Bạn vẫn có thể dùng nhân vật mẫu.');
    }
  }

  void _showGameMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _saveCharacterSetup() async {
    final user = _gameUser;
    final gender = _gameCharacterGender;
    if (user == null || gender == null || _savingCharacterSetup) return;
    setState(() => _savingCharacterSetup = true);
    try {
      var avatarUrl = _gameAvatarUrl;
      final bytes = _selectedAvatarBytes;
      if (bytes != null) {
        final name = (_selectedAvatarName ?? 'avatar.jpg').toLowerCase();
        final extension = name.endsWith('.png')
            ? 'png'
            : (name.endsWith('.webp')
                ? 'webp'
                : (name.endsWith('.heic') ? 'heic' : 'jpg'));
        final mime = extension == 'png'
            ? 'image/png'
            : (extension == 'webp'
                ? 'image/webp'
                : (extension == 'heic' ? 'image/heic' : 'image/jpeg'));
        final path =
            '${user.id}/game-avatar-${DateTime.now().millisecondsSinceEpoch}.$extension';
        final storage = SupabaseSocialService.instance.client!.storage
            .from('community-media');
        await storage.uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: mime, upsert: false),
        );
        avatarUrl = storage.getPublicUrl(path);
      }
      await SupabaseSocialService.instance.client!.from('profiles').upsert({
        'id': user.id,
        'display_name': _gameUserName,
        'game_character_gender': gender,
        'avatar_url': avatarUrl,
      }, onConflict: 'id');
      if (!mounted) return;
      setState(() {
        _gameAvatarUrl = avatarUrl;
        _selectedAvatarBytes = null;
        _selectedAvatarName = null;
      });
      await _connectRpgMultiplayer();
      _showGameMessage(
        avatarUrl == null
            ? 'Đã lưu nhân vật mẫu. Bạn có thể thêm ảnh đại diện bất cứ lúc nào.'
            : 'Đã lưu nhân vật và ảnh đại diện MINAMI RPG.',
      );
    } catch (error) {
      _showGameMessage('Chưa lưu được nhân vật: $error');
    } finally {
      if (mounted) setState(() => _savingCharacterSetup = false);
    }
  }

  Widget _characterSetup() {
    final hasPhoto = _selectedAvatarBytes != null || _gameAvatarUrl != null;
    ImageProvider? avatarImage;
    if (_selectedAvatarBytes != null) {
      avatarImage = MemoryImage(_selectedAvatarBytes!);
    } else if (_gameAvatarUrl != null && _gameAvatarUrl!.isNotEmpty) {
      avatarImage = NetworkImage(_gameAvatarUrl!);
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.person_pin_circle_rounded,
                      size: 48, color: Color(0xFF963D43)),
                  const SizedBox(height: 10),
                  const Text(
                    'Tạo nhân vật MINAMI RPG',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Chào ${_gameUserName ?? 'bạn'}! Chọn nhân vật nam hoặc nữ trước khi vào thế giới 3D.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _characterChoice(
                          gender: 'male',
                          title: 'Nam',
                          icon: Icons.man_rounded,
                          description: 'Nhân vật nam',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _characterChoice(
                          gender: 'female',
                          title: 'Nữ',
                          icon: Icons.woman_rounded,
                          description: 'Nhân vật nữ',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: const Color(0xFFE9E3DB),
                    backgroundImage: avatarImage,
                    child: avatarImage == null
                        ? const Icon(Icons.add_a_photo_outlined,
                            size: 30, color: Color(0xFF765F52))
                        : null,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Ảnh đại diện (không bắt buộc)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Bạn có thể tải ảnh để cá nhân hoá hồ sơ; ảnh sẽ hiển thị với người chơi khác. Không tải ảnh vẫn chơi bình thường bằng nhân vật mẫu đã chọn.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, height: 1.4),
                  ),
                  TextButton.icon(
                    onPressed: _savingCharacterSetup ? null : _pickGameAvatar,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(hasPhoto ? 'Đổi ảnh đại diện' : 'Chọn ảnh từ thiết bị'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _gameCharacterGender == null ||
                              _savingCharacterSetup
                          ? null
                          : _saveCharacterSetup,
                      icon: _savingCharacterSetup
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        _savingCharacterSetup
                            ? 'Đang lưu…'
                            : 'Vào thế giới 3D',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _characterChoice({
    required String gender,
    required String title,
    required IconData icon,
    required String description,
  }) {
    final selected = _gameCharacterGender == gender;
    return InkWell(
      key: Key('rpg-character-$gender'),
      borderRadius: BorderRadius.circular(16),
      onTap: _savingCharacterSetup
          ? null
          : () => setState(() => _gameCharacterGender = gender),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFF7E8E6)
              : const Color(0xFFF5F3EF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? const Color(0xFF963D43)
                : const Color(0xFFD8D2CA),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon, size: 42, color: const Color(0xFF765F52)),
            const SizedBox(height: 6),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(description, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Future<void> _openGameLogin() async {
    final auth = SupabaseSocialService.instance;
    try {
      await SupabaseSocialService.initialize().timeout(
        const Duration(seconds: 10),
      );
      if (auth.client == null) {
        _showGameMessage(
          'Dịch vụ đăng nhập đang tạm thời chưa phản hồi. Hãy thử kết nối lại sau nhé.',
        );
        return;
      }
      if (!mounted) return;
      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const SocialAuthDialog(googleOnly: true),
      );
      await _setGameUser(auth.currentUser);
    } on TimeoutException {
      _showGameMessage('Kết nối tài khoản đang chậm. Bạn thử lại sau ít giây nhé.');
    } catch (_) {
      _showGameMessage('Chưa kết nối được tài khoản MINAMI. Hãy thử lại nhé.');
    }
  }

  Widget _memberGate() {
    final auth = SupabaseSocialService.instance;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_person_rounded, size: 58, color: Color(0xFF963D43)),
                  const SizedBox(height: 14),
                  const Text('MINAMI RPG dành cho thành viên',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Text(
                    !_authReady
                        ? 'Đang kiểm tra tài khoản MINAMI…'
                        : 'Bạn cần đăng nhập hoặc đăng ký thành viên để vào game. Nhân vật trong game sẽ hiển thị tên tài khoản của bạn.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(height: 1.5),
                  ),
                  if (_authReady &&
                      (_authInitializationFailed ||
                          SupabaseSocialService.initializationError != null)) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Dịch vụ tài khoản chưa phản hồi. Bạn có thể thử kết nối lại; game sẽ không bị treo ở màn hình tải.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: !_authReady
                          ? null
                          : (_authInitializationFailed ||
                                  SupabaseSocialService.initializationError != null
                              ? _initializeGameAccess
                              : _openGameLogin),
                      icon: Icon(
                        _authInitializationFailed ||
                                SupabaseSocialService.initializationError != null
                            ? Icons.refresh_rounded
                            : Icons.g_mobiledata,
                        size: 28,
                      ),
                      label: Text(
                        _authInitializationFailed ||
                                SupabaseSocialService.initializationError != null
                            ? 'Thử kết nối lại'
                            : 'Đăng nhập / đăng ký bằng Google',
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Lần đầu dùng Google sẽ tự tạo tài khoản thành viên MINAMI. '
                    'Bạn không cần đăng ký email và mật khẩu riêng.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('Quay lại'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  RoleplayCharacter? _active;
  int _stepIndex = 0;
  int _questPoints = 0;
  ReplyChoice? _lastChoice;
  final List<ReplyChoice> _triedSentences = [];
  bool _questFinished = false;

  int _totalPoints = 0;
  Set<String> _completed = {};

  bool _hintShown = false;
  bool _hintUsedThisStep = false;
  Timer? _hintTimer;

  bool _listening = false;
  String _recognized = '';
  String? _micMessage;

  /// Continuous listening: the player asked for the mic, so browser
  /// session drops / unclear finals restart listening instead of ending
  /// the turn. Stops on a clear match, manual stop, or 3 unclear tries.
  bool _wantListening = false;
  bool _pushToTalk = false;
  bool _micStarting = false;
  int _micRestarts = 0;
  int _micUnclearTries = 0;
  Timer? _micRestartTimer;

  /// Recent sound levels (0..1) for the waveform bars.
  final List<double> _soundLevels = List.filled(24, 0.08);

  String _cityId = 'kagoshima';

  /// Adjustable third-person camera zoom (buttons in scene corner).
  double _cameraZoom = 0.92;

  /// First-person toggle: hides the player figure and pushes the camera
  /// in, like standing there yourself (nice inside Tenmangu/combini).
  bool _firstPerson = false;

  /// Lite mode for weak phones: skips parallax layers, petals,
  /// lighting wash and ambient crowds. 2.5D side-scrolling stays.
  bool _liteEffects = false;

  /// Start outdoor exploration in hybrid 3D; 2.5D remains a safe gameplay fallback.
  bool _hybrid3dPreview = kIsWeb;

  /// Audio race guard (DazaifuAudioPlayer equivalent): every playLine /
  /// stopAll bumps the token; stale async audio never overlaps.
  int _audioPlayToken = 0;
  bool _audioUnlocked = false;
  bool _muted = false;
  double _volume = 0.8;
  String _audioState = 'idle'; // idle | sfx | audio | tts
  String? _lastSpokenJa;

  void _setAudioState(String state) {
    if (mounted && _audioState != state) {
      setState(() => _audioState = state);
    } else {
      _audioState = state;
    }
  }

  Future<void> _saveAudioPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('game_audio_muted', _muted);
      await prefs.setDouble('game_audio_volume', _volume);
    } catch (_) {}
  }

  void _stopAllAudio() {
    _audioPlayToken++;
    TtsReader.stop(); // mute/stop cancels speechSynthesis too
    _setAudioState('idle');
  }

  /// Play a line: try audio_base+audioKey.mp3 in future, fall back to
  /// Japanese TTS now; soft sfx after 120ms at low volume.
  Future<void> _playLine(String ja, {String? audioKey}) async {
    final token = ++_audioPlayToken;
    await TtsReader.stop();
    if (token != _audioPlayToken) return;
    if (_muted || _volume <= 0) return;
    _lastSpokenJa = ja;
    // No MP3 files yet (dazaifuAudioPath(audioKey)) -> TTS fallback.
    _setAudioState('tts');
    TtsReader.speakJapanese(ja);
    Future.delayed(const Duration(milliseconds: 120), () {
      if (token == _audioPlayToken && !_muted) {
        _setAudioState('sfx');
        playGameSfx(GameSfx.softChime, volume: 0.45 * _volume);
        Future.delayed(const Duration(milliseconds: 500), () {
          if (token == _audioPlayToken) _setAudioState('idle');
        });
      }
    });
  }

  /// Ambient street-life clock; repaints only the world painter.
  final ValueNotifier<double> _ambient = ValueNotifier(0);
  int _ambientFramesLeft = 0;

  List<RoleplayLocation> get _locations =>
      _cityId == 'dazaifu' ? dazaifuLocations : kagoshimaLocations;
  List<RoleplayCharacter> get _characters =>
      _cityId == 'dazaifu' ? dazaifuCharacters : kagoshimaCharacters;
  static const _allCharacters = [...kagoshimaCharacters, ...dazaifuCharacters];

  late final WorldEngine _world = WorldEngine(
    scenes: {
      'street': buildStreetScene(),
      for (final l in kagoshimaLocations)
        l.id: buildInteriorScene(l.id, l.nameVi),
      'dazaifu-street': buildDazaifuStreetScene(),
      for (final l in dazaifuLocations)
        l.id: buildInteriorScene(
          l.id,
          l.nameVi,
          returnSceneId: 'dazaifu-street',
          returnSpawn: dazaifuDoorSpawn(l.id),
        ),
    },
  );

  void _switchCity(String cityId) {
    _stopAllAudio();
    if (_cityId == cityId) return;
    setState(() {
      _cityId = cityId;
      _hybrid3dPreview = kIsWeb;
      _active = null;
      _questFinished = false;
      _sceneToast = cityId == 'dazaifu'
          ? 'Chào mừng đến Dazaifu! Đi dạo trên đường hàng cây anh đào vào trường của Nam.'
          : 'Bạn đã về phố Kagoshima.';
    });
    _ambientFramesLeft = 900;
    _ensureTicker();
    _world.teleport(
      cityId == 'dazaifu' ? 'dazaifu-street' : 'street',
      cityId == 'dazaifu'
          ? dazaifuDoorSpawn('dz-gate')
          : streetDoorSpawn('tenmonkan'),
    );
    unawaited(_connectRpgMultiplayer());
  }

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;
  Vec _joyInput = const Vec(0, 0);
  Offset? _joyOrigin; // floating joystick base (local px)
  final Set<LogicalKeyboardKey> _keys = {};
  final FocusNode _gameFocus = FocusNode();
  String? _sceneToast;

  Vec get _input {
    var x = _joyInput.x, y = _joyInput.y;
    if (_keys.contains(LogicalKeyboardKey.arrowLeft) ||
        _keys.contains(LogicalKeyboardKey.keyA)) x -= 1;
    if (_keys.contains(LogicalKeyboardKey.arrowRight) ||
        _keys.contains(LogicalKeyboardKey.keyD)) x += 1;
    if (_keys.contains(LogicalKeyboardKey.arrowUp) ||
        _keys.contains(LogicalKeyboardKey.keyW)) y -= 1;
    if (_keys.contains(LogicalKeyboardKey.arrowDown) ||
        _keys.contains(LogicalKeyboardKey.keyS)) y += 1;
    return Vec(x, y);
  }

  void _ensureTicker() {
    if (_ticker != null && !_ticker!.isActive) {
      _lastTick = Duration.zero;
      _ticker!.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0 || dt > 0.1) return;
    _ambient.value += dt;
    if (_ambientFramesLeft > 0) _ambientFramesLeft--;
    final before = _world.player.position;
    final door = _world.update(dt, _input);
    if (_rpgMultiplayer != null &&
        _world.player.moving &&
        elapsed - _lastRpgBroadcast >= const Duration(milliseconds: 140)) {
      _lastRpgBroadcast = elapsed;
      unawaited(_rpgMultiplayer!.sendPosition(
        x: _world.player.position.x,
        y: _world.player.position.y,
      ));
    }
    if (door != null) {
      _ambientFramesLeft = 900;
      unawaited(_connectRpgMultiplayer());
    }
    if (door != null) {
      // Combini-style ting-tong whenever a door is crossed.
      playGameSfx(GameSfx.doorChime);
      _sceneToast = _world.scene.isInterior
          ? 'Bạn đã vào ${_world.scene.nameVi}. Đi lại gần nhân vật để nói chuyện.'
          : (_world.scene.id == 'dazaifu-street'
              ? 'Bạn đã ra đường hàng cây anh đào Dazaifu.'
              : 'Bạn đã ra phố Kagoshima.');
    }
    if (door != null ||
        before.distanceTo(_world.player.position) > 0.01 ||
        _world.player.moving) {
      if (mounted) setState(() {});
    }
    // Stop the loop when idle so the page can settle / save battery.
    // Ambient life runs a few seconds after entering a scene, then rests.
    if (_input.length < 0.08 &&
        _world.moveTarget == null &&
        _ambientFramesLeft <= 0) {
      _ticker?.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    minamiHideSectionNavigation.value = true;
    _loadProgress();
    if (widget.testAuthenticated || widget.testUnauthenticated || widget.testCharacterSetup) {
      _authReady = true;
      if (widget.testAuthenticated || widget.testCharacterSetup) {
        _gameUserName = 'Thành viên kiểm thử';
      }
    } else {
      _initializeGameAccess();
    }
    _ticker = Ticker(_onTick);
    _ambientFramesLeft = 900;
    _ensureTicker();
  }

  @override
  void dispose() {
    minamiHideSectionNavigation.value = false;
    _hintTimer?.cancel();
    _micRestartTimer?.cancel();
    _gameAuthSubscription?.cancel();
    final multiplayer = _rpgMultiplayer;
    if (multiplayer != null) {
      multiplayer.removeListener(_onRpgPlayersChanged);
      multiplayer.dispose();
    }
    _ticker?.dispose();
    // FocusNode is left to GC: disposing while the Focus widget is still
    // finalizing throws in this Flutter version.
    _speech.cancel();
    TtsReader.stop();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _totalPoints = prefs.getInt(_pointsKey) ?? 0;
        _completed = (prefs.getStringList(_doneKey) ?? []).toSet();
        _muted = prefs.getBool('game_audio_muted') ?? false;
        _volume = (prefs.getDouble('game_audio_volume') ?? 0.8).clamp(0.0, 1.0);
      });
    } catch (_) {
      // Progress is a nice-to-have; the game works without it.
    }
  }

  Future<void> _saveProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_pointsKey, _totalPoints);
      await prefs.setStringList(_doneKey, _completed.toList());
    } catch (_) {}
  }

  void _startQuest(RoleplayCharacter character) {
    _stopMicSession();
    // Keep the player's spot when already inside (no position reset);
    // only place them when coming from the quest list / street.
    if (_world.player.sceneId != character.locationId) {
      _world.teleport(character.locationId, const Vec(450, 300));
    }
    setState(() {
      _hybrid3dPreview = false;
      _active = character;
      _stepIndex = 0;
      _questPoints = 0;
      _triedSentences.clear();
      _lastChoice = null;
      _questFinished = false;
      _recognized = '';
      _micMessage = null;
      _hintShown = false;
      _hintUsedThisStep = false;
    });
    _lastSpokenJa = character.steps.first.npcJa;
    unawaited(_connectRpgMultiplayer());
    _armHintTimer();
  }

  /// Beginners who cannot answer get a suggested sentence automatically
  /// after a while, with no harsh penalty.
  void _armHintTimer() {
    _hintTimer?.cancel();
    _ticker?.dispose();
    // FocusNode is left to GC: disposing while the Focus widget is still
    // finalizing throws in this Flutter version.
    _hintTimer = Timer(const Duration(seconds: 45), () {
      if (!mounted || _active == null || _questFinished) return;
      if (_lastChoice == null && !_hintShown) {
        setState(() {
          _hintShown = true;
          _hintUsedThisStep = true;
        });
      }
    });
  }

  void _showHint() {
    setState(() {
      _hintShown = true;
      _hintUsedThisStep = true;
    });
  }

  ReplyChoice get _suggestedChoice {
    final step = _active!.steps[_stepIndex];
    return step.choices.reduce((a, b) => a.points >= b.points ? a : b);
  }

  void _choose(ReplyChoice choice) {
    _stopAllAudio();
    final character = _active;
    if (character == null || _lastChoice != null) return;
    _stopMicSession();
    _hintTimer?.cancel();
    // Using a hint only reduces points slightly (10 -> 7, 5 -> 4).
    final earned = _hintUsedThisStep && choice.points > 0
        ? (choice.points * 0.7).round()
        : choice.points;
    setState(() {
      _lastChoice = choice;
      _triedSentences.add(choice);
      _questPoints += earned;
      if (choice.points == 0) _hintShown = true;
    });
    // Register beep at the combini counter, ting for points, gentle
    // buzz when wrong — tiny synthesized SFX, no audio assets.
    if (character.locationId == 'combini' && _stepIndex >= 1) {
      playGameSfx(GameSfx.barcodeBeep);
    }
    // Companion feedback: one soft chime, never a penalty buzz.
    playGameSfx(GameSfx.softChime);
  }

  void _nextStep() {
    _stopAllAudio();
    final character = _active;
    if (character == null) return;
    _stopMicSession();
    _micUnclearTries = 0;
    if (_stepIndex + 1 >= character.steps.length) {
      final firstTime = !_completed.contains(character.id);
      setState(() {
        _questFinished = true;
        _lastChoice = null;
        _completed = {..._completed, character.id};
        if (firstTime) _totalPoints += _questPoints;
      });
      _saveProgress();
    } else {
      setState(() {
        _stepIndex++;
        _lastChoice = null;
        _recognized = '';
        _micMessage = null;
        _hintShown = false;
        _hintUsedThisStep = false;
      });
      _armHintTimer();
    }
  }

  Future<void> _speakNpc() async {
    final character = _active;
    if (character == null || _questFinished) return;
    await TtsReader.speakJapanese(character.steps[_stepIndex].npcJa);
  }

  void _stopMicSession() {
    _wantListening = false;
    _pushToTalk = false;
    _micRestarts = 0;
    _micRestartTimer?.cancel();
    if (_listening) {
      _speech.stop();
      _listening = false;
    }
  }

  Future<void> _toggleMic() async {
    if (_listening || _wantListening) {
      _stopMicSession();
      if (mounted) {
        setState(
          () => _micMessage =
              'Đã dừng mic. Chạm mic để nói lại, giữ mic để nói rồi thả, hoặc chạm chọn câu trả lời.',
        );
      }
      return;
    }
    await _startMic(pushToTalk: false);
  }

  Future<void> _startMic({required bool pushToTalk}) async {
    final character = _active;
    if (character == null || _questFinished || _lastChoice != null) return;
    if (!widget.micEnabled) {
      setState(
        () => _micMessage =
            'Mic chưa dùng được ở đây. Nếu bạn mở từ Facebook, hãy mở bằng Safari/Chrome để nói, hoặc chạm chọn câu trả lời bên dưới.',
      );
      return;
    }
    if (_micStarting || _listening) return;
    _micStarting = true;
    _wantListening = true;
    _pushToTalk = pushToTalk;
    bool available = false;
    try {
      available = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening') {
            setState(() => _listening = false);
            // Browser ended the session by itself: keep the turn alive.
            _scheduleMicRestart();
          }
        },
        onError: (error) {
          if (!mounted) return;
          setState(() => _listening = false);
          final msg = error.errorMsg.toLowerCase();
          final transient = !error.permanent ||
              msg.contains('no-speech') ||
              msg.contains('no speech') ||
              msg.contains('network') ||
              msg.contains('aborted') ||
              msg.contains('audio-capture');
          if (transient && _wantListening) {
            _scheduleMicRestart();
          } else {
            _wantListening = false;
            setState(
              () => _micMessage =
                  'Không nghe được mic. Hãy mở bằng Safari/Chrome và cho phép dùng micro, hoặc chạm chọn câu trả lời.',
            );
          }
        },
      ).timeout(const Duration(seconds: 10), onTimeout: () => false);
    } catch (_) {
      available = false;
    }
    _micStarting = false;
    if (!mounted) return;
    if (!available) {
      _wantListening = false;
      setState(
        () => _micMessage =
            'Trình duyệt này chưa cấp mic (Facebook trong điện thoại thường chặn mic). Hãy mở bằng Safari/Chrome để nói, hoặc chạm chọn câu trả lời bên dưới.',
      );
      return;
    }
    await _listenOnce();
  }

  void _scheduleMicRestart() {
    if (!_wantListening ||
        _pushToTalk ||
        !mounted ||
        _active == null ||
        _questFinished ||
        _lastChoice != null ||
        _micUnclearTries >= 3 ||
        _micRestarts >= 8) {
      return;
    }
    _micRestartTimer?.cancel();
    _micRestartTimer = Timer(const Duration(milliseconds: 450), () {
      if (!_wantListening || _listening || !mounted) return;
      _micRestarts++;
      _listenOnce();
    });
  }

  Future<void> _listenOnce() async {
    final character = _active;
    if (character == null || _questFinished || _lastChoice != null) return;
    setState(() {
      _listening = true;
      _micMessage = _pushToTalk
          ? 'Đang nghe… giữ mic, nói chậm và rõ, thả ra khi nói xong nhé.'
          : 'Đang nghe liên tục… nói gần mic, chậm và rõ, nơi yên tĩnh nhé. Chạm mic để dừng.';
    });
    try {
      await _speech.listen(
        onSoundLevelChange: (level) {
          if (!mounted) return;
          // speech_to_text levels are roughly -2..10 dB-ish on web.
          final normalized = ((level + 2) / 12).clamp(0.05, 1.0);
          setState(() {
            _soundLevels.removeAt(0);
            _soundLevels.add(normalized);
          });
        },
        onResult: (result) {
          if (!mounted) return;
          // Interim transcript: show words as they are heard.
          if (result.recognizedWords.trim().isNotEmpty) {
            setState(() {
              _recognized = result.recognizedWords;
              _soundLevels.removeAt(0);
              _soundLevels.add(0.55);
            });
          }
          if (!result.finalResult) return;
          final step = character.steps[_stepIndex];
          final alternatives = [
            for (final alt in result.alternates) alt.recognizedWords,
            result.recognizedWords,
          ];
          final match = matchSpokenInContext(
            alternatives,
            step.choices,
            locationId: character.locationId,
          );
          if (match.isClear) {
            _stopMicSession();
            if (match.partial) {
              setState(
                () => _micMessage =
                    'Nghe được cụm lịch sự “${match.heard}” — tốt lắm, tính là tiến bộ! '
                        'Lần sau nói cả câu mẫu “${step.choices[match.index].ja}” nhé.',
              );
            }
            _choose(step.choices[match.index]);
          } else {
            _micUnclearTries++;
            _showHint();
            final alts = alternatives
                .where((a) => a.trim().isNotEmpty)
                .take(3)
                .join(' / ');
            final keepListening =
                _wantListening && !_pushToTalk && _micUnclearTries < 3;
            setState(
              () => _micMessage =
                  'Máy nghe chưa rõ${alts.isEmpty ? '' : ': “$alts”'} — câu này nghe không liên quan tới ngữ cảnh, '
                      'có thể mic nghe nhầm, không tính là trả lời sai đâu. '
                      '${keepListening ? 'Mình vẫn đang nghe, bạn nói lại chậm hơn, gần mic nhé. ' : ''}'
                      'Xem gợi ý câu mẫu “${_suggestedChoice.ja}” bên trên hoặc chạm chọn câu trả lời.',
            );
            if (keepListening) {
              _scheduleMicRestart();
            } else {
              _stopMicSession();
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: 'ja-JP',
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 5),
          partialResults: true,
          cancelOnError: false,
          listenMode: stt.ListenMode.dictation,
        ),
      );
    } catch (_) {
      if (mounted) {
        _wantListening = false;
        setState(() {
          _listening = false;
          _micMessage =
              'Không mở được mic. Hãy thử Safari/Chrome hoặc chạm chọn câu trả lời.';
        });
      }
    }
  }

  Widget _micWaveform() {
    return Row(
      key: const Key('mic-waveform'),
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (final level in _soundLevels)
          Container(
            width: 4,
            height: 6 + level * 26,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              color: _listening
                  ? const Color(0xFFB3261E)
                  : const Color(0xFFD8D2CC),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }

  bool get _inFacebook => widget.facebookWebview ?? isFacebookInAppBrowser;

  Future<void> _copyGameLink() async {
    await Clipboard.setData(
      const ClipboardData(
        text:
            'https://tudien.nhatnguminami.online?utm_source=facebook&utm_medium=share&utm_campaign=game-nhap-vai',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Đã sao chép link. Dán vào Safari/Chrome để bật mic nói tiếng Nhật nhé!',
        ),
      ),
    );
  }

  Widget _facebookMicBanner() {
    return Container(
      key: const Key('facebook-mic-banner'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8C87A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.mic_off_rounded, color: Color(0xFF8A6D1F)),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Mic không dùng được trong Facebook. Bấm … ở góc trên, chọn “Mở bằng Safari/Chrome” để nói tiếng Nhật. Trong Facebook bạn vẫn đi lại và chạm chọn câu trả lời được.',
              style: TextStyle(height: 1.35, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            key: const Key('copy-game-link'),
            onPressed: _copyGameLink,
            icon: const Icon(Icons.link_rounded, size: 18),
            label: const Text('Sao chép link'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const MinamiAppBarTitle('Phố Nhật nhập vai MINAMI'),
        actions: [
          if (_gameUser != null)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Chip(
                avatar: const Icon(Icons.account_circle_rounded, size: 18),
                label: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Text(_gameUserName ?? 'Thành viên',
                    overflow: TextOverflow.ellipsis),
                ),
              ),
            ),
          Chip(
            avatar: const Icon(Icons.stars_rounded, size: 18),
            label: Text('$_totalPoints điểm'),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: widget.testCharacterSetup ? _characterSetup() : (!widget.testAuthenticated && (!_authReady || _gameUser == null)) ? _memberGate() : (!widget.testAuthenticated && _gameCharacterGender == null) ? _characterSetup() : ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          // Compact horizontal city selector (never stacks vertically).
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final city in roleplayCities)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: Key('city-${city.id}'),
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(
                        city.unlocked
                            ? Icons.location_city_rounded
                            : Icons.lock_rounded,
                        size: 15,
                      ),
                      label: Text(
                        city.unlocked
                            ? '${city.nameVi} ${city.nameJa}'
                            : '${city.nameVi} · ${city.noteVi}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      selected: _cityId == city.id,
                      onSelected:
                          city.unlocked ? (_) => _switchCity(city.id) : null,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (_inFacebook) ...[_facebookMicBanner(), const SizedBox(height: 8)],
          // Tall game scene; dialogue overlays its bottom edge.
          Stack(
            children: [
              _streetScene(),
              if (_active != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 560),
                    child: SingleChildScrollView(child: _dialoguePanel()),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_active == null) _questList(),
          const SizedBox(height: 8),
          const Text(
            '🎮 Chơi thử miễn phí · đăng nhập để lưu điểm, kết bạn và tìm bạn học cùng luyện hội thoại.',
            style: TextStyle(color: Color(0xFF963D43), height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _voiceControls() {
    final voice = _rpgMultiplayer;
    if (voice == null || !voice.voiceEnabled) {
      return Tooltip(
        message: 'Khi bật, micro truyền giọng nói tới người chơi bật voice ở gần bạn.',
        child: FilledButton.icon(
        key: const Key('rpg-voice-join'),
        onPressed: () async {
          try {
            await _connectRpgMultiplayer();
            await _rpgMultiplayer?.enableVoice();
          } catch (_) {
            _showGameMessage(
              'Chưa bật được micro. Hãy kiểm tra quyền micro và thử lại.',
            );
          }
        },
        icon: const Icon(Icons.mic_rounded, size: 18),
        label: const Text('Bật voice'),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF963D43),
          foregroundColor: Colors.white,
          visualDensity: VisualDensity.compact,
        ),
      ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white54),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Voice ${voice.voicePeerCount}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            IconButton(
              key: const Key('rpg-voice-mute'),
              tooltip: voice.voiceMuted ? 'Bật micro' : 'Tắt micro',
              visualDensity: VisualDensity.compact,
              color: Colors.white,
              icon: Icon(
                voice.voiceMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                size: 19,
              ),
              onPressed: () => voice.muteVoice(!voice.voiceMuted),
            ),
            IconButton(
              key: const Key('rpg-voice-leave'),
              tooltip: 'Rời voice',
              visualDensity: VisualDensity.compact,
              color: Colors.white,
              icon: const Icon(Icons.call_end_rounded, size: 19),
              onPressed: voice.leaveVoice,
            ),
          ],
        ),
      ),
    );
  }

  Widget _nearbyPlayersPanel() {
    final players = _rpgMultiplayer?.players ?? const <RpgRemotePlayer>[];
    if (players.isEmpty) return const SizedBox.shrink();
    final visiblePlayers = players.take(4);
    return Container(
      width: 148,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cùng khu vực · ${players.length}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          for (final player in visiblePlayers)
            InkWell(
              onTap: () {
                unawaited(_rpgMultiplayer?.sendGreeting(
                  toUserId: player.userId,
                ));
                _showGameMessage('Bạn đã gửi lời chào đến ${player.displayName}.');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundImage: player.avatarUrl != null &&
                              player.avatarUrl!.isNotEmpty
                          ? NetworkImage(player.avatarUrl!)
                          : null,
                      child: player.avatarUrl == null ||
                              player.avatarUrl!.isEmpty
                          ? const Icon(Icons.person, size: 14)
                          : null,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        player.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    if (player.voiceEnabled)
                      const Icon(
                        Icons.mic,
                        color: Colors.lightGreenAccent,
                        size: 13,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _remotePlayerMarker(RpgRemotePlayer player) {
    final avatarUrl = player.avatarUrl;
    return GestureDetector(
      key: Key('remote-player-${player.userId}'),
      onTap: () {
        _showGameMessage('Bạn đã gửi lời chào đến ${player.displayName}.');
        unawaited(_rpgMultiplayer?.sendGreeting(toUserId: player.userId));
      },
      child: SizedBox(
        width: 84,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFFE9E3DB),
              backgroundImage: avatarUrl != null && avatarUrl.isNotEmpty
                  ? NetworkImage(avatarUrl)
                  : null,
              child: avatarUrl == null || avatarUrl.isEmpty
                  ? Icon(
                      player.gender == 'female' ? Icons.woman_rounded : Icons.man_rounded,
                      color: const Color(0xFF765F52),
                    )
                  : null,
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                player.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Reuse one lightweight NPC painter and vary only its shirt palette.
  /// This keeps NPC variety cheap and avoids a separate model per character.
  Color _npcShirtColor(String characterId) {
    const palette = <Color>[
      Color(0xFF1E7A5A),
      Color(0xFF315C83),
      Color(0xFFB56A45),
      Color(0xFF78629B),
      Color(0xFFB28A36),
      Color(0xFF547A83),
    ];
    final index = _allCharacters.indexWhere(
      (character) => character.locationId == characterId,
    );
    return palette[index < 0 ? 0 : index % palette.length];
  }

  Widget _streetScene() {
    final scene = _world.scene;
    final npc = _world.nearbyNpc();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            // Fullscreen-ish: tall in portrait, wide in landscape.
            aspectRatio:
                MediaQuery.orientationOf(context) == Orientation.landscape
                    ? 1.9
                    : 0.85,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final viewW = constraints.maxWidth;
                final viewH = constraints.maxHeight;
                // Zoomed-in third-person view behind the character,
                // adjustable with the +/- camera buttons.
                final scale = _cameraZoom * (_firstPerson ? 1.28 : 1);
                final cam = thirdPersonCameraOffset(
                  player: _world.player.position,
                  sceneWidth: scene.width,
                  sceneHeight: scene.height,
                  viewWidth: viewW / scale,
                  viewHeight: viewH / scale,
                );
                final parallax = _liteEffects
                    ? Offset.zero
                    : Offset(
                        -(cam.x / scene.width) * 36,
                        -(cam.y / scene.height) * 14,
                      );
                Offset toScreen(Vec v) =>
                    Offset((v.x - cam.x) * scale, (v.y - cam.y) * scale);
                return Focus(
                  focusNode: _gameFocus,
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent) {
                      _keys.add(event.logicalKey);
                      _ensureTicker();
                    }
                    if (event is KeyUpEvent) _keys.remove(event.logicalKey);
                    return KeyEventResult.handled;
                  },
                  child: GestureDetector(
                    key: const Key('kagoshima-game-viewport'),
                    onTapDown: (d) {
                      // Let the embedded 3D viewer own taps and orbit gestures.
                      if (_hybrid3dPreview) {
                        // Keep keyboard movement available after tapping the
                        // 3D viewport; drag gestures remain owned by ModelViewer.
                        _gameFocus.requestFocus();
                        _ensureTicker();
                        return;
                      }
                      // iOS/Facebook WebView: unlock audio on first tap,
                      // never autoplay.
                      if (!_audioUnlocked) {
                        _audioUnlocked = true;
                        playGameSfx(GameSfx.softChime);
                      }
                      _gameFocus.requestFocus();
                      _ensureTicker();
                      _world.moveTarget = Vec(
                        d.localPosition.dx / scale + cam.x,
                        d.localPosition.dy / scale + cam.y,
                      );
                    },
                    child: Stack(
                      children: [
                        if (_hybrid3dPreview && !scene.isInterior)
                          Positioned.fill(
                            child: _cityId == 'dazaifu'
                                ? HybridDazaifu3DPreview(
                                    playerPosition: Offset(
                                      _world.player.position.x,
                                      _world.player.position.y,
                                    ),
                                    playerOverlay: _firstPerson
                                        ? null
                                        : _personFigure(
                                            face: '',
                                            label: _gameUserName ?? 'Bạn',
                                            gender: _gameCharacterGender,
                                            shirt: _gameCharacterGender == 'female'
                                                ? const Color(0xFFC9D7C2)
                                                : const Color(0xFFE8E2D8),
                                            walkPhase: _world.player.walkPhase,
                                            moving: _world.player.moving,
                                            facing: _world.player.facing,
                                            backView: true,
                                            sizeScale: 1.25,
                                            headTurn:
                                                _world.player.facing * 0.35,
                                            shadowOffsetX: 18,
                                            shadowLength: 52,
                                            shadowAlpha: 0.34,
                                          ),
                                  )
                                : HybridKagoshima3DPreview(
                                    playerPosition: Offset(
                                      _world.player.position.x,
                                      _world.player.position.y,
                                    ),
                                    playerOverlay: _firstPerson
                                        ? null
                                        : _personFigure(
                                            face: '',
                                            label: _gameUserName ?? 'Bạn',
                                            gender: _gameCharacterGender,
                                            shirt: _gameCharacterGender == 'female'
                                                ? const Color(0xFFC9D7C2)
                                                : const Color(0xFFE8E2D8),
                                            walkPhase: _world.player.walkPhase,
                                            moving: _world.player.moving,
                                            facing: _world.player.facing,
                                            backView: true,
                                            sizeScale: 1.25,
                                            headTurn:
                                                _world.player.facing * 0.35,
                                            shadowOffsetX: 18,
                                            shadowLength: 52,
                                            shadowAlpha: 0.34,
                                          ),
                                  ),
                          ),
                        // Real photo background, fully visible.
                        if (!_hybrid3dPreview && scene.id == 'dz-tenmangu')
                          // Tenmangu approach: Nam's real video frames
                          // anchored to world zones with layered parallax
                          // (far layer drifts slower than the path).
                          ..._tenmanguPhotoLayers(
                            cam: cam,
                            scale: scale,
                            viewW: viewW,
                            viewH: viewH,
                          )
                        else if (!_hybrid3dPreview && !scene.isInterior)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            // Dazaifu is side-scrolling: keep the real photo
                            // as a faded far layer only. The painted
                            // sidewalk below is opaque, so no triangle road
                            // or photo vehicles can show through it.
                            height: _cityId == 'dazaifu' ? viewH * 0.58 : viewH,
                            child: Transform.translate(
                              offset: parallax,
                              child: Transform.scale(
                                scale: 1.12,
                                // Softened backdrop: desaturated + faded
                                // so signs/buildings don't clash with it.
                                child: ColorFiltered(
                                  colorFilter: const ColorFilter.matrix([
                                    0.62, 0.28, 0.10, 0, 18, //
                                    0.22, 0.68, 0.10, 0, 18, //
                                    0.22, 0.28, 0.50, 0, 24, //
                                    0, 0, 0, 0.82, 0,
                                  ]),
                                  child: _PhotoImage(
                                    asset: _cityId == 'dazaifu'
                                        ? _locationPhotos['dz-gate']!
                                        : _locationPhotos['station']!,
                                    height: viewH,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (!_hybrid3dPreview)
                          Positioned.fill(
                          child: CustomPaint(
                            painter: _WorldPainter(
                              scene: scene,
                              cam: cam,
                              scale: scale,
                              locations: _locations,
                              buildings: _cityId == 'dazaifu'
                                  ? dazaifuBuildings
                                  : streetBuildings,
                              petalPhase: _world.player.walkPhase,
                              ambient: _ambient,
                              photoBackground: !scene.isInterior ||
                                  scene.id == 'dz-tenmangu',
                              completed: {
                                for (final c in _characters)
                                  if (_completed.contains(c.id)) c.locationId,
                              },
                              player: _world.player.position,
                              questHighlight:
                                  _active?.locationId == 'combini' &&
                                      !_questFinished,
                              liteEffects: _liteEffects,
                            ),
                          ),
                        ),
                        // NPCs: idle/stroll/wave/bow, head turns to player.
                        if (!_hybrid3dPreview)
                          for (final n in scene.npcs)
                          ValueListenableBuilder<double>(
                            valueListenable: _ambient,
                            builder: (context, t, _) {
                              final near = n.position.distanceTo(
                                    _world.player.position,
                                  ) <=
                                  170;
                              final anim = npcAnimationAt(
                                t,
                                seed: n.characterId.length.toDouble(),
                                playerNear: near && _active == null,
                                talking: _active?.locationId == n.characterId,
                              );
                              final pos = Vec(
                                n.position.x + anim.offsetX,
                                n.position.y,
                              );
                              final ds = depthScale(pos.y, scene.height);
                              final sh = sunShadow(
                                pos.y,
                                scene.height,
                                seconds: t,
                              );
                              return Positioned(
                                left: toScreen(pos).dx - 34 * ds,
                                top: toScreen(pos).dy - 104 * ds,
                                child: _personFigure(
                                  face: _allCharacters
                                      .firstWhere(
                                        (c) => c.locationId == n.characterId,
                                      )
                                      .face,
                                  label: _allCharacters
                                      .firstWhere(
                                        (c) => c.locationId == n.characterId,
                                      )
                                      .name,
                                  shirt: _npcShirtColor(n.characterId),
                                  walkPhase: anim.walkPhase,
                                  moving: anim.gesture == NpcGesture.stroll,
                                  facing: anim.headTurn >= 0 ? 1 : -1,
                                  sizeScale: ds,
                                  headTurn: near
                                      ? headTurnToward(
                                          pos,
                                          _world.player.position,
                                        )
                                      : anim.headTurn,
                                  bowDepth: anim.bowDepth,
                                  armRaise: anim.armRaise,
                                  idleBob: anim.bob,
                                  shadowOffsetX: sh.offsetX,
                                  shadowLength: sh.length,
                                  shadowAlpha: sh.alpha,
                                  // Bouncing ! while a quest waits here.
                                  questMark: _active == null &&
                                      !_completed.contains(
                                        _allCharacters
                                            .firstWhere(
                                              (c) =>
                                                  c.locationId == n.characterId,
                                            )
                                            .id,
                                      ),
                                  bouncePhase: t,
                                ),
                              );
                            },
                          ),
                        // Player (hidden in first-person view)
                        // Large back-view player, camera behind/above.
                        if (!_hybrid3dPreview && !_firstPerson)
                          Positioned(
                            left: toScreen(_world.player.position).dx -
                                46 *
                                    depthScale(
                                      _world.player.position.y,
                                      scene.height,
                                    ) *
                                    1.35,
                            top: toScreen(_world.player.position).dy -
                                140 *
                                    depthScale(
                                      _world.player.position.y,
                                      scene.height,
                                    ),
                            child: Builder(
                              builder: (context) {
                                final p = _world.player.position;
                                final sh = sunShadow(
                                  p.y,
                                  scene.height,
                                  seconds: _ambient.value,
                                );
                                final nearNpc = _world.nearbyNpc(range: 220);
                                return _personFigure(
                                  face: '',
                                  label: _gameUserName ?? 'Bạn',
                                  gender: _gameCharacterGender,
                                  shirt: _gameCharacterGender == 'female'
                                      ? const Color(0xFFC9D7C2)
                                      : const Color(0xFFE8E2D8),
                                  walkPhase: _world.player.walkPhase,
                                  moving: _world.player.moving,
                                  facing: _world.player.facing,
                                  backView: true,
                                  sizeScale:
                                      depthScale(p.y, scene.height) * 1.35,
                                  // Head turns toward the NPC being approached;
                                  // a small bow at the counter after answering.
                                  headTurn: nearNpc == null
                                      ? _world.player.facing * 0.35
                                      : headTurnToward(p, nearNpc.position),
                                  bowDepth:
                                      _active != null && _lastChoice != null
                                          ? 0.45
                                          : (_world.nearbyDoor() != null &&
                                                  !_world.player.moving
                                              ? 0.18
                                              : 0),
                                  idleBob: _world.player.moving
                                      ? 0
                                      : math.sin(_ambient.value * 1.9) * 0.8,
                                  shadowOffsetX: sh.offsetX,
                                  shadowLength: sh.length,
                                  shadowAlpha: sh.alpha,
                                );
                              },
                            ),
                          ),
                        if (!_hybrid3dPreview && !_firstPerson)
                          for (final remote in _rpgMultiplayer?.players ??
                              const <RpgRemotePlayer>[])
                            if (remote.sceneId == scene.id)
                              Positioned(
                                left: toScreen(Vec(remote.x, remote.y)).dx - 42,
                                top: toScreen(Vec(remote.x, remote.y)).dy - 72,
                                child: _remotePlayerMarker(remote),
                              ),
                        if (_hybrid3dPreview)
                          Positioned(
                            left: 10,
                            top: 10,
                            child: _nearbyPlayersPanel(),
                          ),
                        if (!_hybrid3dPreview)
                          Positioned(left: 10, top: 10, child: _minimap(scene)),
                        if (!_hybrid3dPreview)
                          const Positioned(
                          left: 10,
                          top: 86,
                          child: Text(
                            '2.5D v2027.01.02.1 · Dazaifu 3D',
                            key: Key('game-version'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 4),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Chip(
                                avatar: Icon(
                                  scene.isInterior
                                      ? Icons.storefront_rounded
                                      : Icons.location_city_rounded,
                                  size: 16,
                                ),
                                label: Text(scene.nameVi),
                              ),
                              if (!scene.isInterior &&
                                  _active == null) ...[
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: _hybrid3dPreview
                                      ? 'Quay về chế độ 2.5D'
                                      : 'Xem thử đồ họa 3D',
                                  child: _cameraButton(
                                    key: const Key('toggle-hybrid-3d-preview'),
                                    icon: Icons.view_in_ar_rounded,
                                    onTap: () => setState(
                                      () => _hybrid3dPreview = !_hybrid3dPreview,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (_active == null)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: _voiceControls(),
                          ),
                        if (_active == null)
                          Positioned(left: 6, bottom: 6, child: _joystick()),
                        if (!_hybrid3dPreview)
                          Positioned(
                          right: 10,
                          top: 56,
                          child: Column(
                            children: [
                              _cameraButton(
                                key: const Key('camera-zoom-in'),
                                icon: Icons.add_rounded,
                                onTap: () => setState(
                                  () => _cameraZoom =
                                      (_cameraZoom + 0.14).clamp(0.62, 1.34),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _cameraButton(
                                key: const Key('camera-zoom-out'),
                                icon: Icons.remove_rounded,
                                onTap: () => setState(
                                  () => _cameraZoom =
                                      (_cameraZoom - 0.14).clamp(0.62, 1.34),
                                ),
                              ),
                              const SizedBox(height: 6),
                              _cameraButton(
                                key: const Key('toggle-lite-effects'),
                                icon: _liteEffects
                                    ? Icons.eco_rounded
                                    : Icons.auto_awesome_rounded,
                                onTap: () => setState(
                                  () => _liteEffects = !_liteEffects,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _cameraButton(
                                key: const Key('camera-first-person'),
                                icon: _firstPerson
                                    ? Icons.person_rounded
                                    : Icons.visibility_rounded,
                                onTap: () => setState(
                                  () => _firstPerson = !_firstPerson,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_active == null && !_hybrid3dPreview)
                          Positioned(
                            right: 14,
                            bottom: 14,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_world.nearbyDoor() != null && npc == null)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.55,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      _world.nearbyDoor()!.labelVi,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                if (npc != null)
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 68,
                                        height: 68,
                                        child: FilledButton(
                                          key: const Key('talk-to-npc'),
                                          onPressed: () => _startQuest(
                                            _allCharacters.firstWhere(
                                              (c) =>
                                                  c.locationId ==
                                                  npc.characterId,
                                            ),
                                          ),
                                          style: FilledButton.styleFrom(
                                            shape: const CircleBorder(),
                                            padding: EdgeInsets.zero,
                                          ),
                                          child: const Icon(
                                            Icons.chat_bubble_rounded,
                                            size: 30,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Nói chuyện\n${_allCharacters.firstWhere((c) => c.locationId == npc.characterId).name}',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black87,
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (_sceneToast != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _sceneToast!,
              style: const TextStyle(color: Color(0xFF963D43), height: 1.35),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _cityId == 'dazaifu'
                ? 'Đi trên đường hàng cây anh đào · vào trường, cuối đường là đền Tenmangu · Ảnh Dazaifu: Nam'
                : 'Đi tới cửa để vào trong · đi xuống cửa dưới để ra phố · Ảnh Kagoshima: Nam',
            style: TextStyle(fontSize: 11, color: Color(0xFF99928C)),
          ),
        ),
      ],
    );
  }

  /// Layered real-photo approach for Tenmangu: each zone frame sits at
  /// its world x with a 0.82 parallax factor, the koi pond detail rides
  /// faster in the foreground, and a soft ground gradient blends the
  /// photo bottoms into the walkable path. Photo-parallax prototype
  /// from Nam's video — not yet Gaussian Splatting.
  List<Widget> _tenmanguPhotoLayers({
    required Vec cam,
    required double scale,
    required double viewW,
    required double viewH,
  }) {
    const zoneWidth = 460.0;
    return [
      const Positioned.fill(child: ColoredBox(color: Color(0xFFBFD9E8))),
      for (final zone in tenmanguZones)
        Positioned(
          left: (zone.centerX - cam.x * (_liteEffects ? 1 : 0.82)) * scale -
              zoneWidth * scale / 2,
          top: -viewH * 0.04,
          width: zoneWidth * scale,
          height: viewH * 1.04,
          // Feathered edges hide seams between zone photos.
          child: ShaderMask(
            shaderCallback: (rect) => const LinearGradient(
              colors: [
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0, 0.16, 0.84, 1],
            ).createShader(rect),
            blendMode: BlendMode.dstIn,
            child: _PhotoImage(
              asset: _locationPhotos['dz-tenmangu-${zone.id}']!,
              height: viewH,
              width: zoneWidth * scale,
            ),
          ),
        ),
      // Koi foreground detail near the pond, faster parallax.
      Positioned(
        left: (940 - cam.x * (_liteEffects ? 1 : 1.12)) * scale - 95 * scale,
        bottom: viewH * 0.05,
        width: 190 * scale,
        height: 110 * scale,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: _PhotoImage(
            asset: _locationPhotos['dz-tenmangu-koi']!,
            height: 110 * scale,
            width: 190 * scale,
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: viewH * 0.3,
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0x8C5A4632)],
            ),
          ),
        ),
      ),
      const Positioned(
        left: 0,
        right: 0,
        bottom: 4,
        child: Center(
          child: Text(
            'Ảnh/video: Nam · góc đền theo ảnh thật',
            style: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
            ),
          ),
        ),
      ),
    ];
  }

  Widget _cameraButton({
    required Key key,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: const CircleBorder(
        side: BorderSide(color: Colors.white70, width: 1.2),
      ),
      child: InkWell(
        key: key,
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }

  /// Minimap top-left like the reference: locations + player dot.
  Widget _minimap(WorldScene scene) {
    return Container(
      key: const Key('game-minimap'),
      width: 108,
      height: 80,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white70, width: 1.5),
      ),
      child: CustomPaint(
        painter: _MinimapPainter(
          scene: scene,
          player: _world.player.position,
          buildings: scene.isInterior
              ? const {}
              : (_cityId == 'dazaifu' ? dazaifuBuildings : streetBuildings),
        ),
      ),
    );
  }

  Widget _joystick() {
    // Floating thumb joystick: base appears where the thumb lands in a
    // generous 148px zone, deadzone + analog curve shape the input, and
    // releasing recentres instantly. Easier on phones / Facebook webview
    // than hunting for a fixed stick.
    const zone = 148.0;
    const radius = 52.0;
    void update(Offset local) {
      final origin = _joyOrigin ?? const Offset(zone / 2, zone / 2);
      var v = Vec(local.dx - origin.dx, local.dy - origin.dy);
      if (v.length > radius) v = v.normalized.scale(radius);
      _ensureTicker();
      setState(() => _joyInput = shapeJoystickInput(
            Vec(v.x / radius, v.y / radius),
          ));
    }

    void end() => setState(() {
          _joyInput = const Vec(0, 0);
          _joyOrigin = null;
        });
    final origin = _joyOrigin ?? const Offset(zone / 2, zone / 2);
    final active = _joyOrigin != null;
    return GestureDetector(
      key: const Key('kagoshima-joystick'),
      behavior: HitTestBehavior.opaque,
      onPanDown: (d) {
        HapticFeedback.selectionClick();
        setState(() => _joyOrigin = Offset(
              d.localPosition.dx.clamp(56, zone - 56),
              d.localPosition.dy.clamp(56, zone - 56),
            ));
        update(d.localPosition);
      },
      onPanUpdate: (d) => update(d.localPosition),
      onPanEnd: (_) => end(),
      onPanCancel: end,
      child: SizedBox(
        width: zone,
        height: zone,
        child: Stack(
          children: [
            Positioned(
              left: origin.dx - 56,
              top: origin.dy - 56,
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: active ? 0.30 : 0.20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: active ? 0.95 : 0.65),
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Transform.translate(
                    offset: Offset(_joyInput.x * 34, _joyInput.y * 34),
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.open_with_rounded, size: 22),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Drawn person with swinging legs/arms and bob while walking.
  Widget _personFigure({
    required String face,
    required String label,
    required Color shirt,
    required double walkPhase,
    required bool moving,
    required int facing,
    String? gender,
    bool backView = false,
    double sizeScale = 1,
    double headTurn = 0,
    double bowDepth = 0,
    double armRaise = 0,
    double idleBob = 0,
    double shadowOffsetX = 12,
    double shadowLength = 46,
    double shadowAlpha = 0.3,
    bool questMark = false,
    double bouncePhase = 0,
  }) {
    return SizedBox(
      key: Key('person-figure-$label'),
      width: 92 * sizeScale,
      height: 116 * sizeScale,
      child: CustomPaint(
        painter: _PersonPainter(
          shirt: shirt,
          femaleStyle: gender == 'female',
          walkPhase: walkPhase,
          moving: moving,
          facing: facing,
          backView: backView,
          headTurn: headTurn,
          bowDepth: bowDepth,
          armRaise: armRaise,
          idleBob: idleBob,
          shadowOffsetX: shadowOffsetX,
          shadowLength: shadowLength,
          shadowAlpha: shadowAlpha,
        ),
        child: Column(
          children: [
            if (questMark)
              // Bouncing quest marker above the NPC's head.
              Transform.translate(
                offset: Offset(
                  0,
                  -4 * sizeScale * (0.5 + 0.5 * math.sin(bouncePhase * 6)),
                ),
                child: Container(
                  key: const Key('npc-quest-mark'),
                  width: 20 * sizeScale,
                  height: 20 * sizeScale,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFC107),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Colors.black38, blurRadius: 4),
                    ],
                  ),
                  child: Text(
                    '!',
                    style: TextStyle(
                      fontSize: 14 * sizeScale,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF5D4037),
                    ),
                  ),
                ),
              ),
            if (face.isNotEmpty)
              Text(face, style: TextStyle(fontSize: 22 * sizeScale)),
            const Spacer(),
            Center(
              child: Container(
                key: Key('person-label-$label'),
                padding: EdgeInsets.symmetric(
                  horizontal: 8 * sizeScale,
                  vertical: 2 * sizeScale,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.58),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white70),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 11 * sizeScale,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            SizedBox(height: 2 * sizeScale),
          ],
        ),
      ),
    );
  }

  /// Compact dark audio bar: replay, mute, volume, status dot.
  Widget _audioBar() {
    final (dot, label) = switch (_audioState) {
      'tts' => (const Color(0xFF7BE3A8), 'Đang đọc'),
      'sfx' => (const Color(0xFFFFC107), 'Hiệu ứng'),
      'audio' => (const Color(0xFF4EA5D9), 'Âm thanh'),
      _ => (const Color(0xFF9AA0A3), 'Sẵn sàng'),
    };
    return Container(
      key: const Key('game-audio-bar'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF263238).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
      ),
      // One slim row; FittedBox scales it down on narrow phones
      // instead of overflowing the dialogue panel.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            InkWell(
              key: const Key('audio-replay'),
              onTap: _lastSpokenJa == null
                  ? null
                  : () => _playLine(_lastSpokenJa!),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.replay_rounded, color: Colors.white, size: 16),
                    SizedBox(width: 3),
                    Text('Nghe lại',
                        style: TextStyle(color: Colors.white, fontSize: 11)),
                  ],
                ),
              ),
            ),
            InkWell(
              key: const Key('audio-mute'),
              onTap: () {
                setState(() => _muted = !_muted);
                if (_muted) _stopAllAudio();
                _saveAudioPrefs();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      _muted ? 'Bật tiếng' : 'Tắt tiếng',
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            // Fixed slim slider (68px per spec) so the one-row bar fits
            // a 390px phone dialogue without overflowing.
            SizedBox(
              width: 68,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 11),
                ),
                child: SizedBox(
                  height: 26,
                  child: Slider(
                    value: _volume,
                    onChanged: (v) {
                      setState(() => _volume = v.clamp(0.0, 1.0));
                      if (_volume <= 0) _stopAllAudio();
                    },
                    onChangeEnd: (_) => _saveAudioPrefs(),
                  ),
                ),
              ),
            ),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              'TTS · $label',
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _questList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _cityId == 'dazaifu'
              ? 'NHIỆM VỤ Ở DAZAIFU · TRƯỜNG & ĐỀN TENMANGU'
              : 'NHIỆM VỤ TRÊN PHỐ',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w800,
            color: Color(0xFF77716E),
          ),
        ),
        const SizedBox(height: 10),
        for (final character in _characters)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8E5E2)),
            ),
            child: ListTile(
              leading: Text(
                character.face,
                style: const TextStyle(fontSize: 28),
              ),
              title: Text(
                '${character.name} · ${character.roleVi}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${character.questVi} · ${character.level}'
                '${_completed.contains(character.id) ? ' · Đã hoàn thành ✓' : ''}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _startQuest(character),
            ),
          ),
      ],
    );
  }

  /// NPC companion reply (smile + nod, soft chime): exact torii line
  /// for the polite Tenmangu answer, gentle analogues elsewhere.
  String _companionReply(RoleplayCharacter character, ReplyChoice choice) {
    if (character.locationId == 'dz-tenmangu' && choice.points >= 10) {
      return 'ええ、ここから境内に入りますよ。\nVâng, từ đây vào khuôn viên đền.';
    }
    if (choice.points >= 10) return 'ええ、その通りですよ。\nVâng, đúng rồi đó.';
    if (choice.points > 0) return 'うん、いいですね。\nỪ, hay đó.';
    return '大丈夫ですよ。一緒に言ってみましょう。\nKhông sao đâu, mình nói cùng nhau nhé.';
  }

  Widget _dialoguePanel() {
    final character = _active!;
    if (_questFinished) {
      return Card(
        // RPG / visual-novel dialogue box: deep rounding, warm frame.
        elevation: 8,
        shadowColor: Colors.black38,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF8A6D4F), width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              _NpcAvatar(face: character.face, mood: _NpcMood.happy, size: 64),
              const SizedBox(height: 8),
              Text(
                character.doneVi,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '🌸 Những câu bạn đã thử — nghe lại bất cứ lúc nào:',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              for (final tried in _triedSentences)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(tried.ja),
                  subtitle: Text('${tried.reading} · ${tried.vi}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.volume_up_rounded),
                    tooltip: 'Nghe lại',
                    onPressed: () => TtsReader.speakJapanese(tried.ja),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _startQuest(character),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Chơi lại'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        _stopAllAudio();
                        setState(() => _active = null);
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Đi tiếp trên phố'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final step = character.steps[_stepIndex];
    final last = _lastChoice;
    return Card(
      elevation: 8,
      shadowColor: Colors.black38,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFF8A6D4F), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _NpcAvatar(
                  face: character.face,
                  mood: last == null
                      ? _NpcMood.neutral
                      : last.points >= 10
                          ? _NpcMood.happy
                          : last.points > 0
                              ? _NpcMood.pleased
                              : _NpcMood.gentle,
                  size: 64,
                  nodKey: '$_stepIndex-${last?.points}',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${character.name} · ${character.roleVi}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Cùng luyện nhé · Lượt ${_stepIndex + 1}/${character.steps.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF686868),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng hội thoại',
                  onPressed: () {
                    _stopAllAudio();
                    setState(() => _active = null);
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            _audioBar(),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F1EC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.npcJa,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.npcReading,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF77716E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(step.npcVi, style: const TextStyle(height: 1.4)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _speakNpc,
                    icon: const Icon(Icons.volume_up_rounded, size: 18),
                    label: const Text('Nghe giọng Nhật'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Chip gợi ý · chạm chọn câu trả lời (không chấm điểm):',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final choice in step.choices)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: OutlinedButton(
                  onPressed: last == null ? () => _choose(choice) : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    side: BorderSide(
                      // Companion style: warm check, no red/green scoring.
                      color: last == choice
                          ? const Color(0xFFB56B35)
                          : const Color(0xFFD8D2CC),
                      width: last == choice ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${last == choice ? '✓ ' : ''}'
                        '${choice.points >= 10 ? 'Lịch sự' : choice.points > 0 ? 'Ngắn gọn' : 'Hỏi lại'} · ${choice.ja}',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${choice.reading} · ${choice.vi}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF686868),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            if (!_hintShown && last == null)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _showHint,
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                  label: const Text('Gợi ý câu trả lời'),
                ),
              ),
            if (_hintShown) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFE082)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '💡 Gợi ý: bạn có thể nói câu này',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _suggestedChoice.ja,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${_suggestedChoice.reading} · ${_suggestedChoice.vi}',
                      style: const TextStyle(color: Color(0xFF686868)),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Đọc theo bằng mic hoặc chạm chọn câu đó bên dưới. Cứ thử thoải mái, không trừ điểm đâu.',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            TtsReader.speakJapanese(_suggestedChoice.ja),
                        icon: const Icon(Icons.volume_up_rounded, size: 18),
                        label: const Text('Nghe câu gợi ý'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                // Hold to talk: press and hold, speak, release to finish.
                onLongPressStart:
                    last == null ? (_) => _startMic(pushToTalk: true) : null,
                onLongPressEnd: last == null
                    ? (_) {
                        if (_pushToTalk) _stopMicSession();
                        if (mounted) setState(() {});
                      }
                    : null,
                child: FilledButton.icon(
                  onPressed: last == null ? _toggleMic : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor:
                        _listening ? const Color(0xFFB3261E) : null,
                  ),
                  icon: Icon(
                    _listening ? Icons.stop_rounded : Icons.mic_rounded,
                  ),
                  label: Text(
                    _listening
                        ? (_pushToTalk
                            ? 'Đang nghe… thả mic khi nói xong'
                            : 'Đang nghe liên tục… chạm để dừng')
                        : 'Bật mic nói tiếng Nhật (giữ để nói)',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
            if (_listening) ...[const SizedBox(height: 10), _micWaveform()],
            if (_recognized.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                _listening
                    ? '🎧 Đang nghe: $_recognized'
                    : '🎧 Mình nghe được: $_recognized',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
            if (_micMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _micMessage!,
                style: const TextStyle(color: Color(0xFF8A5A00), height: 1.4),
              ),
            ],
            const SizedBox(height: 12),
            // Quick vocab chips for this step; tap one for the hint.
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'Từ vựng nhanh:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF686868),
                    ),
                  ),
                ),
                for (final word
                    in step.choices.expand((c) => c.keywords).toSet().take(4))
                  ActionChip(
                    label: Text(word, style: const TextStyle(fontSize: 12)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _showHint();
                      showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text(word),
                          content: SelectableText(
                            'Ví dụ: ${_suggestedChoice.ja}\n'
                            '${_suggestedChoice.reading} · ${_suggestedChoice.vi}\n\n'
                            'Tra từ điển: https://tudien.nhatnguminami.online/dictionary-ja?q=$word',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Đóng'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (micSamplesForLocation(character.locationId).isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                '🎤 Câu mẫu luyện mic (đọc theo, bấm loa để nghe):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              for (final sample
                  in micSamplesForLocation(character.locationId).take(2))
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${sample.ja}\n${sample.romaji} · ${sample.vi}',
                        style: const TextStyle(fontSize: 12, height: 1.35),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.volume_up_rounded, size: 20),
                      tooltip: 'Nghe câu mẫu',
                      onPressed: () => TtsReader.speakJapanese(sample.ja),
                    ),
                  ],
                ),
            ],
            if (last != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6EC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFF0D9B5)),
                ),
                child: Text(
                  '✓ ${_companionReply(character, last)}\n${last.feedbackVi}',
                  style: const TextStyle(height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _nextStep,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                  child: Text(
                    _stepIndex + 1 >= character.steps.length
                        ? 'Hoàn thành nhiệm vụ'
                        : 'Tiếp tục',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Real Kagoshima photos by Nam, stored as base64 text assets (same
/// pattern as the bundled CJK font) and decoded at runtime.
const Map<String, String> _locationPhotos = {
  'station': 'assets/images/kagoshima_station.jpg.b64',
  'tenmonkan': 'assets/images/kagoshima_amu.jpg.b64',
  'combini': 'assets/images/kagoshima_aeon.jpg.b64',
  'dz-gate': 'assets/images/dazaifu_road.jpg.b64',
  'dz-stairs': 'assets/images/dazaifu_stairs.jpg.b64',
  'dz-classroom': 'assets/images/dazaifu_university.jpg.b64',
  'dz-office': 'assets/images/dazaifu_gate.jpg.b64',
  'dz-tenmangu': 'assets/images/dazaifu_tenmangu.jpg.b64',
  // Frames extracted from Nam's Tenmangu walk video (torii→hall).
  'dz-tenmangu-torii': 'assets/images/dazaifu_tenmangu_torii.jpg.b64',
  'dz-tenmangu-bridge': 'assets/images/dazaifu_tenmangu_bridge.jpg.b64',
  'dz-tenmangu-pond': 'assets/images/dazaifu_tenmangu_pond.jpg.b64',
  'dz-tenmangu-approach': 'assets/images/dazaifu_tenmangu_approach.jpg.b64',
  'dz-tenmangu-hall': 'assets/images/dazaifu_tenmangu_hall.jpg.b64',
  'dz-tenmangu-temizuya': 'assets/images/dazaifu_tenmangu_temizuya.jpg.b64',
  'dz-tenmangu-koi': 'assets/images/dazaifu_tenmangu_koi.jpg.b64',
  'dz-tenmangu-lantern': 'assets/images/dazaifu_tenmangu_lantern.jpg.b64',
  'dz-umegae': 'assets/images/dazaifu_umegae.jpg.b64',
};

enum _NpcMood { neutral, pleased, happy, gentle }

/// NPC avatar whose expression reacts to the player's answer: smile +
/// nod when right, gentle encouragement when wrong. Drawn face (no
/// emoji-only static head) with the character emoji as a small badge.
class _NpcAvatar extends StatelessWidget {
  const _NpcAvatar({
    required this.face,
    required this.mood,
    required this.size,
    this.nodKey = '',
  });
  final String face;
  final _NpcMood mood;
  final double size;
  final String nodKey;

  @override
  Widget build(BuildContext context) {
    final nodding = mood == _NpcMood.happy || mood == _NpcMood.pleased;
    return TweenAnimationBuilder<double>(
      key: ValueKey('npc-avatar-$nodKey-$mood'),
      tween: Tween(begin: 0, end: nodding ? 1 : 0),
      duration: const Duration(milliseconds: 700),
      builder: (context, t, child) => Transform.translate(
        // Two small nods after a good answer.
        offset: Offset(0, nodding ? math.sin(t * math.pi * 2).abs() * 3 : 0),
        child: child,
      ),
      child: SizedBox(
        key: const Key('npc-avatar'),
        width: size,
        height: size,
        child: Stack(
          children: [
            CustomPaint(size: Size(size, size), painter: _NpcFacePainter(mood)),
            // No emoji badge: the drawn face is the expression.
          ],
        ),
      ),
    );
  }
}

class _NpcFacePainter extends CustomPainter {
  const _NpcFacePainter(this.mood);
  final _NpcMood mood;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 2;
    // Soft contact shadow + face + hair cap.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx + 2, size.height - 3),
        width: size.width * 0.8,
        height: 7,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFFFFE3C2));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      math.pi * 1.02,
      math.pi * 0.96,
      true,
      Paint()..color = const Color(0xFF4A3428),
    );
    final eye = Paint()
      ..color = const Color(0xFF333333)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final side in [-1.0, 1.0]) {
      final e = Offset(c.dx + side * r * 0.36, c.dy - r * 0.05);
      if (mood == _NpcMood.happy) {
        // Happy closed-arc eyes ^ ^
        canvas.drawArc(
          Rect.fromCenter(center: e, width: r * 0.34, height: r * 0.3),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          eye,
        );
      } else {
        canvas.drawCircle(
          e,
          r * 0.07,
          Paint()..color = const Color(0xFF333333),
        );
      }
      // Blush when pleased/happy.
      if (mood == _NpcMood.happy || mood == _NpcMood.pleased) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(c.dx + side * r * 0.58, c.dy + r * 0.28),
            width: r * 0.34,
            height: r * 0.18,
          ),
          Paint()..color = const Color(0xFFF4A9A9).withValues(alpha: 0.75),
        );
      }
    }
    // Mouth: smile / small smile / gentle flat.
    final mouth = Rect.fromCenter(
      center: Offset(c.dx, c.dy + r * 0.22),
      width: r * (mood == _NpcMood.happy ? 0.72 : 0.5),
      height: r * 0.5,
    );
    canvas.drawArc(
      mouth,
      mood == _NpcMood.gentle ? math.pi * 1.15 : math.pi * 0.12,
      mood == _NpcMood.gentle ? math.pi * 0.7 : math.pi * 0.76,
      false,
      eye,
    );
  }

  @override
  bool shouldRepaint(covariant _NpcFacePainter old) => old.mood != mood;
}

class _PhotoImage extends StatelessWidget {
  const _PhotoImage({required this.asset, required this.height, this.width});

  final String asset;
  final double height;
  final double? width;

  static final Map<String, Future<Uint8List>> _cache = {};

  Future<Uint8List> _load() => _cache.putIfAbsent(asset, () async {
        final encoded = await rootBundle.loadString(asset);
        return base64Decode(encoded.trim());
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _load(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return SizedBox(height: height);
        }
        return Image.memory(
          snapshot.data!,
          height: height,
          width: width ?? double.infinity,
          fit: BoxFit.cover,
        );
      },
    );
  }
}

/// Detailed person: back view for the player (hair, shirt back, jeans,
/// shoes, shadow), front emoji head for NPCs. Legs/arms swing with sin.
class _PersonPainter extends CustomPainter {
  const _PersonPainter({
    required this.shirt,
    required this.walkPhase,
    required this.moving,
    required this.facing,
    this.backView = false,
    this.headTurn = 0,
    this.bowDepth = 0,
    this.armRaise = 0,
    this.idleBob = 0,
    this.shadowOffsetX = 12,
    this.shadowLength = 46,
    this.shadowAlpha = 0.3,
    this.femaleStyle = false,
  });
  final Color shirt;
  final bool femaleStyle;
  final double walkPhase;
  final bool moving;
  final int facing;
  final bool backView;

  /// -1 looking left … 1 looking right (head shifts/turns).
  final double headTurn;

  /// 0 upright … 1 deep bow.
  final double bowDepth;

  /// 0 arm down … 1 arm raised waving.
  final double armRaise;
  final double idleBob;

  /// Dynamic sun shadow: stretched away from the light.
  final double shadowOffsetX;
  final double shadowLength;
  final double shadowAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 92; // unit scale; label pill has side room
    final swing = moving ? math.sin(walkPhase) : 0.0;
    // Idle: 3-frame pixel-art style bounce (quantized, not smooth).
    final idleFrame = ((idleBob + 1) * 1.5).floor().clamp(0, 2);
    final bob = (moving
            ? -2.4 * u * (0.5 + 0.5 * math.cos(walkPhase * 2))
            : -idleFrame * 1.6 * u) +
        bowDepth * 7 * u;
    final cx = size.width / 2;
    final groundY = size.height - 12 * u;
    // Dynamic sun shadow: offset + stretched, softer with depth.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + shadowOffsetX * u, groundY + 6 * u),
        width: shadowLength * u,
        height: 11 * u,
      ),
      Paint()..color = Colors.black.withValues(alpha: shadowAlpha),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + shadowOffsetX * 0.4 * u, groundY + 5 * u),
        width: 34 * u,
        height: 9 * u,
      ),
      Paint()..color = Colors.black.withValues(alpha: shadowAlpha * 0.55),
    );
    // Dark contact core right under the shoes: grounds the chibi so it
    // never looks like it floats above the sidewalk.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + shadowOffsetX * 0.18 * u, groundY + 4 * u),
        width: 26 * u,
        height: 7 * u,
      ),
      Paint()
        ..color = Colors.black
            .withValues(alpha: (shadowAlpha + 0.22).clamp(0.0, 0.55)),
    );
    // Chibi 1:2 proportions: big head, short body.
    final hipY = size.height * 0.62 + bob * 0.4;
    final shoulderY = size.height * 0.40 + bob;
    // Legs (jeans) with shoes, opposite swing + lift
    for (final side in [-1, 1]) {
      final phase = side * swing;
      final footX = cx + side * 8 * u + phase * 13 * u;
      final footY = groundY - (moving ? math.max(0, phase) * 7 * u : 0);
      final kneeX = cx + side * 7 * u + phase * 6 * u;
      final kneeY = (hipY + footY) / 2;
      final leg = Paint()
        ..color = const Color(0xFF33506E)
        ..strokeWidth = 10 * u
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(cx + side * 6 * u, hipY),
        Offset(kneeX, kneeY),
        leg,
      );
      canvas.drawLine(Offset(kneeX, kneeY), Offset(footX, footY - 3 * u), leg);
      // Shoe
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(footX + 2 * u, footY),
          width: 16 * u,
          height: 7 * u,
        ),
        Paint()..color = const Color(0xFF6B4A2F),
      );
    }
    // Torso: shirt back with shading and fold lines
    final torsoRect = Rect.fromLTWH(
      cx - 17 * u,
      shoulderY,
      34 * u,
      hipY - shoulderY + 6 * u,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(torsoRect, Radius.circular(10 * u)),
      Paint()..color = shirt,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx + 4 * u, shoulderY, 13 * u, torsoRect.height),
        Radius.circular(10 * u),
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.10),
    );
    if (backView) {
      final fold = Paint()
        ..color = Colors.black.withValues(alpha: 0.14)
        ..strokeWidth = 1.6 * u;
      canvas.drawLine(
        Offset(cx - 8 * u, shoulderY + 8 * u),
        Offset(cx - 6 * u, hipY),
        fold,
      );
      canvas.drawLine(
        Offset(cx + 8 * u, shoulderY + 8 * u),
        Offset(cx + 6 * u, hipY),
        fold,
      );
    }
    // Arms: sleeves + skin forearms/hands, swing opposite legs
    for (final side in [-1, 1]) {
      final phase = -side * swing;
      final waving = side == 1 && armRaise > 0.05;
      final handX = waving
          ? cx + 27 * u + math.sin(walkPhase * 2.4) * 5 * u * armRaise
          : cx + side * 24 * u + phase * 9 * u;
      final handY = waving
          ? shoulderY - 26 * u * armRaise
          : hipY + 4 * u - (moving ? math.max(0, phase) * 4 * u : 0);
      final elbowX = waving ? cx + 23 * u : cx + side * 21 * u + phase * 4 * u;
      final elbowY = waving
          ? shoulderY - 8 * u * armRaise
          : (shoulderY + handY) / 2 + 4 * u;
      canvas.drawLine(
        Offset(cx + side * 16 * u, shoulderY + 6 * u),
        Offset(elbowX, elbowY),
        Paint()
          ..color = shirt
          ..strokeWidth = 9 * u
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(elbowX, elbowY),
        Offset(handX, handY),
        Paint()
          ..color = const Color(0xFFF0C8A0)
          ..strokeWidth = 7 * u
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(handX, handY),
        4.5 * u,
        Paint()..color = const Color(0xFFF0C8A0),
      );
    }
    // Head: back of hair for player; NPC emoji sits on top instead.
    if (backView) {
      final headC = Offset(
        cx + headTurn * 6 * u,
        shoulderY - 17 * u + bowDepth * 4 * u,
      );
      // Neck + ears
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cx, shoulderY - 2 * u),
          width: 10 * u,
          height: 10 * u,
        ),
        Paint()..color = const Color(0xFFF0C8A0),
      );
      canvas.drawCircle(
        Offset(cx - 13 * u, headC.dy + 2 * u),
        4 * u,
        Paint()..color = const Color(0xFFF0C8A0),
      );
      canvas.drawCircle(
        Offset(cx + 13 * u, headC.dy + 2 * u),
        4 * u,
        Paint()..color = const Color(0xFFF0C8A0),
      );
      // A slightly longer silhouette distinguishes the female preset
      // without adding heavier geometry or changing movement physics.
      if (femaleStyle) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              headC.dx - 16 * u,
              headC.dy + 2 * u,
              headC.dx + 16 * u,
              headC.dy + 29 * u,
            ),
            Radius.circular(9 * u),
          ),
          Paint()..color = const Color(0xFF2B211C),
        );
      }
      // Hair mass with highlight strands
      canvas.drawOval(
        Rect.fromCenter(center: headC, width: 40 * u, height: 42 * u),
        Paint()..color = const Color(0xFF2B211C),
      );
      final strand = Paint()
        ..color = const Color(0xFF57453A)
        ..strokeWidth = 2 * u
        ..strokeCap = StrokeCap.round;
      for (var i = -2; i <= 2; i++) {
        canvas.drawLine(
          Offset(cx + i * 5 * u, headC.dy - 13 * u),
          Offset(cx + i * 6 * u, headC.dy + 12 * u),
          strand,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PersonPainter old) =>
      old.walkPhase != walkPhase ||
      old.moving != moving ||
      old.shirt != shirt ||
      old.femaleStyle != femaleStyle ||
      old.backView != backView ||
      old.headTurn != headTurn ||
      old.bowDepth != bowDepth ||
      old.armRaise != armRaise ||
      old.idleBob != idleBob ||
      old.shadowOffsetX != shadowOffsetX;
}

class _MinimapPainter extends CustomPainter {
  const _MinimapPainter({
    required this.scene,
    required this.player,
    required this.buildings,
  });
  final WorldScene scene;
  final Vec player;
  final Map<String, WorldRect> buildings;

  @override
  void paint(Canvas canvas, Size size) {
    final road = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(8, size.height * 0.72),
      Offset(size.width - 8, size.height * 0.72),
      road,
    );
    Offset pt(Vec v) {
      final m = minimapPoint(
        v,
        scene.width,
        scene.height,
        size.width - 16,
        size.height - 16,
      );
      return Offset(m.x + 8, m.y + 8);
    }

    for (final b in buildings.values) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: pt(b.center), width: 13, height: 10),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.75),
      );
    }
    for (final n in scene.npcs) {
      canvas.drawCircle(
        pt(n.position),
        3.5,
        Paint()..color = const Color(0xFF7BE3A8),
      );
    }
    // Player dot with white ring + facing tick
    final p = pt(player);
    canvas.drawCircle(p, 7, Paint()..color = Colors.white);
    canvas.drawCircle(p, 5, Paint()..color = const Color(0xFF2196F3));
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter old) =>
      old.player.x != player.x ||
      old.player.y != player.y ||
      old.scene.id != scene.id;
}

/// Street + interior scene painter in world coordinates.
class _WorldPainter extends CustomPainter {
  const _WorldPainter({
    required this.scene,
    required this.cam,
    required this.scale,
    required this.completed,
    required this.locations,
    required this.buildings,
    this.petalPhase = 0,
    this.photoBackground = false,
    this.ambient,
    this.player,
    this.questHighlight = false,
    this.liteEffects = false,
  }) : super(repaint: ambient);
  final WorldScene scene;
  final Vec cam;
  final double scale;

  /// Player position for door-open animation and local shadows.
  final Vec? player;
  final Set<String> completed;
  final List<RoleplayLocation> locations;
  final Map<String, WorldRect> buildings;
  final double petalPhase;
  final ValueNotifier<double>? ambient;

  /// Real photo sits behind; paint only buildings/labels, no opaque bands.
  final bool photoBackground;

  /// Glow the quest target shelf (onigiri) while its quest is active.
  final bool questHighlight;

  /// Weak-device mode: fewer layers/ambient actors, no lighting wash.
  final bool liteEffects;

  bool get _isDazaifu =>
      scene.id.startsWith('dz-') || scene.id == 'dazaifu-street';

  Rect _r(WorldRect r) => Rect.fromLTWH(
        (r.left - cam.x) * scale,
        (r.top - cam.y) * scale,
        r.width * scale,
        r.height * scale,
      );

  @override
  void paint(Canvas canvas, Size size) {
    if (scene.isInterior) {
      _paintInterior(canvas, size);
    } else {
      _paintStreet(canvas, size);
    }
    _paintLighting(canvas, size);
  }

  /// Sunlight, depth fog and vignette: warm light from the upper right,
  /// distant street fades into haze, edges darken so the centre (the
  /// player) pops — spatial depth without hurting mobile performance.
  void _paintLighting(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Tone shifts gently across the 4 Dazaifu scenes so each stop on
    // the route feels different: campus fresh sakura morning, torii
    // warm vermilion dawn, bridge cool pond teal, hall golden solemn.
    final tone = dazaifuSceneTone(scene.id, player?.x ?? 0);
    final (wash, shade, fog) = switch (tone) {
      'campus' => (
          const Color(0xFFFFD9E4),
          const Color(0xFF3E6B4F),
          const Color(0xFFFDF3F6),
        ),
      'torii' => (
          const Color(0xFFFFC79A),
          const Color(0xFF7A3B2E),
          const Color(0xFFFFEFE2),
        ),
      'bridge' => (
          const Color(0xFFBFE8E2),
          const Color(0xFF2E5A63),
          const Color(0xFFEFFAF7),
        ),
      'hall' => (
          const Color(0xFFFFE3A3),
          const Color(0xFF6B4A2E),
          const Color(0xFFFFF6E0),
        ),
      _ => (
          const Color(0xFFFFE3A3),
          const Color(0xFF35506B),
          Colors.white,
        ),
    };
    if (liteEffects) {
      // Weak phones: one cheap tint rect keeps the scene tone, no
      // gradients/fog/vignette.
      canvas.drawRect(rect, Paint()..color = wash.withValues(alpha: 0.07));
      return;
    }
    // Sunlight wash in the scene tone.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            wash.withValues(alpha: 0.22),
            Colors.transparent,
            shade.withValues(alpha: 0.12),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(rect),
    );
    if (!scene.isInterior) {
      // Depth fog toward the horizon.
      final fogRect = Rect.fromLTWH(0, 0, size.width, size.height * 0.52);
      canvas.drawRect(
        fogRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              fog.withValues(alpha: 0.34),
              fog.withValues(alpha: 0),
            ],
          ).createShader(fogRect),
      );
    }
    // Vignette.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.25),
          radius: 1.05,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.26)],
          stops: const [0.62, 1],
        ).createShader(rect),
    );
  }

  void _paintStreet(Canvas canvas, Size size) {
    if (!photoBackground) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFBFE3F2),
      );
      // Ground / sidewalk / road bands in world space
      canvas.drawRect(
        _r(WorldRect(0, 330, scene.width, 430)),
        Paint()..color = const Color(0xFFDDE8D5),
      );
      canvas.drawRect(
        _r(WorldRect(0, 560, scene.width, 130)),
        Paint()..color = const Color(0xFF5B6670),
      );
      final dash = Paint()..color = Colors.white;
      for (var x = 10.0; x < scene.width; x += 70) {
        canvas.drawRect(_r(WorldRect(x, 618, 36, 6)), dash);
      }
      // Sakurajima backdrop
      final volcano = Path()
        ..moveTo((1050 - cam.x) * scale, (330 - cam.y) * scale)
        ..lineTo((1330 - cam.x) * scale, (40 - cam.y) * scale)
        ..lineTo((1420 - cam.x) * scale, (80 - cam.y) * scale)
        ..lineTo((1680 - cam.x) * scale, (330 - cam.y) * scale)
        ..close();
      canvas.drawPath(
        volcano,
        Paint()..color = const Color(0xFF7A8B99).withValues(alpha: 0.55),
      );
    }

    if (_isDazaifu) {
      // Acceptance fix: Dazaifu is strictly side-scrolling. Never paint
      // Kagoshima's perspective triangle road here, even in lite mode.
      _paintDazaifuLayers(canvas, size);
    } else {
      if (!liteEffects) _paintDepthLayers(canvas, size);
      _paintPerspectiveRoad(canvas, size);
    }
    if (_isDazaifu && !liteEffects) _paintSakuraRoad(canvas, size);
    _paintStreetProps(canvas, size);
    for (final location in locations) {
      final rect = buildings[location.id]!;
      final r = _r(rect);
      // Long afternoon shadow cast across the sidewalk.
      final shadowPath = Path()
        ..moveTo(r.left, r.bottom)
        ..lineTo(r.right, r.bottom)
        ..lineTo(r.right + 64 * scale, r.bottom + 34 * scale)
        ..lineTo(r.left + 40 * scale, r.bottom + 34 * scale)
        ..close();
      canvas.drawPath(
        shadowPath,
        Paint()..color = Colors.black.withValues(alpha: 0.18),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(10)),
        Paint()
          ..color = Color(location.colorValue)
              .withValues(alpha: photoBackground ? 0.72 : 1),
      );
      // Roof (tiled rows on Dazaifu facades)
      canvas.drawRect(
        Rect.fromLTWH(r.left - 4, r.top - 10, r.width + 8, 16),
        Paint()..color = const Color(0xFF37424D),
      );
      if (_isDazaifu) {
        final tileLine = Paint()
          ..color = Colors.white.withValues(alpha: 0.28)
          ..strokeWidth = 1.4;
        for (var tx = r.left; tx < r.right; tx += 18 * scale) {
          canvas.drawLine(
            Offset(tx, r.top - 10),
            Offset(tx + 8 * scale, r.top + 6),
            tileLine,
          );
        }
        // Entrance stairs.
        for (var step = 0; step < 3; step++) {
          canvas.drawRect(
            Rect.fromLTWH(
              r.center.dx - (34 + step * 8) * scale,
              r.bottom + step * 7 * scale,
              (68 + step * 16) * scale,
              6 * scale,
            ),
            Paint()..color = const Color(0xFFB9AC97),
          );
        }
        if (location.id == 'dz-tenmangu') {
          _paintToriiAndLanterns(canvas, r);
        }
      }
      // Windows
      final win = Paint()
        ..color = Colors.white.withValues(alpha: photoBackground ? 0.45 : 0.85);
      for (var i = 0; i < 3; i++) {
        for (var j = 0; j < 2; j++) {
          canvas.drawRect(
            Rect.fromLTWH(
              r.left + 14 + i * (r.width / 3),
              r.top + 34 + j * 44,
              26,
              30,
            ),
            win,
          );
        }
      }
      // Real-life facade details: AC outdoor units, awning, vertical sign.
      for (var i = 0; i < 2; i++) {
        final ac = Rect.fromLTWH(
          r.left + 16 + i * (r.width - 62),
          r.bottom - 92 * scale,
          34 * scale,
          26 * scale,
        );
        canvas.drawRect(ac, Paint()..color = const Color(0xFFE8ECEF));
        canvas.drawCircle(
          ac.center,
          8 * scale,
          Paint()..color = const Color(0xFF9AA7B1),
        );
      }
      final awning = Path()
        ..moveTo(r.left + 8 * scale, r.bottom - 62 * scale)
        ..lineTo(r.right - 8 * scale, r.bottom - 62 * scale)
        ..lineTo(r.right - 18 * scale, r.bottom - 48 * scale)
        ..lineTo(r.left + 18 * scale, r.bottom - 48 * scale)
        ..close();
      canvas.drawPath(
        awning,
        Paint()..color = Color(location.colorValue).withValues(alpha: 0.92),
      );
      final signBoard = Rect.fromLTWH(
        r.right - 30 * scale,
        r.top + 18 * scale,
        22 * scale,
        96 * scale,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(signBoard, Radius.circular(4 * scale)),
        Paint()..color = Colors.white.withValues(alpha: 0.94),
      );
      for (var i = 0; i < location.nameJa.length && i < 4; i++) {
        _text(
          canvas,
          location.nameJa[i],
          Offset(signBoard.center.dx, signBoard.top + (6 + i * 22) * scale),
          15 * scale,
          const Color(0xFFB03A2E),
          bold: true,
        );
      }
      // Sliding glass door opens as the player approaches.
      final doorCenter = Vec(rect.center.x, rect.bottom);
      final doorDist = player == null ? 999.0 : player!.distanceTo(doorCenter);
      final open = (1 - (doorDist - 40) / 130).clamp(0.0, 1.0);
      final door = Rect.fromLTWH(r.center.dx - 26, r.bottom - 52, 52, 52);
      canvas.drawRect(door, Paint()..color = const Color(0xFF2E3B45));
      final glass = Paint()
        ..color = const Color(0xFFBFE9FF).withValues(alpha: 0.82);
      final panelW = 25 * (1 - open * 0.82);
      canvas.drawRect(
        Rect.fromLTWH(door.left + 1, door.top + 2, panelW, 48),
        glass,
      );
      canvas.drawRect(
        Rect.fromLTWH(door.right - 1 - panelW, door.top + 2, panelW, 48),
        glass,
      );
      canvas.drawRect(
        door,
        Paint()
          ..color = const Color(0xFF37424D)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      if (open > 0.25) {
        _text(
          canvas,
          'いらっしゃいませ',
          Offset(r.center.dx, r.bottom - 78 * scale),
          10 * scale,
          Colors.white,
          bold: true,
        );
      }
      if (location.id == 'combini') {
        // Red daruma logo dot beside the MINAMI マート sign.
        canvas.drawCircle(
          Offset(r.center.dx - 62 * scale, r.top + 19 * scale),
          9 * scale,
          Paint()..color = const Color(0xFFD64545),
        );
        canvas.drawCircle(
          Offset(r.center.dx - 62 * scale, r.top + 17 * scale),
          3.4 * scale,
          Paint()..color = Colors.white,
        );
      }
      _text(
        canvas,
        location.sign,
        Offset(
          r.center.dx + (location.id == 'combini' ? 10 * scale : 0),
          r.top + 12,
        ),
        15,
        Colors.white,
        bold: true,
      );
      _labelPill(
        canvas,
        completed.contains(location.id)
            ? '✓ ${location.nameVi}'
            : location.nameVi,
        Offset(r.center.dx, r.bottom + 10),
      );
    }
    if (_isDazaifu) _paintDazaifuLandmarks(canvas, size);
  }

  /// Foreground acceptance landmarks on the Dazaifu walking axis:
  /// a large red torii with two stone lanterns and a red-bridge stop.
  /// Painted after buildings so they cannot hide behind facades/labels.
  void _paintDazaifuLandmarks(Canvas canvas, Size size) {
    final tenmangu = buildings['dz-tenmangu'];
    if (tenmangu == null) return;
    final r = _r(tenmangu);
    // Route signposts along the walking axis, visible before the shrine.
    for (final (wx, label) in [
      (360.0, '鳥居 →'),
      (980.0, '太鼓橋 →'),
      (1520.0, '本殿 →'),
    ]) {
      final post = Offset((wx - cam.x) * scale, (500 - cam.y) * scale);
      canvas.drawOval(
        Rect.fromCenter(
          center: post + Offset(20 * scale, 64 * scale),
          width: 58 * scale,
          height: 10 * scale,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.22),
      );
      canvas.drawLine(
        post,
        post + Offset(0, 62 * scale),
        Paint()
          ..color = const Color(0xFF5D4037)
          ..strokeWidth = 5 * scale,
      );
      final sign = Rect.fromCenter(
        center: post + Offset(34 * scale, 8 * scale),
        width: 104 * scale,
        height: 30 * scale,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sign, Radius.circular(6 * scale)),
        Paint()..color = const Color(0xFFB03A2E),
      );
      _text(canvas, label, Offset(sign.center.dx, sign.top + 6 * scale),
          14 * scale, Colors.white,
          bold: true);
    }
    // Red bridge stop across the sidewalk in front of the shrine.
    final bridge = Rect.fromLTWH(
      r.left - 210 * scale,
      r.bottom + 92 * scale,
      300 * scale,
      62 * scale,
    );
    canvas.drawOval(
      Rect.fromLTWH(
          bridge.left, bridge.bottom - 18 * scale, bridge.width, 34 * scale),
      Paint()..color = const Color(0xFF7FC7D9).withValues(alpha: 0.9),
    );
    // Deck shadow reflected on the pond under the bridge.
    canvas.drawOval(
      Rect.fromCenter(
        center:
            Offset(bridge.center.dx + 14 * scale, bridge.bottom - 2 * scale),
        width: bridge.width * 0.82,
        height: 16 * scale,
      ),
      Paint()..color = const Color(0xFF274B57).withValues(alpha: 0.3),
    );
    final deck = Path()
      ..moveTo(bridge.left, bridge.bottom - 24 * scale)
      ..quadraticBezierTo(
        bridge.center.dx,
        bridge.top - 34 * scale,
        bridge.right,
        bridge.bottom - 24 * scale,
      )
      ..lineTo(bridge.right, bridge.bottom - 8 * scale)
      ..quadraticBezierTo(
        bridge.center.dx,
        bridge.top - 14 * scale,
        bridge.left,
        bridge.bottom - 8 * scale,
      )
      ..close();
    canvas.drawPath(deck, Paint()..color = const Color(0xFFB03A2E));
    final rail = Paint()
      ..color = const Color(0xFF7A1F16)
      ..strokeWidth = 5 * scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final railPath = Path()
      ..moveTo(bridge.left, bridge.bottom - 48 * scale)
      ..quadraticBezierTo(
        bridge.center.dx,
        bridge.top - 58 * scale,
        bridge.right,
        bridge.bottom - 48 * scale,
      );
    canvas.drawPath(railPath, rail);
    for (var i = 0; i <= 6; i++) {
      final x = bridge.left + bridge.width * i / 6;
      final lift = math.sin(i / 6 * math.pi) * 34 * scale;
      canvas.drawLine(
        Offset(x, bridge.bottom - 48 * scale - lift),
        Offset(x, bridge.bottom - 20 * scale - lift * 0.55),
        rail,
      );
    }
    _labelPill(
      canvas,
      '太鼓橋 · Điểm dừng cầu đỏ',
      Offset(bridge.center.dx, bridge.top - 72 * scale),
    );
    // Large torii centred on the shrine entrance, lanterns outside pillars.
    final gate = Rect.fromLTWH(
      r.center.dx - 150 * scale,
      r.bottom - 190 * scale,
      300 * scale,
      190 * scale,
    );
    _paintToriiAndLanterns(canvas, gate, prominent: true);
    _labelPill(
      canvas,
      '鳥居 · Cổng Torii + 石灯籠',
      Offset(gate.center.dx, gate.top - 24 * scale),
    );
  }

  /// Dazaifu side-scrolling layers: far sky/mountains/sakura haze
  /// (slow parallax, desaturated), a sidewalk band running parallel
  /// to the building row, and near poles/wires/sakura foreground.
  /// Low-poly stylized canvas approximation — light on mobile.
  void _paintDazaifuLayers(Canvas canvas, Size size) {
    // Far: pale sky wash + mountain silhouettes + sakura haze.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFDCEBF2).withValues(alpha: 0.55),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );
    final mountain = Paint()
      ..color = const Color(0xFF8FA3AD).withValues(alpha: 0.4);
    for (var i = 0; i < 6; i++) {
      final wx = i * 420.0;
      final x = (wx - cam.x * 0.22) * scale;
      final baseY = (360 - cam.y * 0.22) * scale;
      final peak = Path()
        ..moveTo(x - 190 * scale, baseY)
        ..lineTo(x, baseY - (120 + (i % 3) * 36) * scale)
        ..lineTo(x + 210 * scale, baseY)
        ..close();
      canvas.drawPath(peak, mountain);
    }
    final haze = Paint()
      ..color = const Color(0xFFF6CBD8).withValues(alpha: 0.35);
    for (var i = 0; i < 12; i++) {
      final x = (i * 200.0 - cam.x * 0.4) * scale;
      canvas.drawCircle(
        Offset(x, (330 - cam.y * 0.4) * scale),
        44 * scale,
        haze,
      );
    }
    // Far tree line behind the buildings (slow parallax 0.5): pine and
    // sakura silhouettes so the horizon is not a flat band.
    if (!liteEffects) {
      for (var i = 0; i < 16; i++) {
        final x = (i * 170.0 + (i % 3) * 34 - cam.x * 0.5) * scale;
        final baseY = (352 - cam.y * 0.5) * scale;
        final pine = i % 3 == 0;
        canvas.drawRect(
          Rect.fromLTWH(
              x - 3 * scale, baseY - 34 * scale, 6 * scale, 34 * scale),
          Paint()..color = const Color(0xFF5A4632).withValues(alpha: 0.55),
        );
        canvas.drawCircle(
          Offset(x, baseY - 62 * scale),
          (pine ? 30 : 38) * scale,
          Paint()
            ..color = (pine ? const Color(0xFF4E7256) : const Color(0xFFF2B8C6))
                .withValues(alpha: 0.5),
        );
        canvas.drawCircle(
          Offset(x + 24 * scale, baseY - 44 * scale),
          24 * scale,
          Paint()
            ..color = (pine ? const Color(0xFF5E8567) : const Color(0xFFF8CDD8))
                .withValues(alpha: 0.45),
        );
      }
    }
    // Mid/near ground: opaque horizontal sidewalk parallel to buildings.
    // It covers the whole lower scene, replacing any road/photo vehicles.
    final walk = _r(WorldRect(0, 330, scene.width, scene.height - 330));
    canvas.drawRect(walk, Paint()..color = const Color(0xFFE7DCC4));
    canvas.drawRect(
      _r(WorldRect(0, 330, scene.width, 54)),
      Paint()..color = const Color(0xFFD8C9A8),
    );
    final horizontalJoint = Paint()
      ..color = const Color(0xFFB9AC97).withValues(alpha: 0.55)
      ..strokeWidth = 1.4;
    for (var y = 384.0; y < scene.height; y += 62) {
      canvas.drawLine(
        Offset(walk.left, (y - cam.y) * scale),
        Offset(walk.right, (y - cam.y) * scale),
        horizontalJoint,
      );
    }
    final joint = Paint()
      ..color = const Color(0xFFB9AC97).withValues(alpha: 0.6)
      ..strokeWidth = 1.2;
    for (var x = 0.0; x <= scene.width; x += 90) {
      canvas.drawLine(
        Offset((x - cam.x) * scale, walk.top),
        Offset((x - cam.x) * scale, walk.bottom),
        joint,
      );
    }
    canvas.drawLine(
      Offset(walk.left, walk.bottom),
      Offset(walk.right, walk.bottom),
      Paint()
        ..color = const Color(0xFF8A7B63)
        ..strokeWidth = 4 * scale,
    );
    // Trees lining both sides of the sidewalk: a far row along the top
    // edge (behind the walkers) and a near row along the bottom edge
    // (foreground, faster parallax), each casting a soft ground shadow
    // across the pavement so the street reads as a shaded avenue.
    final trunk = Paint()..color = const Color(0xFF6B4F35);
    final canopyFar = Paint()..color = const Color(0xFFF4C3D2);
    final canopyNear = Paint()..color = const Color(0xFFF0AFC4);
    final treeShadow = Paint()
      ..color = const Color(0xFF4A3B28).withValues(alpha: 0.16);
    final step = liteEffects ? 340.0 : 230.0;
    for (var wx = 120.0; wx < scene.width; wx += step) {
      // Far row.
      final fx = (wx - cam.x) * scale;
      final fy = (404 - cam.y) * scale;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(fx + 34 * scale, fy + 8 * scale),
          width: 118 * scale,
          height: 20 * scale,
        ),
        treeShadow,
      );
      canvas.drawRect(
        Rect.fromLTWH(fx - 4 * scale, fy - 56 * scale, 8 * scale, 56 * scale),
        trunk,
      );
      canvas.drawCircle(Offset(fx, fy - 84 * scale), 40 * scale, canopyFar);
      canvas.drawCircle(
          Offset(fx + 30 * scale, fy - 62 * scale), 27 * scale, canopyFar);
      canvas.drawCircle(
          Offset(fx - 30 * scale, fy - 64 * scale), 25 * scale, canopyFar);
      // Near row, offset half a step, bigger and lower.
      final nx = (wx + step / 2 - cam.x * 1.06) * scale;
      final ny = (716 - cam.y) * scale;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(nx + 44 * scale, ny + 6 * scale),
          width: 150 * scale,
          height: 24 * scale,
        ),
        treeShadow,
      );
      canvas.drawRect(
        Rect.fromLTWH(nx - 6 * scale, ny - 74 * scale, 12 * scale, 74 * scale),
        trunk,
      );
      canvas.drawCircle(Offset(nx, ny - 112 * scale), 54 * scale, canopyNear);
      canvas.drawCircle(
          Offset(nx + 42 * scale, ny - 82 * scale), 36 * scale, canopyNear);
      canvas.drawCircle(
          Offset(nx - 42 * scale, ny - 86 * scale), 33 * scale, canopyNear);
    }
    // Near: sakura branches foreground (fast parallax, top corners).
    final branch = Paint()
      ..color = const Color(0xFF6B4F35).withValues(alpha: 0.8)
      ..strokeWidth = 5 * scale
      ..strokeCap = StrokeCap.round;
    final blossom = Paint()
      ..color = const Color(0xFFF8BBD0).withValues(alpha: 0.85);
    for (var i = 0; i < 7; i++) {
      final x = (i * 360.0 - cam.x * 1.18) * scale;
      canvas.drawLine(
          Offset(x, -10), Offset(x + 70 * scale, 54 * scale), branch);
      for (var j = 0; j < 4; j++) {
        canvas.drawCircle(
          Offset(x + (18 + j * 18) * scale, (14 + (j % 2) * 22) * scale),
          (13 - j) * scale,
          blossom,
        );
      }
    }
  }

  /// Red torii gate + stone lanterns (石灯籠) before Tenmangu.
  void _paintToriiAndLanterns(Canvas canvas, Rect r, {bool prominent = false}) {
    final red = Paint()..color = const Color(0xFFC0392B);
    final cx = r.center.dx;
    final topY = prominent ? r.top : r.bottom - 118 * scale;
    final gateW = prominent ? r.width : 148 * scale;
    final pillarH = prominent ? r.height - 12 * scale : 108 * scale;
    // Double lintel, slightly curved ends.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
            cx - gateW / 2, topY, gateW, (prominent ? 18 : 13) * scale),
        Radius.circular(6 * scale),
      ),
      red,
    );
    canvas.drawRect(
      Rect.fromLTWH(
          cx - gateW * 0.39, topY + 30 * scale, gateW * 0.78, 11 * scale),
      red,
    );
    for (final side in [-1.0, 1.0]) {
      // Ground shadow under each pillar, stretched away from the sun.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
              cx + side * gateW * 0.34 + 16 * scale, r.bottom + 5 * scale),
          width: 74 * scale,
          height: 13 * scale,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.24),
      );
      canvas.drawRect(
        Rect.fromLTWH(
          cx + side * gateW * 0.34 - 9 * scale,
          topY + 12 * scale,
          18 * scale,
          pillarH,
        ),
        red,
      );
      // Stone lantern with warm window, grounded by its own shadow and
      // a soft pool of lamplight on the pavement.
      final lx = cx + side * (prominent ? gateW * 0.58 : 96 * scale);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(lx + 12 * scale, r.bottom + 4 * scale),
          width: 56 * scale,
          height: 11 * scale,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.26),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(lx, r.bottom + 2 * scale),
          width: 64 * scale,
          height: 14 * scale,
        ),
        Paint()..color = const Color(0xFFFFD98A).withValues(alpha: 0.28),
      );
      final stone = Paint()..color = const Color(0xFF9AA0A3);
      canvas.drawRect(
        Rect.fromLTWH(
            lx - 6 * scale, r.bottom - 44 * scale, 12 * scale, 44 * scale),
        stone,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
              lx - 14 * scale, r.bottom - 66 * scale, 28 * scale, 24 * scale),
          Radius.circular(4 * scale),
        ),
        stone,
      );
      canvas.drawCircle(
        Offset(lx, r.bottom - 54 * scale),
        6 * scale,
        Paint()..color = const Color(0xFFFFD98A),
      );
      final cap = Path()
        ..moveTo(lx - 18 * scale, r.bottom - 66 * scale)
        ..lineTo(lx, r.bottom - 82 * scale)
        ..lineTo(lx + 18 * scale, r.bottom - 66 * scale)
        ..close();
      canvas.drawPath(cap, Paint()..color = const Color(0xFF7C8489));
    }
    // Wooden plaque hung under the top lintel, sign integrated into
    // the gate instead of floating text above it.
    final plaque = Rect.fromCenter(
      center: Offset(cx, topY + 40 * scale),
      width: 118 * scale,
      height: 24 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(plaque, Radius.circular(4 * scale)),
      Paint()..color = const Color(0xFF4A3421),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          plaque.deflate(2.5 * scale), Radius.circular(3 * scale)),
      Paint()..color = const Color(0xFFF7ECD2),
    );
    _text(canvas, '太宰府天満宮', Offset(cx, plaque.top + 5 * scale), 13 * scale,
        const Color(0xFF7A1F16),
        bold: true);
  }

  /// Far skyline + mid houses at parallax factors, so the street has
  /// depth layers instead of one flat photo: distant roofs move slowly,
  /// near props move with the world.
  void _paintDepthLayers(Canvas canvas, Size size) {
    if (scene.isInterior) return;
    // Far layer: soft house silhouettes + roofs (parallax 0.35).
    final far = Paint()
      ..color = const Color(0xFF8FA6B5).withValues(alpha: 0.35);
    final farRoof = Paint()
      ..color = const Color(0xFF5B6B78).withValues(alpha: 0.4);
    for (var i = 0; i < 14; i++) {
      final wx = i * 210.0 + (i % 3) * 40;
      final x = (wx - cam.x * 0.35) * scale;
      final w = (120 + (i % 4) * 26) * scale;
      final h = (70 + (i % 3) * 34) * scale;
      final baseY = (360 - cam.y * 0.35) * scale;
      canvas.drawRect(Rect.fromLTWH(x, baseY - h, w, h), far);
      final roof = Path()
        ..moveTo(x - 6 * scale, baseY - h)
        ..lineTo(x + w / 2, baseY - h - 26 * scale)
        ..lineTo(x + w + 6 * scale, baseY - h)
        ..close();
      canvas.drawPath(roof, farRoof);
    }
    // Power poles + sagging wires (mid layer, world space).
    final pole = Paint()
      ..color = const Color(0xFF4A4038).withValues(alpha: 0.85)
      ..strokeWidth = 4 * scale;
    final wire = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..strokeWidth = 1.4 * scale
      ..style = PaintingStyle.stroke;
    for (var wx = 180.0; wx < scene.width; wx += 340) {
      final top = Offset((wx - cam.x) * scale, (70 - cam.y) * scale);
      final bottom = Offset((wx - cam.x) * scale, (470 - cam.y) * scale);
      canvas.drawLine(top, bottom, pole);
      canvas.drawLine(
        top + Offset(-26 * scale, 18 * scale),
        top + Offset(26 * scale, 18 * scale),
        pole,
      );
      final nextTop = Offset((wx + 340 - cam.x) * scale, (70 - cam.y) * scale);
      final sag = Path()
        ..moveTo(top.dx, top.dy + 18 * scale)
        ..quadraticBezierTo(
          (top.dx + nextTop.dx) / 2,
          top.dy + 58 * scale,
          nextTop.dx,
          nextTop.dy + 18 * scale,
        );
      canvas.drawPath(sag, wire);
    }
    // Crosswalks on the Kagoshima road only.
    if (_isDazaifu) return;
    final zebra = Paint()..color = Colors.white.withValues(alpha: 0.5);
    for (var wx = 420.0; wx < scene.width; wx += 680) {
      for (var i = 0; i < 5; i++) {
        canvas.drawRect(_r(WorldRect(wx + i * 26, 572, 16, 108)), zebra);
      }
    }
    // Station rails + waiting bench near the station building.
    if (!_isDazaifu) {
      final rail = Paint()
        ..color = const Color(0xFF9AA7B1)
        ..strokeWidth = 3 * scale;
      for (final dy in [0.0, 14.0]) {
        canvas.drawLine(
          Offset((20 - cam.x) * scale, (545 + dy - cam.y) * scale),
          Offset((640 - cam.x) * scale, (545 + dy - cam.y) * scale),
          rail,
        );
      }
      final tie = Paint()..color = const Color(0xFF6B4F35);
      for (var wx = 30.0; wx < 640; wx += 34) {
        canvas.drawRect(_r(WorldRect(wx, 540, 18, 24)), tie);
      }
    }
  }

  /// Near props with depth: vending machines, trees, bicycles, signs,
  /// plus animated pedestrians / cars / bicycle from ambient logic.
  void _paintStreetProps(Canvas canvas, Size size) {
    // Trees along the sidewalk.
    for (var wx = 330.0; wx < scene.width; wx += 430) {
      final base = Offset((wx - cam.x) * scale, (500 - cam.y) * scale);
      canvas.drawRect(
        Rect.fromLTWH(
          base.dx - 4 * scale,
          base.dy - 64 * scale,
          8 * scale,
          64 * scale,
        ),
        Paint()..color = const Color(0xFF6B4F35),
      );
      final leaf = Paint()
        ..color =
            (_isDazaifu ? const Color(0xFFF4A9C0) : const Color(0xFF5E9C59))
                .withValues(alpha: 0.9);
      canvas.drawCircle(base + Offset(0, -84 * scale), 34 * scale, leaf);
      canvas.drawCircle(
        base + Offset(-26 * scale, -62 * scale),
        24 * scale,
        leaf,
      );
      canvas.drawCircle(
        base + Offset(26 * scale, -62 * scale),
        24 * scale,
        leaf,
      );
    }
    if (!_isDazaifu) {
      // Vending machines beside combini + supermarket.
      for (final wx in [985.0, 2280.0]) {
        final r = _r(WorldRect(wx, 392, 54, 96));
        // Lit vending-machine glow spilling onto the sidewalk + shadow.
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(r.center.dx + 16 * scale, r.bottom + 8 * scale),
            width: 96 * scale,
            height: 20 * scale,
          ),
          Paint()..color = const Color(0xFFFFD98A).withValues(alpha: 0.35),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(6 * scale)),
          Paint()..color = const Color(0xFFD64545),
        );
        canvas.drawRect(
          Rect.fromLTWH(
            r.left + 7 * scale,
            r.top + 10 * scale,
            r.width - 14 * scale,
            r.height * 0.52,
          ),
          Paint()..color = const Color(0xFFBFE9FF),
        );
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(
            Rect.fromLTWH(
              r.left + (10 + i * 11) * scale,
              r.top + 16 * scale,
              7 * scale,
              16 * scale,
            ),
            Paint()
              ..color = [
                const Color(0xFFF2C14E),
                const Color(0xFF4EA5D9),
                const Color(0xFF7FB069),
                const Color(0xFFE4572E),
              ][i],
          );
        }
        _text(
          canvas,
          '飲み物',
          Offset(r.center.dx, r.bottom - 20 * scale),
          10 * scale,
          Colors.white,
          bold: true,
        );
      }
      // Street signs.
      for (final (wx, label) in [
        (360.0, '天文館 →'),
        (1300.0, '市役所 →'),
        (1960.0, '郵便局 →'),
        (2320.0, 'スーパー →'),
      ]) {
        final post = Offset((wx - cam.x) * scale, (430 - cam.y) * scale);
        canvas.drawLine(
          post,
          post + Offset(0, 70 * scale),
          Paint()
            ..color = const Color(0xFF37424D)
            ..strokeWidth = 4 * scale,
        );
        final signRect = Rect.fromCenter(
          center: post + Offset(30 * scale, 6 * scale),
          width: 92 * scale,
          height: 26 * scale,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(signRect, Radius.circular(5 * scale)),
          Paint()..color = const Color(0xFF1F5FA8),
        );
        _text(
          canvas,
          label,
          Offset(signRect.center.dx, signRect.top + 5 * scale),
          11 * scale,
          Colors.white,
          bold: true,
        );
      }
      // Parked bicycles.
      for (final wx in [700.0, 1650.0, 2430.0]) {
        _paintBicycle(
          canvas,
          Offset((wx - cam.x) * scale, (512 - cam.y) * scale),
          1,
          0,
        );
      }
      // Trash bins + paper lanterns: small details that read as Japan.
      for (final wx in [560.0, 1180.0, 1880.0]) {
        final bin = _r(WorldRect(wx, 468, 30, 42));
        canvas.drawRRect(
          RRect.fromRectAndRadius(bin, Radius.circular(4 * scale)),
          Paint()..color = const Color(0xFF4A5A54),
        );
        canvas.drawRect(
          Rect.fromLTWH(
            bin.left - 2 * scale,
            bin.top - 6 * scale,
            bin.width + 4 * scale,
            7 * scale,
          ),
          Paint()..color = const Color(0xFF37424D),
        );
        _text(
          canvas,
          'ごみ',
          Offset(bin.center.dx, bin.top + 12 * scale),
          9 * scale,
          Colors.white,
          bold: true,
        );
      }
      for (final wx in [820.0, 1120.0, 2050.0]) {
        final top = Offset((wx - cam.x) * scale, (356 - cam.y) * scale);
        canvas.drawLine(
          top,
          top + Offset(0, 18 * scale),
          Paint()
            ..color = const Color(0xFF37424D)
            ..strokeWidth = 2 * scale,
        );
        final lantern = Rect.fromCenter(
          center: top + Offset(0, 42 * scale),
          width: 34 * scale,
          height: 48 * scale,
        );
        // Warm glow halo.
        canvas.drawCircle(
          lantern.center,
          34 * scale,
          Paint()..color = const Color(0xFFFFC46B).withValues(alpha: 0.22),
        );
        canvas.drawOval(lantern, Paint()..color = const Color(0xFFFFE8C2));
        _text(
          canvas,
          '祭',
          Offset(lantern.center.dx, lantern.top + 14 * scale),
          16 * scale,
          const Color(0xFFB03A2E),
          bold: true,
        );
      }
    }
    // Animated ambient life.
    final t = ambient?.value ?? 0;
    final actors = ambientActorsAt(t, scene.width);
    for (final actor in liteEffects ? actors.take(3) : actors) {
      final pos = Offset(
        (actor.position.x - cam.x) * scale,
        (actor.position.y - cam.y) * scale,
      );
      if (pos.dx < -160 || pos.dx > size.width + 160) continue;
      switch (actor.kind) {
        case AmbientKind.pedestrian:
          _paintPedestrian(canvas, pos, actor);
        case AmbientKind.car:
          if (!_isDazaifu) _paintCar(canvas, pos, actor);
        case AmbientKind.bicycle:
          if (!_isDazaifu)
            _paintBicycle(
              canvas,
              pos,
              actor.facing,
              actor.phase,
              riderColor: Color(actor.colorValue),
            );
          // Bicycle bell rings as it passes: expanding sound arcs.
          final bell = (t * 1.4) % 1;
          if (!_isDazaifu && bell < 0.5) {
            final bellPaint = Paint()
              ..color = Colors.white.withValues(alpha: 0.65 - bell)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2 * scale;
            canvas.drawArc(
              Rect.fromCircle(
                center: pos + Offset(26 * scale, -52 * scale),
                radius: (8 + bell * 30) * scale,
              ),
              -0.9,
              1.8,
              false,
              bellPaint,
            );
            _text(
              canvas,
              '♪',
              pos + Offset(34 * scale, -78 * scale),
              16 * scale,
              Colors.white,
              bold: true,
            );
          }
        case AmbientKind.train:
          if (!_isDazaifu) _paintTrain(canvas, pos, actor);
        case AmbientKind.bus:
          if (!_isDazaifu) _paintBus(canvas, pos, actor);
        case AmbientKind.bird:
          _paintBird(canvas, pos, actor);
      }
    }
    // Foreground shrubs (fastest layer, bottom edge).
    final shrub = Paint()
      ..color = const Color(0xFF3F7A44).withValues(alpha: 0.55);
    for (var i = 0; i < 16; i++) {
      final wx = i * 190.0;
      final x = (wx - cam.x * 1.25) * scale;
      canvas.drawCircle(Offset(x, size.height + 18 * scale), 42 * scale, shrub);
    }
  }

  void _paintPedestrian(Canvas canvas, Offset feet, AmbientActor actor) {
    final s = scale * depthScale(actor.position.y, scene.height);
    final swing = math.sin(actor.phase);
    canvas.drawOval(
      Rect.fromCenter(
        center: feet + Offset(0, 3 * s),
        width: 30 * s,
        height: 8 * s,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    final hip = feet + Offset(0, -34 * s);
    for (final side in [-1, 1]) {
      canvas.drawLine(
        hip,
        feet +
            Offset(side * swing * 11 * s, -math.max(0, side * swing) * 5 * s),
        Paint()
          ..color = const Color(0xFF33506E)
          ..strokeWidth = 6 * s
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(feet.dx - 11 * s, feet.dy - 62 * s, 22 * s, 30 * s),
        Radius.circular(7 * s),
      ),
      Paint()..color = Color(actor.colorValue),
    );
    canvas.drawCircle(
      feet + Offset(0, -72 * s),
      10 * s,
      Paint()..color = const Color(0xFFF0C8A0),
    );
    canvas.drawArc(
      Rect.fromCircle(center: feet + Offset(0, -74 * s), radius: 10 * s),
      math.pi,
      math.pi,
      true,
      Paint()..color = const Color(0xFF2B211C),
    );
  }

  void _paintCar(Canvas canvas, Offset center, AmbientActor actor) {
    final s = scale;
    final dir = actor.facing.toDouble();
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(0, 26 * s),
        width: 150 * s,
        height: 16 * s,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: 150 * s, height: 42 * s),
        Radius.circular(14 * s),
      ),
      Paint()..color = Color(actor.colorValue),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center + Offset(-6 * dir * s, -30 * s),
          width: 82 * s,
          height: 34 * s,
        ),
        Radius.circular(12 * s),
      ),
      Paint()..color = Color(actor.colorValue),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: center + Offset(-6 * dir * s, -32 * s),
        width: 68 * s,
        height: 20 * s,
      ),
      Paint()..color = const Color(0xFFBFE9FF),
    );
    for (final dx in [-48.0, 48.0]) {
      canvas.drawCircle(
        center + Offset(dx * s, 22 * s),
        15 * s,
        Paint()..color = const Color(0xFF22262B),
      );
      canvas.drawCircle(
        center + Offset(dx * s, 22 * s),
        6 * s,
        Paint()..color = const Color(0xFFC9D2D9),
      );
    }
    canvas.drawCircle(
      center + Offset(72 * dir * s, 2 * s),
      6 * s,
      Paint()..color = const Color(0xFFFFF3A6),
    );
  }

  void _paintBicycle(
    Canvas canvas,
    Offset ground,
    int facing,
    double phase, {
    Color? riderColor,
  }) {
    final s = scale;
    final wheel = Paint()
      ..color = const Color(0xFF2B3138)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * s;
    final rear = ground + Offset(-24 * s, -16 * s);
    final front = ground + Offset(24 * s, -16 * s);
    canvas.drawCircle(rear, 16 * s, wheel);
    canvas.drawCircle(front, 16 * s, wheel);
    final frame = Paint()
      ..color = const Color(0xFF2E7D6B)
      ..strokeWidth = 3.4 * s
      ..strokeCap = StrokeCap.round;
    final seat = ground + Offset(-10 * s, -42 * s);
    final bars = ground + Offset(20 * s, -46 * s);
    canvas.drawLine(rear, seat, frame);
    canvas.drawLine(seat, ground + Offset(2 * s, -18 * s), frame);
    canvas.drawLine(ground + Offset(2 * s, -18 * s), bars, frame);
    canvas.drawLine(bars, front, frame);
    canvas.drawLine(seat + Offset(-8 * s, 0), seat + Offset(8 * s, 0), frame);
    if (riderColor != null) {
      final hip = seat + Offset(0, -16 * s);
      final pedal = math.sin(phase);
      for (final side in [-1, 1]) {
        canvas.drawLine(
          hip,
          ground + Offset((2 + side * pedal * 9) * s, -18 * s),
          Paint()
            ..color = const Color(0xFF33506E)
            ..strokeWidth = 5.4 * s
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.drawLine(
        hip,
        hip + Offset(10 * facing * s, -30 * s),
        Paint()
          ..color = riderColor
          ..strokeWidth = 11 * s
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        hip + Offset(13 * facing * s, -42 * s),
        9 * s,
        Paint()..color = const Color(0xFFF0C8A0),
      );
    }
  }

  void _paintTrain(Canvas canvas, Offset center, AmbientActor actor) {
    final s = scale;
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(18 * s, 30 * s),
        width: 430 * s,
        height: 18 * s,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );
    for (var car = 0; car < 2; car++) {
      final body = Rect.fromCenter(
        center: center + Offset((car * 216 - 108) * s, 0),
        width: 208 * s,
        height: 58 * s,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(body, Radius.circular(10 * s)),
        Paint()..color = const Color(0xFFE8ECEF),
      );
      canvas.drawRect(
        Rect.fromLTWH(body.left, body.top + 34 * s, body.width, 10 * s),
        Paint()..color = Color(actor.colorValue),
      );
      for (var i = 0; i < 6; i++) {
        canvas.drawRect(
          Rect.fromLTWH(
            body.left + (14 + i * 32) * s,
            body.top + 10 * s,
            22 * s,
            18 * s,
          ),
          Paint()..color = const Color(0xFF8FC7DE),
        );
      }
    }
    _text(
      canvas,
      '鹿児島中央',
      center + Offset(0, -44 * s),
      13 * s,
      Colors.white,
      bold: true,
    );
  }

  void _paintBus(Canvas canvas, Offset center, AmbientActor actor) {
    final s = scale;
    final dir = actor.facing.toDouble();
    canvas.drawOval(
      Rect.fromCenter(
        center: center + Offset(14 * s, 34 * s),
        width: 220 * s,
        height: 18 * s,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );
    final body = Rect.fromCenter(
      center: center,
      width: 214 * s,
      height: 62 * s,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(12 * s)),
      Paint()..color = Color(actor.colorValue),
    );
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          body.left + (16 + i * 38) * s,
          body.top + 10 * s,
          28 * s,
          22 * s,
        ),
        Paint()..color = const Color(0xFFBFE9FF),
      );
    }
    _text(
      canvas,
      '鹿児島バス',
      Offset(body.center.dx, body.bottom - 22 * s),
      12 * s,
      const Color(0xFF37424D),
      bold: true,
    );
    for (final dx in [-72.0, 72.0]) {
      canvas.drawCircle(
        center + Offset(dx * s, 32 * s),
        16 * s,
        Paint()..color = const Color(0xFF22262B),
      );
    }
    canvas.drawCircle(
      center + Offset(104 * dir * s, 8 * s),
      6 * s,
      Paint()..color = const Color(0xFFFFF3A6),
    );
  }

  void _paintBird(Canvas canvas, Offset pos, AmbientActor actor) {
    final s = scale;
    final flap = math.sin(actor.phase) * 7 * s;
    final wing = Paint()
      ..color = Color(actor.colorValue).withValues(alpha: 0.8)
      ..strokeWidth = 2.6 * s
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final left = Path()
      ..moveTo(pos.dx - 16 * s, pos.dy + flap)
      ..quadraticBezierTo(pos.dx - 7 * s, pos.dy - 6 * s, pos.dx, pos.dy);
    final right = Path()
      ..moveTo(pos.dx, pos.dy)
      ..quadraticBezierTo(
        pos.dx + 7 * s,
        pos.dy - 6 * s,
        pos.dx + 16 * s,
        pos.dy + flap,
      );
    canvas.drawPath(left, wing);
    canvas.drawPath(right, wing);
  }

  /// Perspective road trapezoid converging to a horizon vanishing point,
  /// dashes scroll with camera so walking feels forward like the reference.
  void _paintPerspectiveRoad(Canvas canvas, Size size) {
    final horizonY = size.height * 0.42;
    final cx = size.width / 2;
    final road = Path()
      ..moveTo(cx - size.width * 0.06, horizonY)
      ..lineTo(cx + size.width * 0.06, horizonY)
      ..lineTo(size.width * 0.92, size.height)
      ..lineTo(size.width * 0.08, size.height)
      ..close();
    canvas.drawPath(
      road,
      Paint()..color = const Color(0xFF4A4F55).withValues(alpha: 0.34),
    );
    // Edge lines
    final edge = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 3;
    canvas.drawLine(
      Offset(cx - size.width * 0.06, horizonY),
      Offset(size.width * 0.08, size.height),
      edge,
    );
    canvas.drawLine(
      Offset(cx + size.width * 0.06, horizonY),
      Offset(size.width * 0.92, size.height),
      edge,
    );
    // Centre dashes, larger near camera, scrolling with player depth.
    final dashPaint = Paint()..color = Colors.white.withValues(alpha: 0.75);
    final scroll = (cam.y % 90) / 90;
    for (var i = 0; i < 6; i++) {
      final t = ((i + scroll) / 6).clamp(0.0, 1.0);
      final y = horizonY + (size.height - horizonY) * t * t;
      final w = 2 + 10 * t;
      final h = 3 + 22 * t;
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, y), width: w, height: h),
        dashPaint,
      );
    }
  }

  /// Subtle falling petals only — the real sakura photo stays visible.
  void _paintSakuraRoad(Canvas canvas, Size size) {
    final petal = Paint()
      ..color = const Color(0xFFF8BBD0).withValues(alpha: 0.5);
    for (var i = 0; i < 18; i++) {
      final seed = i * 137.5;
      final fall = (petalPhase * 26 + seed) % 520;
      final x = (seed * 7.3) % scene.width + 18 * ((fall / 60) % 2 - 1);
      final y = 120 + fall;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset((x - cam.x) * scale, (y - cam.y) * scale),
          width: 7 * scale,
          height: 5 * scale,
        ),
        petal,
      );
    }
  }

  /// Stone sandō path + zone labels over the real-photo layers, so the
  /// walk torii→bridge→pond→hall reads as one continuous approach.
  void _paintTenmanguApproach(Canvas canvas, Size size) {
    // Paved path band the player walks on.
    final path = _r(const WorldRect(0, 430, tenmanguSceneWidth, 170));
    canvas.drawRect(
      path,
      Paint()..color = const Color(0xFFD8CDB8).withValues(alpha: 0.55),
    );
    final joint = Paint()
      ..color = const Color(0xFF9A8B72).withValues(alpha: 0.5)
      ..strokeWidth = 1.2;
    for (var x = 0.0; x <= tenmanguSceneWidth; x += 90) {
      canvas.drawLine(
        Offset((x - cam.x) * scale, path.top),
        Offset((x - cam.x) * scale, path.bottom),
        joint,
      );
    }
    // Red bridge rails hint at the bridge zone.
    final rail = Paint()
      ..color = const Color(0xFFC0392B).withValues(alpha: 0.85)
      ..strokeWidth = 5 * scale
      ..strokeCap = StrokeCap.round;
    for (final y in [428.0, 596.0]) {
      canvas.drawLine(
        Offset((430 - cam.x) * scale, (y - cam.y) * scale),
        Offset((770 - cam.x) * scale, (y - cam.y) * scale),
        rail,
      );
    }
    // Pine/sakura trees and stone lanterns lining both sides of the
    // sandō, with ground shadows, so the approach has depth instead
    // of photos floating over a flat path band.
    final trunk = Paint()..color = const Color(0xFF5A4632);
    final groundShadow = Paint()..color = Colors.black.withValues(alpha: 0.2);
    final treeStep = liteEffects ? 420.0 : 280.0;
    var treeIndex = 0;
    for (var wx = 150.0; wx < tenmanguSceneWidth; wx += treeStep) {
      treeIndex++;
      for (final (rowY, sizeMul, parallax) in [
        (446.0, 0.78, 0.94),
        (612.0, 1.12, 1.05),
      ]) {
        final x = (wx - cam.x * parallax) * scale;
        final y = (rowY - cam.y) * scale;
        final pine = (treeIndex + (rowY > 500 ? 1 : 0)) % 3 == 0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + 30 * scale * sizeMul, y + 5 * scale),
            width: 104 * scale * sizeMul,
            height: 17 * scale * sizeMul,
          ),
          groundShadow,
        );
        canvas.drawRect(
          Rect.fromLTWH(x - 4 * scale * sizeMul, y - 52 * scale * sizeMul,
              8 * scale * sizeMul, 52 * scale * sizeMul),
          trunk,
        );
        final canopy = Paint()
          ..color = pine
              ? const Color(0xFF4E7256).withValues(alpha: 0.92)
              : const Color(0xFFF2B8C6).withValues(alpha: 0.92);
        canvas.drawCircle(
            Offset(x, y - 82 * scale * sizeMul), 38 * scale * sizeMul, canopy);
        canvas.drawCircle(
            Offset(x + 28 * scale * sizeMul, y - 60 * scale * sizeMul),
            25 * scale * sizeMul,
            canopy);
        canvas.drawCircle(
            Offset(x - 28 * scale * sizeMul, y - 62 * scale * sizeMul),
            23 * scale * sizeMul,
            canopy);
      }
      // Stone lantern pair between trees, warm window + ground shadow.
      for (final rowY in [452.0, 606.0]) {
        final lx = (wx + treeStep / 2 - cam.x) * scale;
        final ly = (rowY - cam.y) * scale;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(lx + 10 * scale, ly + 3 * scale),
            width: 46 * scale,
            height: 9 * scale,
          ),
          groundShadow,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(lx, ly + 2 * scale),
            width: 54 * scale,
            height: 12 * scale,
          ),
          Paint()..color = const Color(0xFFFFD98A).withValues(alpha: 0.3),
        );
        final stone = Paint()..color = const Color(0xFF9AA0A3);
        canvas.drawRect(
          Rect.fromLTWH(
              lx - 5 * scale, ly - 36 * scale, 10 * scale, 36 * scale),
          stone,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
                lx - 12 * scale, ly - 56 * scale, 24 * scale, 21 * scale),
            Radius.circular(4 * scale),
          ),
          stone,
        );
        canvas.drawCircle(
          Offset(lx, ly - 45 * scale),
          5.5 * scale,
          Paint()..color = const Color(0xFFFFD98A),
        );
        final cap = Path()
          ..moveTo(lx - 16 * scale, ly - 56 * scale)
          ..lineTo(lx, ly - 70 * scale)
          ..lineTo(lx + 16 * scale, ly - 56 * scale)
          ..close();
        canvas.drawPath(cap, Paint()..color = const Color(0xFF7C8489));
      }
    }
    for (final zone in tenmanguZones) {
      _labelPill(
        canvas,
        '${zone.labelJa} ${zone.labelVi}',
        Offset((zone.centerX - cam.x) * scale, (402 - cam.y) * scale),
      );
    }
    // Exit back to the sakura road at the torii end.
    final exit = _r(const WorldRect(40, 536, 140, 56));
    canvas.drawRRect(
      RRect.fromRectAndRadius(exit, const Radius.circular(10)),
      Paint()..color = const Color(0xFFFFF3D6).withValues(alpha: 0.92),
    );
    _text(
      canvas,
      '出口 Ra đường cây',
      exit.center,
      13,
      const Color(0xFF7A4A21),
      bold: true,
    );
  }

  void _paintInterior(Canvas canvas, Size size) {
    if (scene.id == 'dz-tenmangu') {
      _paintTenmanguApproach(canvas, size);
      return;
    }
    if (photoBackground) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: 0.14),
      );
    } else {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFFF3EAD9),
      );
    }
    // Floor tiles
    final tile = Paint()
      ..color =
          const Color(0xFFE2D5BE).withValues(alpha: photoBackground ? 0.35 : 1)
      ..strokeWidth = 1;
    for (var x = 0.0; x <= scene.width; x += 75) {
      canvas.drawLine(
        Offset((x - cam.x) * scale, (0 - cam.y) * scale),
        Offset((x - cam.x) * scale, (scene.height - cam.y) * scale),
        tile,
      );
    }
    for (var y = 0.0; y <= scene.height; y += 75) {
      canvas.drawLine(
        Offset((0 - cam.x) * scale, (y - cam.y) * scale),
        Offset((scene.width - cam.x) * scale, (y - cam.y) * scale),
        tile,
      );
    }
    // Back wall
    canvas.drawRect(
      _r(const WorldRect(0, 0, 900, 70)),
      Paint()
        ..color = const Color(0xFF8A6D4F)
            .withValues(alpha: photoBackground ? 0.75 : 1),
    );
    final location = locations.firstWhere((l) => l.id == scene.id);
    _text(
      canvas,
      // Combini sign already brands the shop; don't repeat コンビニ.
      scene.id == 'combini'
          ? 'MINAMI マート'
          : '${location.sign}  ${location.nameJa}',
      Offset((450 - cam.x) * scale, (24 - cam.y) * scale),
      18,
      Colors.white,
      bold: true,
    );
    if (scene.id == 'combini') {
      _paintCombiniInterior(canvas, size);
      return;
    }

    // Warm ceiling-light pools on the floor.
    for (final lx in [220.0, 450.0, 680.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset((lx - cam.x) * scale, (330 - cam.y) * scale),
          width: 300 * scale,
          height: 150 * scale,
        ),
        Paint()..color = const Color(0xFFFFE3A3).withValues(alpha: 0.16),
      );
    }
    for (final obstacle in scene.obstacles) {
      final r = _r(obstacle);
      final isCounter = obstacle.width >= 300 && obstacle.top < 220;
      // Contact shadow under shelves/counters grounds them in the room.
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(r.center.dx + 14 * scale, r.bottom + 8 * scale),
          width: r.width * 1.04,
          height: 18 * scale,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.20),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(8)),
        Paint()
          ..color =
              isCounter ? const Color(0xFF6B4F35) : const Color(0xFF2E7D6B),
      );
      // Goods on shelves / counter items
      final goods = [
        const Color(0xFFF2C14E),
        const Color(0xFFE4572E),
        const Color(0xFF4EA5D9),
        const Color(0xFF7FB069),
      ];
      final count = (obstacle.width / 46).floor();
      for (var i = 0; i < count; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              r.left + 8 + i * 46 * scale,
              r.top + 7,
              30 * scale,
              r.height - 14,
            ),
            const Radius.circular(4),
          ),
          Paint()..color = goods[i % goods.length],
        );
      }
    }
    // Themed aisle / counter signs so each interior teaches its vocab.
    final signs = switch (scene.id) {
      'supermarket' => const ['野菜', '肉', '魚', 'レジ'],
      'postoffice' => const ['荷物窓口', '切手', '伝票'],
      'vending' => const ['飲み物', 'お茶', 'コーヒー'],
      'combini' => const ['おにぎり', '飲み物', 'レジ'],
      'station' => const ['改札', 'きっぷ', 'ホーム'],
      'ramen' => const ['ラーメン', '餃子', '水'],
      _ => const <String>[],
    };
    for (var i = 0; i < signs.length && i < scene.obstacles.length; i++) {
      final r = _r(scene.obstacles[i]);
      _hangingSign(canvas, signs[i], Offset(r.center.dx, r.top - 30 * scale));
    }
    // Exit door
    final exit = _r(const WorldRect(408, 548, 84, 52));
    canvas.drawRect(exit, Paint()..color = const Color(0xFFFFF3D6));
    canvas.drawRect(
      exit,
      Paint()
        ..color = const Color(0xFF37424D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _text(
      canvas,
      _isDazaifu ? '出口 Ra đường cây' : '出口 Ra phố',
      exit.center + const Offset(0, -8),
      11,
      const Color(0xFF37424D),
      bold: true,
    );
  }

  /// Small hanging aisle sign on two strings, above the shelf instead
  /// of printed flat on it.
  void _hangingSign(Canvas canvas, String text, Offset center) {
    final string = Paint()
      ..color = const Color(0xFF8A6D4F)
      ..strokeWidth = 1.4;
    for (final dx in [-16.0, 16.0]) {
      canvas.drawLine(
        center + Offset(dx * scale, -26 * scale),
        center + Offset(dx * scale, -8),
        string,
      );
    }
    _labelPill(canvas, text, center + const Offset(0, -8));
  }

  /// Detailed hand-drawn combini interior (pixel-art style sprites
  /// drawn on canvas — no external asset packs, no license risk):
  /// checker floor, tiered shelves with onigiri/bento/drinks, hanging
  /// aisle signs, register with scanner, glowing freezer, entrance
  /// mat, contact shadows under everything, quest glow on onigiri.
  void _paintCombiniInterior(Canvas canvas, Size size) {
    final t = ambient?.value ?? 0;
    // Checker tile floor.
    for (var gx = 0; gx < 12; gx++) {
      for (var gy = 0; gy < 8; gy++) {
        if ((gx + gy).isEven) continue;
        canvas.drawRect(
          _r(WorldRect(gx * 75, 70 + gy * 66, 75, 66)),
          Paint()..color = const Color(0xFFE8DCC4),
        );
      }
    }
    // Daruma logo on the back wall.
    final logoC = Offset((120 - cam.x) * scale, (35 - cam.y) * scale);
    canvas.drawCircle(
      logoC,
      17 * scale,
      Paint()..color = const Color(0xFFD64545),
    );
    canvas.drawCircle(
      logoC + Offset(0, -4 * scale),
      6 * scale,
      Paint()..color = Colors.white,
    );
    _text(
      canvas,
      'MINAMI',
      logoC + Offset(0, 20 * scale),
      9 * scale,
      Colors.white,
      bold: true,
    );

    void shadow(Rect r) => canvas.drawOval(
          Rect.fromCenter(
            center: Offset(r.center.dx + 12 * scale, r.bottom + 7 * scale),
            width: r.width * 1.05,
            height: 16 * scale,
          ),
          Paint()..color = Colors.black.withValues(alpha: 0.22),
        );

    // Three shelf rows: onigiri / drinks / bento.
    const shelfKinds = ['onigiri', 'drinks', 'bento'];
    const shelfSigns = ['おにぎり', '飲み物', 'お弁当'];
    for (var row = 0; row < 3; row++) {
      final r = _r(scene.obstacles[row]);
      shadow(r);
      // Quest highlight: pulsing glow around the onigiri shelf.
      if (questHighlight && row == 0) {
        final pulse = 0.45 + 0.3 * math.sin(t * 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            r.inflate(10 * scale),
            Radius.circular(14 * scale),
          ),
          Paint()
            ..color = const Color(0xFFFFC107).withValues(alpha: pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 * scale,
        );
        _hangingSign(
          canvas,
          'おにぎりはこちら ↓',
          Offset(r.center.dx, r.top - 58 * scale),
        );
      }
      // Shelf frame + tiers.
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(7 * scale)),
        Paint()..color = const Color(0xFF37424D),
      );
      for (var tier = 0; tier < 2; tier++) {
        final tierY = r.top + (6 + tier * 20) * scale;
        canvas.drawRect(
          Rect.fromLTWH(
            r.left + 5 * scale,
            tierY + 15 * scale,
            r.width - 10 * scale,
            3 * scale,
          ),
          Paint()..color = const Color(0xFFC9D2D9),
        );
        for (var i = 0; i < 8; i++) {
          final x = r.left + (12 + i * 36) * scale;
          switch (shelfKinds[row]) {
            case 'onigiri':
              // White triangle, green nori band, price tag.
              final tri = Path()
                ..moveTo(x + 11 * scale, tierY)
                ..lineTo(x + 22 * scale, tierY + 15 * scale)
                ..lineTo(x, tierY + 15 * scale)
                ..close();
              canvas.drawPath(tri, Paint()..color = Colors.white);
              canvas.drawRect(
                Rect.fromLTWH(
                  x + 7 * scale,
                  tierY + 8 * scale,
                  8 * scale,
                  7 * scale,
                ),
                Paint()..color = const Color(0xFF2E7D32),
              );
            case 'drinks':
              canvas.drawRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(x + 4 * scale, tierY, 13 * scale, 15 * scale),
                  Radius.circular(3 * scale),
                ),
                Paint()
                  ..color = const [
                    Color(0xFF4EA5D9),
                    Color(0xFFF2C14E),
                    Color(0xFF7FB069),
                    Color(0xFFE4572E),
                  ][(i + tier) % 4],
              );
              canvas.drawRect(
                Rect.fromLTWH(
                  x + 7 * scale,
                  tierY - 3 * scale,
                  7 * scale,
                  4 * scale,
                ),
                Paint()..color = Colors.white,
              );
            default: // bento boxes with lids
              canvas.drawRRect(
                RRect.fromRectAndRadius(
                  Rect.fromLTWH(x, tierY + 2 * scale, 24 * scale, 13 * scale),
                  Radius.circular(3 * scale),
                ),
                Paint()
                  ..color = const [
                    Color(0xFFF6E3C5),
                    Color(0xFFF9D5C3),
                    Color(0xFFDCEBC8),
                  ][(i + tier) % 3],
              );
              canvas.drawRect(
                Rect.fromLTWH(x, tierY + 2 * scale, 24 * scale, 4 * scale),
                Paint()..color = const Color(0xFFB03A2E),
              );
          }
          // Price tag.
          canvas.drawRect(
            Rect.fromLTWH(
              x + 2 * scale,
              tierY + 16 * scale,
              18 * scale,
              4 * scale,
            ),
            Paint()..color = const Color(0xFFFFF3A6),
          );
        }
      }
      _hangingSign(
        canvas,
        shelfSigns[row],
        Offset(r.center.dx, r.top - 24 * scale),
      );
    }

    // Counter with register, scanner and レジ hanging sign.
    final counter = _r(scene.obstacles[3]);
    shadow(counter);
    canvas.drawRRect(
      RRect.fromRectAndRadius(counter, Radius.circular(8 * scale)),
      Paint()..color = const Color(0xFF6B4F35),
    );
    canvas.drawRect(
      Rect.fromLTWH(counter.left, counter.top, counter.width, 10 * scale),
      Paint()..color = const Color(0xFF8A6D4F),
    );
    // Register machine in front of Yuki (NPC stands behind counter).
    final reg = Rect.fromLTWH(
      counter.center.dx - 30 * scale,
      counter.top - 34 * scale,
      60 * scale,
      36 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(reg, Radius.circular(5 * scale)),
      Paint()..color = const Color(0xFF2B3138),
    );
    canvas.drawRect(
      Rect.fromLTWH(
        reg.left + 6 * scale,
        reg.top + 5 * scale,
        reg.width - 12 * scale,
        16 * scale,
      ),
      Paint()..color = const Color(0xFFBFE9FF),
    );
    _text(
      canvas,
      '¥150',
      Offset(reg.center.dx, reg.top + 6 * scale),
      11 * scale,
      const Color(0xFF1F5FA8),
      bold: true,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          reg.left + (7 + i * 13) * scale,
          reg.bottom - 11 * scale,
          9 * scale,
          7 * scale,
        ),
        Paint()..color = const Color(0xFFC9D2D9),
      );
    }
    // Barcode scanner with red beam.
    final scan = Offset(counter.right - 44 * scale, counter.top - 8 * scale);
    canvas.drawLine(
      scan,
      scan + Offset(0, -26 * scale),
      Paint()
        ..color = const Color(0xFF37424D)
        ..strokeWidth = 5 * scale
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      scan + Offset(0, -30 * scale),
      6 * scale,
      Paint()..color = const Color(0xFFD64545),
    );
    canvas.drawLine(
      scan + Offset(0, -30 * scale),
      scan + Offset(-34 * scale, 2 * scale),
      Paint()
        ..color = const Color(0xFFFF5252).withValues(alpha: 0.55)
        ..strokeWidth = 2 * scale,
    );
    _hangingSign(
      canvas,
      'レジ',
      Offset(counter.center.dx, counter.top - 62 * scale),
    );

    // Freezer with pale-blue glow and drink rows.
    final freezer = _r(scene.obstacles[4]);
    shadow(freezer);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(freezer.center.dx, freezer.bottom + 12 * scale),
        width: freezer.width * 1.5,
        height: 30 * scale,
      ),
      Paint()..color = const Color(0xFF9AD6FF).withValues(alpha: 0.35),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(freezer, Radius.circular(7 * scale)),
      Paint()..color = const Color(0xFFDFF3FF),
    );
    canvas.drawRect(
      freezer,
      Paint()
        ..color = const Color(0xFF7FB6D9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * scale,
    );
    canvas.drawLine(
      Offset(freezer.center.dx, freezer.top),
      Offset(freezer.center.dx, freezer.bottom),
      Paint()
        ..color = const Color(0xFF7FB6D9)
        ..strokeWidth = 3 * scale,
    );
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          freezer.left + (10 + i * 18) * scale,
          freezer.top + 10 * scale,
          11 * scale,
          20 * scale,
        ),
        Paint()
          ..color = const [
            Color(0xFF4EA5D9),
            Color(0xFFF2C14E),
            Color(0xFF7FB069),
          ][i % 3],
      );
    }
    _hangingSign(
      canvas,
      '冷たい飲み物',
      Offset(freezer.center.dx, freezer.top - 24 * scale),
    );

    // Entrance mat + exit door.
    final mat = _r(const WorldRect(368, 512, 164, 40));
    canvas.drawRRect(
      RRect.fromRectAndRadius(mat, Radius.circular(8 * scale)),
      Paint()..color = const Color(0xFF476A78),
    );
    _text(
      canvas,
      'いらっしゃいませ',
      Offset(mat.center.dx, mat.top + 10 * scale),
      12 * scale,
      Colors.white,
      bold: true,
    );
    final exit = _r(const WorldRect(408, 548, 84, 52));
    canvas.drawRect(exit, Paint()..color = const Color(0xFFFFF3D6));
    canvas.drawRect(
      exit,
      Paint()
        ..color = const Color(0xFF37424D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _text(
      canvas,
      '出口 Ra phố',
      exit.center + const Offset(0, -8),
      11,
      const Color(0xFF37424D),
      bold: true,
    );
  }

  void _labelPill(Canvas canvas, String text, Offset center) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Color(0xFF293D43),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + 8),
        width: painter.width + 14,
        height: 20,
      ),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = Colors.white.withValues(alpha: 0.88),
    );
    painter.paint(canvas, Offset(center.dx - painter.width / 2, center.dy + 1));
  }

  void _text(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color, {
    bool bold = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - Offset(painter.width / 2, 0));
  }

  @override
  bool shouldRepaint(covariant _WorldPainter old) =>
      old.scene.id != scene.id ||
      old.cam.x != cam.x ||
      old.cam.y != cam.y ||
      old.petalPhase != petalPhase ||
      old.completed != completed ||
      old.photoBackground != photoBackground ||
      old.player?.x != player?.x ||
      old.player?.y != player?.y ||
      old.questHighlight != questHighlight ||
      old.liteEffects != liteEffects;
}
