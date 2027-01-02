import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lightweight scene-scoped player state. Position is sent with Broadcast;
/// Presence is reserved for join/leave and profile metadata.
class RpgRemotePlayer {
  const RpgRemotePlayer({
    required this.userId,
    required this.displayName,
    required this.sceneId,
    required this.x,
    required this.y,
    this.gender,
    this.avatarUrl,
    this.voiceEnabled = false,
  });

  final String userId;
  final String displayName;
  final String sceneId;
  final double x;
  final double y;
  final String? gender;
  final String? avatarUrl;
  final bool voiceEnabled;

  factory RpgRemotePlayer.fromPayload(Map<String, dynamic> payload) {
    double number(dynamic value) =>
        value is num ? value.toDouble() : double.tryParse('$value') ?? 0;
    return RpgRemotePlayer(
      userId: payload['user_id']?.toString() ?? '',
      displayName: payload['display_name']?.toString().trim().isNotEmpty == true
          ? payload['display_name'].toString()
          : 'Thành viên MINAMI',
      sceneId: payload['scene_id']?.toString() ?? '',
      x: number(payload['x']),
      y: number(payload['y']),
      gender: payload['gender']?.toString(),
      avatarUrl: payload['avatar_url']?.toString(),
      voiceEnabled: payload['voice_enabled'] == true,
    );
  }
}

/// Supabase Realtime Presence + Broadcast for a small, scene-scoped RPG room.
/// WebRTC carries opt-in, proximity-limited audio; Realtime carries signaling only.
class MinamiRpgMultiplayerService extends ChangeNotifier {
  MinamiRpgMultiplayerService({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;

  RealtimeChannel? _channel;
  Completer<void>? _channelReady;
  bool _channelSubscribed = false;
  Object? _channelError;
  String? _sceneId;
  String _displayName = 'Thành viên MINAMI';
  String? _gender;
  String? _avatarUrl;
  double _localX = 0;
  double _localY = 0;
  bool _voiceEnabled = false;
  bool _voiceMuted = false;
  MediaStream? _localAudioStream;
  final Map<String, RTCPeerConnection> _voicePeers = {};
  final Map<String, List<RTCIceCandidate>> _pendingIce = {};
  final Map<String, RpgRemotePlayer> _players = {};
  String? _latestGreeting;
  String? get latestGreeting => _latestGreeting;

  List<RpgRemotePlayer> get players => List.unmodifiable(_players.values);
  String? get sceneId => _sceneId;
  bool get connected => _channel != null;
  bool get voiceEnabled => _voiceEnabled;
  bool get voiceMuted => _voiceMuted;
  int get voicePeerCount => _voicePeers.length;

  Future<void> joinScene({
    required String sceneId,
    required String displayName,
    String? gender,
    String? avatarUrl,
    required double x,
    required double y,
  }) async {
    if (_sceneId == sceneId && _channel != null) {
      _displayName = displayName;
      _gender = gender;
      _avatarUrl = avatarUrl;
      return;
    }
    await leaveScene();
    _sceneId = sceneId;
    _displayName = displayName;
    _gender = gender;
    _avatarUrl = avatarUrl;
    _localX = x;
    _localY = y;

    final ready = Completer<void>();
    _channelReady = ready;
    _channelSubscribed = false;
    _channelError = null;
    final channel = client.channel(
      'minami-rpg:$sceneId',
      opts: RealtimeChannelConfig(key: user.id, private: true),
    );
    _channel = channel;

    channel
        .onPresenceSync((_) => _readPresence())
        .onBroadcast(
          event: 'voice_signal',
          callback: (payload) => unawaited(_handleVoiceSignal(payload)),
        )
        .onBroadcast(
          event: 'player_greet',
          callback: (payload) {
            final raw = payload['payload'];
            final data = raw is Map
                ? Map<String, dynamic>.from(raw)
                : Map<String, dynamic>.from(payload);
            if (data['to_user_id']?.toString() != user.id) return;
            _latestGreeting = data['from_name']?.toString() ?? 'Một người chơi';
            notifyListeners();
          },
        )
        .onBroadcast(
          event: 'player_move',
          callback: (payload) {
            final raw = payload['payload'];
            final data = raw is Map
                ? Map<String, dynamic>.from(raw)
                : Map<String, dynamic>.from(payload);
            final player = RpgRemotePlayer.fromPayload(data);
            if (player.userId.isEmpty || player.userId == user.id) return;
            _players[player.userId] = player;
            notifyListeners();
            unawaited(_syncVoicePeers());
          },
        )
        .subscribe((status, error) async {
      if (status != RealtimeSubscribeStatus.subscribed) {
        _channelSubscribed = false;
        _channelError = error ?? status;
        if (!ready.isCompleted) ready.complete();
        return;
      }
      _channelSubscribed = true;
      await channel.track({
        'user_id': user.id,
        'display_name': _displayName,
        'gender': _gender,
        'avatar_url': _avatarUrl,
        'voice_enabled': _voiceEnabled,
        'scene_id': sceneId,
        'x': x,
        'y': y,
      });
      _readPresence();
      if (!ready.isCompleted) ready.complete();
    });
  }

  Future<void> _waitForChannel() async {
    if (_channelSubscribed) return;
    final ready = _channelReady;
    if (ready == null) throw StateError('RPG scene channel is not connected');
    await ready.future.timeout(const Duration(seconds: 8));
    if (!_channelSubscribed) {
      throw StateError('RPG scene channel unavailable: $_channelError');
    }
  }

  void _readPresence() {
    final channel = _channel;
    if (channel == null) return;
    final next = <String, RpgRemotePlayer>{};
    void addPresence(dynamic presence) {
      final dynamic raw = presence is Map ? presence : presence.payload;
      if (raw is! Map) return;
      final payload = Map<String, dynamic>.from(raw);
      final id = payload['user_id']?.toString() ?? '';
      if (id.isEmpty || id == user.id) return;
      next[id] = RpgRemotePlayer.fromPayload(payload);
    }

    final dynamic state = channel.presenceState();
    if (state is Map) {
      for (final entry in state.entries) {
        final dynamic presences = entry.value;
        if (presences is Iterable) {
          for (final dynamic presence in presences) {
            addPresence(presence);
          }
        }
      }
    } else if (state is Iterable) {
      // Newer Supabase SDKs return List<SinglePresenceState>.
      for (final dynamic clientState in state) {
        final dynamic presences = clientState.presences;
        if (presences is Iterable) {
          for (final dynamic presence in presences) {
            addPresence(presence);
          }
        }
      }
    }
    _players
      ..clear()
      ..addAll(next);
    notifyListeners();
    unawaited(_syncVoicePeers());
  }

  Future<void> sendGreeting({
    required String toUserId,
  }) async {
    final channel = _channel;
    if (channel == null) return;
    try {
      await channel.sendBroadcastMessage(
        event: 'player_greet',
        payload: {
          'to_user_id': toUserId,
          'from_user_id': user.id,
          'from_name': _displayName,
        },
      );
    } catch (_) {}
  }

  Future<void> sendPosition({
    required double x,
    required double y,
  }) async {
    final channel = _channel;
    final sceneId = _sceneId;
    if (channel == null || sceneId == null) return;
    _localX = x;
    _localY = y;
    try {
      await channel.sendBroadcastMessage(
        event: 'player_move',
        payload: {
          'user_id': user.id,
          'display_name': _displayName,
          'gender': _gender,
          'avatar_url': _avatarUrl,
          'scene_id': sceneId,
          'x': x,
          'y': y,
        },
      );
    } catch (_) {
      // A transient Realtime failure must never interrupt local gameplay.
    }
    unawaited(_syncVoicePeers());
  }

  Future<void> enableVoice() async {
    if (_voiceEnabled) return;
    await _waitForChannel();
    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });
    try {
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        await Helper.setSpeakerphoneOn(true);
      }
      _localAudioStream = stream;
      _voiceEnabled = true;
      _voiceMuted = false;
      for (final track in stream.getAudioTracks()) {
        track.enabled = true;
      }
      try {
        await _channel?.track({
          'user_id': user.id,
          'display_name': _displayName,
          'gender': _gender,
          'avatar_url': _avatarUrl,
          'voice_enabled': true,
          'scene_id': _sceneId,
          'x': _localX,
          'y': _localY,
        });
      } catch (_) {
        // Local gameplay and mic state remain usable if Presence briefly drops.
      }
      notifyListeners();
      await _syncVoicePeers();
    } catch (_) {
      _voiceEnabled = false;
      _voiceMuted = false;
      _localAudioStream = null;
      for (final track in stream.getTracks()) {
        try {
          track.enabled = false;
          await track.stop();
        } catch (_) {}
      }
      try {
        await stream.dispose();
      } catch (_) {}
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        try {
          await Helper.setSpeakerphoneOn(false);
        } catch (_) {}
      }
      notifyListeners();
      rethrow;
    }
  }

  Future<void> muteVoice(bool muted) async {
    _voiceMuted = muted;
    for (final track in _localAudioStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      track.enabled = !muted;
    }
    notifyListeners();
  }

  Future<void> leaveVoice() async {
    _voiceEnabled = false;
    _voiceMuted = false;
    final stream = _localAudioStream;
    _localAudioStream = null;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        try {
          await track.stop();
        } catch (_) {}
      }
      try {
        await stream.dispose();
      } catch (_) {}
    }
    final peers = _voicePeers.values.toList();
    _voicePeers.clear();
    _pendingIce.clear();
    for (final peer in peers) {
      try {
        await peer.close();
        await peer.dispose();
      } catch (_) {}
    }
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        await Helper.setSpeakerphoneOn(false);
      } catch (_) {}
    }
    final channel = _channel;
    if (channel != null) {
      try {
        await channel.track({
          'user_id': user.id,
          'display_name': _displayName,
          'gender': _gender,
          'avatar_url': _avatarUrl,
          'voice_enabled': false,
          'scene_id': _sceneId,
          'x': _localX,
          'y': _localY,
        });
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _syncVoicePeers() async {
    if (!_voiceEnabled || _channel == null) return;
    final nearby = <String>{};
    for (final player in _players.values) {
      final dx = player.x - _localX;
      final dy = player.y - _localY;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (player.voiceEnabled && distance <= 180 && nearby.length < 4) {
        nearby.add(player.userId);
        if (!_voicePeers.containsKey(player.userId) &&
            user.id.compareTo(player.userId) < 0) {
          try {
            await _createVoicePeer(player.userId, makeOffer: true);
          } catch (_) {
            final failedPeer = _voicePeers.remove(player.userId);
            try {
              await failedPeer?.close();
              await failedPeer?.dispose();
            } catch (_) {}
          }
        }
      }
    }
    final stale = _voicePeers.keys.where((id) => !nearby.contains(id)).toList();
    for (final id in stale) {
      final peer = _voicePeers.remove(id);
      _pendingIce.remove(id);
      try {
        await peer?.close();
        await peer?.dispose();
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<RTCPeerConnection> _createVoicePeer(
    String peerId, {
    required bool makeOffer,
  }) async {
    final existing = _voicePeers[peerId];
    if (existing != null) return existing;
    final peer = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan',
    });
    _voicePeers[peerId] = peer;
    final stream = _localAudioStream;
    if (stream != null) {
      for (final track in stream.getAudioTracks()) {
        await peer.addTrack(track, stream);
      }
    }
    peer.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      unawaited(_sendVoiceSignal(peerId, {
        'kind': 'candidate',
        'candidate': candidate.candidate,
        'sdp_mid': candidate.sdpMid,
        'sdp_mline_index': candidate.sdpMLineIndex,
      }));
    };
    peer.onConnectionState = (_) => notifyListeners();
    if (makeOffer) {
      final offer = await peer.createOffer();
      await peer.setLocalDescription(offer);
      await _sendVoiceSignal(peerId, {
        'kind': 'offer',
        'sdp': offer.sdp,
        'sdp_type': offer.type,
      });
    }
    return peer;
  }

  Future<void> _sendVoiceSignal(
    String peerId,
    Map<String, dynamic> signal,
  ) async {
    try {
      await _channel?.sendBroadcastMessage(
        event: 'voice_signal',
        payload: {
          'from_user_id': user.id,
          'to_user_id': peerId,
          ...signal,
        },
      );
    } catch (_) {}
  }

  Future<void> _handleVoiceSignal(Map<String, dynamic> envelope) async {
    final raw = envelope['payload'];
    final data = raw is Map
        ? Map<String, dynamic>.from(raw)
        : Map<String, dynamic>.from(envelope);
    if (data['to_user_id']?.toString() != user.id || !_voiceEnabled) return;
    final peerId = data['from_user_id']?.toString() ?? '';
    if (peerId.isEmpty) return;
    final kind = data['kind']?.toString();
    try {
      if (kind == 'offer') {
        final peer = await _createVoicePeer(peerId, makeOffer: false);
        await peer.setRemoteDescription(RTCSessionDescription(
          data['sdp']?.toString(),
          data['sdp_type']?.toString() ?? 'offer',
        ));
        for (final candidate in _pendingIce.remove(peerId) ?? <RTCIceCandidate>[]) {
          await peer.addCandidate(candidate);
        }
        final answer = await peer.createAnswer();
        await peer.setLocalDescription(answer);
        await _sendVoiceSignal(peerId, {
          'kind': 'answer',
          'sdp': answer.sdp,
          'sdp_type': answer.type,
        });
      } else if (kind == 'answer') {
        final peer = _voicePeers[peerId];
        if (peer == null) return;
        await peer.setRemoteDescription(RTCSessionDescription(
          data['sdp']?.toString(),
          data['sdp_type']?.toString() ?? 'answer',
        ));
        for (final candidate in _pendingIce.remove(peerId) ?? <RTCIceCandidate>[]) {
          await peer.addCandidate(candidate);
        }
      } else if (kind == 'candidate') {
        final candidate = RTCIceCandidate(
          data['candidate']?.toString(),
          data['sdp_mid']?.toString(),
          data['sdp_mline_index'] is num
              ? (data['sdp_mline_index'] as num).toInt()
              : null,
        );
        final peer = _voicePeers[peerId];
        if (peer == null || await peer.getRemoteDescription() == null) {
          (_pendingIce[peerId] ??= []).add(candidate);
        } else {
          await peer.addCandidate(candidate);
        }
      }
    } catch (_) {
      // Voice negotiation errors must not interrupt the game or movement.
    }
  }

  Future<void> leaveScene() async {
    await leaveVoice();
    final channel = _channel;
    _channel = null;
    _channelSubscribed = false;
    final pendingReady = _channelReady;
    if (pendingReady != null && !pendingReady.isCompleted) {
      pendingReady.complete();
    }
    _channelReady = null;
    _channelError = null;
    _sceneId = null;
    _players.clear();
    notifyListeners();
    if (channel != null) {
      try {
        await channel.untrack();
      } catch (_) {}
      try {
        await client.removeChannel(channel);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    final channel = _channel;
    final stream = _localAudioStream;
    final peers = _voicePeers.values.toList();
    _channel = null;
    _channelReady = null;
    _channelSubscribed = false;
    _sceneId = null;
    _localAudioStream = null;
    _voiceEnabled = false;
    _voicePeers.clear();
    _pendingIce.clear();

    Future<void> cleanup() async {
      if (stream != null) {
        for (final track in stream.getTracks()) {
          try {
            await track.stop();
          } catch (_) {}
        }
        try {
          await stream.dispose();
        } catch (_) {}
      }
      for (final peer in peers) {
        try {
          await peer.close();
          await peer.dispose();
        } catch (_) {}
      }
      if (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        try {
          await Helper.setSpeakerphoneOn(false);
        } catch (_) {}
      }
      if (channel != null) {
        try {
          await channel.untrack();
          await client.removeChannel(channel);
        } catch (_) {}
      }
    }

    unawaited(cleanup());
    super.dispose();
  }
}
