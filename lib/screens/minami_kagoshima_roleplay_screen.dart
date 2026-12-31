import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../features/kagoshima_roleplay/kagoshima_roleplay_data.dart';
import '../tts_reader.dart';
import '../widgets/minami_logo_mark.dart';

/// Kagoshima roleplay street: walk a stylized 2D street, tap a location,
/// and hold a scripted Japanese conversation with an AI-roleplay local.
/// Tap choices always work (including the Facebook in-app browser);
/// microphone replies need Safari/Chrome and degrade to guidance text.
class MinamiKagoshimaRoleplayScreen extends StatefulWidget {
  const MinamiKagoshimaRoleplayScreen({super.key, this.micEnabled = true});

  /// False forces the microphone-unavailable guidance (used in tests).
  final bool micEnabled;

  @override
  State<MinamiKagoshimaRoleplayScreen> createState() =>
      _MinamiKagoshimaRoleplayScreenState();
}

class _MinamiKagoshimaRoleplayScreenState
    extends State<MinamiKagoshimaRoleplayScreen> {
  static const _pointsKey = 'kagoshima_roleplay_points';
  static const _doneKey = 'kagoshima_roleplay_done';

  final stt.SpeechToText _speech = stt.SpeechToText();

  RoleplayCharacter? _active;
  int _stepIndex = 0;
  int _questPoints = 0;
  ReplyChoice? _lastChoice;
  bool _questFinished = false;

  int _totalPoints = 0;
  Set<String> _completed = {};

  bool _hintShown = false;
  bool _hintUsedThisStep = false;
  Timer? _hintTimer;

  bool _listening = false;
  String _recognized = '';
  String? _micMessage;

  RoleplayLocation get _avatarLocation {
    final active = _active;
    if (active == null) return kagoshimaLocations[1];
    return kagoshimaLocations.firstWhere((l) => l.id == active.locationId);
  }

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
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
    setState(() {
      _active = character;
      _stepIndex = 0;
      _questPoints = 0;
      _lastChoice = null;
      _questFinished = false;
      _recognized = '';
      _micMessage = null;
      _hintShown = false;
      _hintUsedThisStep = false;
    });
    _armHintTimer();
  }

  /// Beginners who cannot answer get a suggested sentence automatically
  /// after a while, with no harsh penalty.
  void _armHintTimer() {
    _hintTimer?.cancel();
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
    final character = _active;
    if (character == null || _lastChoice != null) return;
    _hintTimer?.cancel();
    // Using a hint only reduces points slightly (10 -> 7, 5 -> 4).
    final earned = _hintUsedThisStep && choice.points > 0
        ? (choice.points * 0.7).round()
        : choice.points;
    setState(() {
      _lastChoice = choice;
      _questPoints += earned;
      if (choice.points == 0) _hintShown = true;
    });
  }

  void _nextStep() {
    final character = _active;
    if (character == null) return;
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

  Future<void> _toggleMic() async {
    final character = _active;
    if (character == null || _questFinished || _lastChoice != null) return;
    if (!widget.micEnabled) {
      setState(() => _micMessage =
          'Mic chưa dùng được ở đây. Nếu bạn mở từ Facebook, hãy mở bằng Safari/Chrome để nói, hoặc chạm chọn câu trả lời bên dưới.');
      return;
    }
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    bool available = false;
    try {
      available = await _speech
          .initialize(
            onStatus: (status) {
              if ((status == 'done' || status == 'notListening') && mounted) {
                setState(() => _listening = false);
              }
            },
            onError: (_) {
              if (mounted) {
                setState(() {
                  _listening = false;
                  _micMessage =
                      'Không nghe được mic. Hãy mở bằng Safari/Chrome và cho phép dùng micro, hoặc chạm chọn câu trả lời.';
                });
              }
            },
          )
          .timeout(const Duration(seconds: 10), onTimeout: () => false);
    } catch (_) {
      available = false;
    }
    if (!mounted) return;
    if (!available) {
      setState(() => _micMessage =
          'Trình duyệt này chưa cấp mic (Facebook trong điện thoại thường chặn mic). Hãy mở bằng Safari/Chrome để nói, hoặc chạm chọn câu trả lời bên dưới.');
      return;
    }
    setState(() {
      _listening = true;
      _recognized = '';
      _micMessage = 'Đang nghe… hãy nói câu trả lời bằng tiếng Nhật.';
    });
    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          setState(() => _recognized = result.recognizedWords);
          if (result.finalResult) {
            final step = character.steps[_stepIndex];
            final index =
                matchSpokenReply(result.recognizedWords, step.choices);
            setState(() => _listening = false);
            if (index >= 0) {
              _choose(step.choices[index]);
            } else {
              setState(() => _micMessage =
                  'Mình chưa nghe rõ câu trả lời. Bạn nói lại hoặc chạm chọn câu bên dưới nhé.');
            }
          }
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: 'ja-JP',
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: false,
          listenMode: stt.ListenMode.dictation,
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _listening = false;
          _micMessage =
              'Không mở được mic. Hãy thử Safari/Chrome hoặc chạm chọn câu trả lời.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const MinamiAppBarTitle('Phố Kagoshima nhập vai'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            children: [
              const MinamiLogoMark(size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đi dạo Kagoshima, nói tiếng Nhật với người bản xứ AI',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Chip(
                avatar: const Icon(Icons.stars_rounded, size: 18),
                label: Text('$_totalPoints điểm'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Chạm vào một địa điểm để đi tới và trò chuyện. Bật mic nói tiếng Nhật, hoặc chạm chọn câu trả lời.',
            style: TextStyle(color: Color(0xFF686868), height: 1.4),
          ),
          const SizedBox(height: 8),
          const Text(
            '🎮 Quyền lợi thành viên MINAMI: chơi thử miễn phí, đăng nhập để lưu điểm, kết bạn và tìm bạn học cùng luyện hội thoại.',
            style: TextStyle(color: Color(0xFF963D43), height: 1.4),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final city in roleplayCities)
                Chip(
                  avatar: Icon(
                    city.unlocked
                        ? Icons.location_city_rounded
                        : Icons.lock_rounded,
                    size: 16,
                  ),
                  label: Text(
                    city.unlocked
                        ? '${city.nameVi} ${city.nameJa}'
                        : '${city.nameVi} · ${city.noteVi}',
                  ),
                  backgroundColor: city.unlocked
                      ? const Color(0xFFF3E2E4)
                      : const Color(0xFFF1EFEc),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _streetScene(),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Ảnh Kagoshima: Nam',
              style: TextStyle(fontSize: 11, color: Color(0xFF99928C)),
            ),
          ),
          const SizedBox(height: 14),
          if (_active == null) _questList() else _dialoguePanel(),
        ],
      ),
    );
  }

  Widget _streetScene() {
    final avatar = _avatarLocation;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            return Stack(
              children: [
                const Positioned.fill(child: CustomPaint(painter: _StreetPainter())),
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.55,
                    child: _PhotoImage(
                      asset: _locationPhotos['station']!,
                      height: h,
                    ),
                  ),
                ),
                for (final location in kagoshimaLocations)
                  Positioned(
                    left: location.x * w - 34,
                    top: location.y * h,
                    width: 68,
                    child: _building(location),
                  ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.easeInOut,
                  left: avatar.x * w - 16,
                  top: h * 0.72,
                  child: const Column(
                    children: [
                      Text('🚶', style: TextStyle(fontSize: 30)),
                      Text(
                        'Bạn',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _building(RoleplayLocation location) {
    final character = kagoshimaCharacters
        .firstWhere((c) => c.locationId == location.id);
    final selected = _active?.locationId == location.id;
    final done = _completed.contains(character.id);
    return Semantics(
      button: true,
      label: '${location.nameVi}, ${character.questVi}',
      child: InkWell(
        onTap: () => _startQuest(character),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: Color(location.colorValue),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? Colors.amber : Colors.white,
                  width: selected ? 3 : 1.5,
                ),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3)),
                ],
              ),
              child: Column(
                children: [
                  Text(character.face, style: const TextStyle(fontSize: 22)),
                  Text(
                    location.sign,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              done ? '✓ ${location.nameVi}' : location.nameVi,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF293D43),
              ),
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
        const Text(
          'NHIỆM VỤ TRÊN PHỐ',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w800,
            color: Color(0xFF77716E),
          ),
        ),
        const SizedBox(height: 10),
        for (final character in kagoshimaCharacters)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFFE8E5E2)),
            ),
            child: ListTile(
              leading: Text(character.face, style: const TextStyle(fontSize: 28)),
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

  Widget _dialoguePanel() {
    final character = _active!;
    if (_questFinished) {
      final stars = questStars(_questPoints, character.maxPoints);
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE8E5E2)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Text(character.face, style: const TextStyle(fontSize: 44)),
              const SizedBox(height: 8),
              Text(
                character.doneVi,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                '${'⭐' * stars}${'☆' * (3 - stars)}  '
                '$_questPoints/${character.maxPoints} điểm',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
                      onPressed: () => setState(() => _active = null),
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
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE8E5E2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_locationPhotos.containsKey(character.locationId)) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _PhotoImage(
                  asset: _locationPhotos[character.locationId]!,
                  height: 110,
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Text(character.face, style: const TextStyle(fontSize: 34)),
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
                        'Nhiệm vụ: ${character.questVi} · '
                        'Lượt ${_stepIndex + 1}/${character.steps.length} · '
                        '$_questPoints điểm',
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
                  onPressed: () => setState(() => _active = null),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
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
                      'Đọc theo bằng mic hoặc chạm chọn câu đó bên dưới. Dùng gợi ý chỉ giảm nhẹ điểm thôi.',
                      style: TextStyle(fontSize: 12.5, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: last == null ? _toggleMic : null,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor:
                      _listening ? const Color(0xFFB3261E) : null,
                ),
                icon: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded),
                label: Text(
                  _listening
                      ? 'Đang nghe… chạm để dừng'
                      : 'Bật mic nói tiếng Nhật',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (_recognized.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Bạn vừa nói: $_recognized'),
            ],
            if (_micMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _micMessage!,
                style: const TextStyle(color: Color(0xFF8A5A00), height: 1.4),
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Hoặc chạm chọn câu trả lời:',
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
                      color: last == choice
                          ? (choice.points >= 10
                              ? const Color(0xFF1E7A5A)
                              : choice.points > 0
                                  ? const Color(0xFFB56B35)
                                  : const Color(0xFFB3261E))
                          : const Color(0xFFD8D2CC),
                      width: last == choice ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        choice.ja,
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
            if (last != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: last.points >= 10
                      ? const Color(0xFFE6F4EA)
                      : last.points > 0
                          ? const Color(0xFFFFF4E0)
                          : const Color(0xFFFCE8E6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${last.points >= 10 ? '🎉' : last.points > 0 ? '🙂' : '💡'} '
                  '${_hintUsedThisStep && last.points > 0 ? 'Đã dùng gợi ý, điểm giảm nhẹ. ' : ''}${last.feedbackVi}',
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
};

class _PhotoImage extends StatelessWidget {
  const _PhotoImage({required this.asset, required this.height});

  final String asset;
  final double height;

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
          width: double.infinity,
          fit: BoxFit.cover,
        );
      },
    );
  }
}

/// Stylized Kagoshima street: sky, Sakurajima, buildings silhouette, road.
class _StreetPainter extends CustomPainter {
  const _StreetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sky = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFBFE3F2), Color(0xFFEAF6FB)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    // Sun
    canvas.drawCircle(
      Offset(size.width * 0.88, size.height * 0.16),
      16,
      Paint()..color = const Color(0xFFFFD66B),
    );

    // Sakurajima volcano
    final volcano = Path()
      ..moveTo(size.width * 0.52, size.height * 0.62)
      ..lineTo(size.width * 0.70, size.height * 0.18)
      ..lineTo(size.width * 0.76, size.height * 0.24)
      ..lineTo(size.width * 0.98, size.height * 0.62)
      ..close();
    canvas.drawPath(volcano, Paint()..color = const Color(0xFF7A8B99));
    canvas.drawCircle(
      Offset(size.width * 0.73, size.height * 0.14),
      9,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // Ground + road
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.62, size.width, size.height * 0.38),
      Paint()..color = const Color(0xFFDDE8D5),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.74, size.width, size.height * 0.20),
      Paint()..color = const Color(0xFF5B6670),
    );
    final dash = Paint()..color = Colors.white;
    for (var x = 6.0; x < size.width; x += 34) {
      canvas.drawRect(
        Rect.fromLTWH(x, size.height * 0.83, 18, 3),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
