import 'dart:async';

import 'package:flutter/foundation.dart';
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
  });

  final String userId;
  final String displayName;
  final String sceneId;
  final double x;
  final double y;
  final String? gender;
  final String? avatarUrl;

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
    );
  }
}

/// Supabase Realtime Presence + Broadcast for a small, scene-scoped RPG room.
/// It deliberately does not carry voice media; WebRTC is a separate layer.
class MinamiRpgMultiplayerService extends ChangeNotifier {
  MinamiRpgMultiplayerService({
    required this.client,
    required this.user,
  });

  final SupabaseClient client;
  final User user;

  RealtimeChannel? _channel;
  String? _sceneId;
  String _displayName = 'Thành viên MINAMI';
  String? _gender;
  String? _avatarUrl;
  final Map<String, RpgRemotePlayer> _players = {};
  String? _latestGreeting;
  String? get latestGreeting => _latestGreeting;

  List<RpgRemotePlayer> get players => List.unmodifiable(_players.values);
  String? get sceneId => _sceneId;
  bool get connected => _channel != null;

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

    final channel = client.channel(
      'minami-rpg:$sceneId',
      opts: RealtimeChannelConfig(key: user.id, private: true),
    );
    _channel = channel;

    channel
        .onPresenceSync((_) => _readPresence())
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
          },
        )
        .subscribe((status, error) async {
      if (status != RealtimeSubscribeStatus.subscribed) return;
      await channel.track({
        'user_id': user.id,
        'display_name': _displayName,
        'gender': _gender,
        'avatar_url': _avatarUrl,
        'scene_id': sceneId,
        'x': x,
        'y': y,
      });
      _readPresence();
    });
  }

  void _readPresence() {
    final channel = _channel;
    if (channel == null) return;
    final next = <String, RpgRemotePlayer>{};
    final dynamic state = channel.presenceState();
    if (state is Map) {
      for (final entry in state.entries) {
        final dynamic presences = entry.value;
        if (presences is! Iterable) continue;
        for (final dynamic presence in presences) {
          final dynamic raw = presence is Map ? presence : presence.payload;
          if (raw is! Map) continue;
          final payload = Map<String, dynamic>.from(raw);
          final id = payload['user_id']?.toString() ?? '';
          if (id.isEmpty || id == user.id) continue;
          next[id] = RpgRemotePlayer.fromPayload(payload);
        }
      }
    }
    _players
      ..clear()
      ..addAll(next);
    notifyListeners();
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
  }

  Future<void> leaveScene() async {
    final channel = _channel;
    _channel = null;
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
    unawaited(leaveScene());
    super.dispose();
  }
}
