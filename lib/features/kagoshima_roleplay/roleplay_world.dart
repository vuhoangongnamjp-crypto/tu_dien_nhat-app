/// Walkable world logic for the Kagoshima roleplay game.
///
/// Pure Dart: player movement, collision, doors between the street and
/// building interiors, and NPC proximity. The screen renders this state
/// and feeds it joystick / keyboard / tap-to-move input each frame.
library;

import 'dart:math' as math;

class Vec {
  const Vec(this.x, this.y);
  final double x;
  final double y;

  Vec operator +(Vec o) => Vec(x + o.x, y + o.y);
  Vec operator -(Vec o) => Vec(x - o.x, y - o.y);
  Vec scale(double s) => Vec(x * s, y * s);
  double get length => math.sqrt(x * x + y * y);
  Vec get normalized {
    final l = length;
    return l == 0 ? const Vec(0, 0) : Vec(x / l, y / l);
  }

  double distanceTo(Vec o) => (this - o).length;
}

/// Shapes raw joystick deflection (-1..1) for thumb control: a 12%
/// deadzone kills drift/tremor, the remaining travel is rescaled and
/// eased (magnitude^1.35) so small pushes walk slowly and full push
/// still reaches full speed. Direction is preserved exactly.
Vec shapeJoystickInput(Vec raw) {
  final len = raw.length;
  if (len < 0.12) return const Vec(0, 0);
  final clamped = len.clamp(0.0, 1.0);
  final rescaled = (clamped - 0.12) / 0.88;
  final eased = math.pow(rescaled, 1.35).toDouble();
  return raw.normalized.scale(eased);
}

class WorldRect {
  const WorldRect(this.left, this.top, this.width, this.height);
  final double left;
  final double top;
  final double width;
  final double height;
  double get right => left + width;
  double get bottom => top + height;
  Vec get center => Vec(left + width / 2, top + height / 2);

  bool contains(Vec p, {double margin = 0}) =>
      p.x >= left - margin &&
      p.x <= right + margin &&
      p.y >= top - margin &&
      p.y <= bottom + margin;

  /// Circle-vs-rect overlap for the player body.
  bool overlapsCircle(Vec center, double radius) {
    final cx = center.x.clamp(left, right);
    final cy = center.y.clamp(top, bottom);
    final dx = center.x - cx;
    final dy = center.y - cy;
    return dx * dx + dy * dy < radius * radius;
  }
}

class Door {
  const Door({
    required this.zone,
    required this.toSceneId,
    required this.spawn,
    required this.labelVi,
  });

  /// Walk into this zone to travel.
  final WorldRect zone;
  final String toSceneId;

  /// Where the player appears in the destination scene.
  final Vec spawn;
  final String labelVi;
}

class SceneNpc {
  const SceneNpc({required this.characterId, required this.position});
  final String characterId;
  final Vec position;
}

class WorldScene {
  const WorldScene({
    required this.id,
    required this.nameVi,
    required this.width,
    required this.height,
    required this.obstacles,
    required this.doors,
    required this.npcs,
    this.isInterior = false,
  });

  final String id;
  final String nameVi;
  final double width;
  final double height;
  final List<WorldRect> obstacles;
  final List<Door> doors;
  final List<SceneNpc> npcs;
  final bool isInterior;
}

/// Street buildings: id, rect. Doors sit on the front (bottom) edge.
const Map<String, WorldRect> streetBuildings = {
  'station': WorldRect(60, 120, 240, 210),
  'tenmonkan': WorldRect(400, 90, 230, 240),
  'combini': WorldRect(720, 150, 250, 180),
  'ramen': WorldRect(1060, 110, 220, 220),
  'shiyakusho': WorldRect(1360, 90, 240, 240),
  'postoffice': WorldRect(1680, 110, 230, 220),
  'supermarket': WorldRect(1990, 90, 270, 240),
  'vending': WorldRect(2340, 150, 190, 180),
};

Vec streetDoorSpawn(String locationId) {
  final b = streetBuildings[locationId]!;
  return Vec(b.center.x, b.bottom + 70);
}

/// Dazaifu school buildings along the sakura tree road.
const Map<String, WorldRect> dazaifuBuildings = {
  'dz-gate': WorldRect(60, 120, 240, 210),
  'dz-stairs': WorldRect(400, 90, 230, 240),
  'dz-classroom': WorldRect(720, 150, 250, 180),
  'dz-office': WorldRect(1060, 110, 220, 220),
  'dz-library': WorldRect(1360, 90, 240, 240),
  'dz-tenmangu': WorldRect(1700, 80, 270, 250),
};

Vec dazaifuDoorSpawn(String locationId) {
  final b = dazaifuBuildings[locationId]!;
  return Vec(b.center.x, b.bottom + 70);
}

/// Photo-approach zones inside Dazaifu Tenmangu, west to east along the
/// sandō: torii → red bridge → pond → approach → main hall → temizuya.
/// Centres are world x coordinates; the screen anchors Nam's real video
/// frames to them with layered parallax (photo prototype, not yet a
/// Gaussian-splat reconstruction).
const List<({String id, double centerX, String labelJa, String labelVi})>
    tenmanguZones = [
  (id: 'torii', centerX: 260, labelJa: '鳥居', labelVi: 'Cổng torii'),
  (id: 'bridge', centerX: 600, labelJa: '太鼓橋', labelVi: 'Cầu đỏ'),
  (id: 'pond', centerX: 940, labelJa: '心字池', labelVi: 'Hồ phun nước'),
  (id: 'approach', centerX: 1280, labelJa: '参道', labelVi: 'Đường vào đền'),
  (id: 'hall', centerX: 1620, labelJa: '楼門・本殿', labelVi: 'Chính điện'),
  (id: 'temizuya', centerX: 1960, labelJa: '手水舎', labelVi: 'Chỗ rửa tay'),
];

const double tenmanguSceneWidth = 2220;

WorldScene buildDazaifuStreetScene() {
  return WorldScene(
    id: 'dazaifu-street',
    nameVi: 'Đường hoa anh đào Dazaifu',
    width: 2050,
    height: 760,
    obstacles: dazaifuBuildings.values.toList(),
    doors: [
      for (final entry in dazaifuBuildings.entries)
        Door(
          zone: WorldRect(
            entry.value.center.x - 42,
            entry.value.bottom - 6,
            84,
            52,
          ),
          toSceneId: entry.key,
          // Tenmangu starts at the torii, west end of the approach.
          spawn: entry.key == 'dz-tenmangu'
              ? const Vec(150, 490)
              : const Vec(450, 520),
          labelVi: entry.key == 'dz-tenmangu' ? 'Qua cổng torii' : 'Vào trong',
        ),
    ],
    npcs: const [],
  );
}

WorldScene buildStreetScene() {
  return WorldScene(
    id: 'street',
    nameVi: 'Phố Kagoshima',
    width: 2620,
    height: 760,
    obstacles: streetBuildings.values.toList(),
    doors: [
      for (final entry in streetBuildings.entries)
        Door(
          zone: WorldRect(
            entry.value.center.x - 42,
            entry.value.bottom - 6,
            84,
            52,
          ),
          toSceneId: entry.key,
          spawn: const Vec(450, 520),
          labelVi: 'Vào trong',
        ),
    ],
    npcs: const [],
  );
}

/// Interior layout per location. Combini is the fullest (shelves + counter);
/// others share a themed room with counter/desk obstacles so every
/// building is enterable and walkable.
WorldScene buildInteriorScene(
  String locationId,
  String nameVi, {
  String returnSceneId = 'street',
  Vec? returnSpawn,
}) {
  if (locationId == 'dz-tenmangu') {
    // Wide shrine approach walked west→east; Mei waits by the main hall.
    return WorldScene(
      id: locationId,
      nameVi: nameVi,
      width: tenmanguSceneWidth,
      height: 600,
      isInterior: true,
      obstacles: const [
        WorldRect(180, 300, 46, 90), // torii pillar / lantern 石灯籠
        WorldRect(760, 330, 300, 60), // pond edge 心字池
        WorldRect(1120, 300, 46, 90), // stone lantern
        WorldRect(1460, 250, 320, 60), // main hall steps 本殿
        WorldRect(1810, 330, 200, 55), // omamori counter お守り
        WorldRect(2050, 300, 120, 70), // temizuya basin 手水舎
      ],
      doors: [
        Door(
          zone: const WorldRect(40, 536, 140, 56),
          toSceneId: returnSceneId,
          spawn: returnSpawn ?? dazaifuDoorSpawn(locationId),
          labelVi: 'Ra đường cây',
        ),
      ],
      npcs: const [
        SceneNpc(characterId: 'dz-tenmangu', position: Vec(1620, 380))
      ],
    );
  }
  final obstacles = switch (locationId) {
    'combini' => const [
        WorldRect(90, 150, 300, 46), // shelf row
        WorldRect(90, 270, 300, 46),
        WorldRect(90, 390, 300, 46),
        WorldRect(520, 120, 300, 70), // counter
        WorldRect(700, 300, 120, 46), // drink fridge
      ],
    'ramen' => const [
        WorldRect(180, 130, 540, 64), // counter
        WorldRect(140, 330, 120, 80),
        WorldRect(640, 330, 120, 80),
      ],
    'station' => const [
        WorldRect(120, 210, 660, 40), // ticket gates
        WorldRect(620, 90, 200, 64), // ticket counter
      ],
    'shiyakusho' || 'dz-office' => const [
        WorldRect(200, 150, 500, 64), // service desk
        WorldRect(140, 360, 110, 60),
        WorldRect(650, 360, 110, 60),
      ],
    'dz-classroom' => const [
        WorldRect(180, 110, 540, 56), // blackboard / teacher desk
        WorldRect(140, 300, 130, 70), // student desks
        WorldRect(385, 300, 130, 70),
        WorldRect(630, 300, 130, 70),
        WorldRect(260, 440, 130, 70),
        WorldRect(510, 440, 130, 70),
      ],
    'dz-library' => const [
        WorldRect(90, 150, 300, 46), // bookshelves
        WorldRect(90, 270, 300, 46),
        WorldRect(520, 120, 300, 70), // counter
        WorldRect(600, 330, 160, 80), // canteen table
      ],
    'postoffice' => const [
        WorldRect(200, 150, 500, 64), // parcel counter 荷物窓口
        WorldRect(90, 300, 260, 46), // parcel shelves
        WorldRect(90, 420, 260, 46),
        WorldRect(600, 330, 180, 60), // writing desk 伝票
      ],
    'supermarket' => const [
        WorldRect(80, 140, 320, 44), // vegetable aisle 野菜
        WorldRect(80, 260, 320, 44), // meat aisle 肉
        WorldRect(80, 380, 320, 44), // fish / food aisle 魚
        WorldRect(540, 120, 280, 64), // checkout レジ
        WorldRect(580, 320, 200, 70), // basket stack
      ],
    'vending' => const [
        WorldRect(300, 90, 300, 90), // vending machines 自動販売機
        WorldRect(120, 340, 180, 56), // bench
        WorldRect(600, 340, 180, 56), // bicycle parking
      ],
    'dz-tenmangu' => const [
        WorldRect(250, 80, 400, 70), // main hall 本殿
        WorldRect(120, 220, 50, 90), // stone lantern 石灯籠
        WorldRect(730, 220, 50, 90),
        WorldRect(110, 380, 220, 55), // omamori counter
        WorldRect(570, 380, 220, 55), // umegae mochi stall
      ],
    'dz-gate' || 'dz-stairs' => const [
        WorldRect(110, 180, 200, 60),
        WorldRect(590, 180, 200, 60),
        WorldRect(340, 360, 220, 60),
      ],
    _ => const [
        WorldRect(110, 160, 220, 60),
        WorldRect(570, 160, 220, 60),
        WorldRect(340, 330, 220, 60),
      ],
  };
  final npcPos = switch (locationId) {
    'combini' => const Vec(670, 96),
    'ramen' => const Vec(450, 106),
    'station' => const Vec(720, 66),
    'shiyakusho' || 'dz-office' => const Vec(450, 126),
    'dz-classroom' => const Vec(450, 92),
    'dz-library' => const Vec(670, 96),
    'postoffice' => const Vec(450, 126),
    'supermarket' => const Vec(680, 96),
    'vending' => const Vec(450, 240),
    'dz-tenmangu' => const Vec(450, 190),
    _ => const Vec(450, 120),
  };
  return WorldScene(
    id: locationId,
    nameVi: nameVi,
    width: 900,
    height: 600,
    obstacles: obstacles,
    isInterior: true,
    doors: [
      Door(
        zone: const WorldRect(408, 556, 84, 44),
        toSceneId: returnSceneId,
        spawn: returnSpawn ?? streetDoorSpawn(locationId),
        labelVi: returnSceneId == 'street' ? 'Ra phố' : 'Ra đường cây',
      ),
    ],
    npcs: [SceneNpc(characterId: locationId, position: npcPos)],
  );
}

/// Ambient street life: pedestrians on the sidewalk, a car on the road
/// and a bicycle, all positioned deterministically from elapsed time so
/// the street feels alive and can be unit-tested.
enum AmbientKind { pedestrian, car, bicycle, train, bus, bird }

class AmbientActor {
  const AmbientActor({
    required this.kind,
    required this.position,
    required this.facing,
    required this.phase,
    required this.colorValue,
  });
  final AmbientKind kind;
  final Vec position;
  final int facing;
  final double phase;
  final int colorValue;
}

List<AmbientActor> ambientActorsAt(double seconds, double sceneWidth) {
  double wrap(double v) => ((v % sceneWidth) + sceneWidth) % sceneWidth;
  final actors = <AmbientActor>[];
  const shirts = [0xFF4EA5D9, 0xFFE4572E, 0xFF7FB069, 0xFFF2C14E, 0xFF9B5DE5];
  for (var i = 0; i < 5; i++) {
    final dir = i.isEven ? 1 : -1;
    final speed = 34.0 + i * 7;
    actors.add(
      AmbientActor(
        kind: AmbientKind.pedestrian,
        position: Vec(
          wrap(i * 520 + dir * seconds * speed),
          i.isEven ? 452.0 + (i % 3) * 26 : 505.0,
        ),
        facing: dir,
        phase: seconds * 9 + i * 1.7,
        colorValue: shirts[i],
      ),
    );
  }
  actors.add(
    AmbientActor(
      kind: AmbientKind.car,
      position: Vec(wrap(seconds * 150 + 300), 640),
      facing: 1,
      phase: seconds,
      colorValue: 0xFFD64545,
    ),
  );
  actors.add(
    AmbientActor(
      kind: AmbientKind.car,
      position: Vec(wrap(sceneWidth - seconds * 120), 585),
      facing: -1,
      phase: seconds,
      colorValue: 0xFF3D7EA6,
    ),
  );
  actors.add(
    AmbientActor(
      kind: AmbientKind.bicycle,
      position: Vec(wrap(seconds * 78 + 900), 535),
      facing: 1,
      phase: seconds * 12,
      colorValue: 0xFF2E7D6B,
    ),
  );
  // A local train glides past the station rails, a city bus shares the
  // road with cars, and birds cross the sky — the town keeps moving
  // even while the player stands still.
  actors.add(
    AmbientActor(
      kind: AmbientKind.train,
      position: Vec(wrap(seconds * 210 + 1200), 528),
      facing: 1,
      phase: seconds,
      colorValue: 0xFF2E7D6B,
    ),
  );
  actors.add(
    AmbientActor(
      kind: AmbientKind.bus,
      position: Vec(wrap(sceneWidth - seconds * 92 + 500), 648),
      facing: -1,
      phase: seconds,
      colorValue: 0xFFF2C14E,
    ),
  );
  for (var i = 0; i < 3; i++) {
    actors.add(
      AmbientActor(
        kind: AmbientKind.bird,
        position: Vec(
          wrap(seconds * (46 + i * 9) + i * 640),
          74.0 + i * 34 + math.sin(seconds * 1.6 + i * 2.1) * 9,
        ),
        facing: 1,
        phase: seconds * 10 + i * 1.9,
        colorValue: 0xFF37424D,
      ),
    );
  }
  return actors;
}

/// What an NPC is doing right now. NPCs idle with breathing and head
/// turns, stroll a few steps, wave when the player is near, and bow
/// while talking — deterministic from time so it can be unit-tested.
enum NpcGesture { idle, stroll, wave, bow }

class NpcAnimation {
  const NpcAnimation({
    required this.gesture,
    required this.headTurn,
    required this.bob,
    required this.armRaise,
    required this.bowDepth,
    required this.offsetX,
    required this.walkPhase,
  });

  final NpcGesture gesture;

  /// -1 looking left … 1 looking right.
  final double headTurn;

  /// Vertical breathing/idle bob in world units.
  final double bob;

  /// 0 arm down … 1 arm fully raised (wave).
  final double armRaise;

  /// 0 upright … 1 deep bow.
  final double bowDepth;

  /// Small stroll offset from the NPC's home position.
  final double offsetX;
  final double walkPhase;
}

NpcAnimation npcAnimationAt(
  double seconds, {
  double seed = 0,
  bool playerNear = false,
  bool talking = false,
}) {
  final t = seconds + seed * 3.7;
  if (talking) {
    // Bow at the start of the conversation, then nod while listening.
    final bowCycle = (t % 6) / 6;
    final bow = bowCycle < 0.18
        ? math.sin(bowCycle / 0.18 * math.pi)
        : 0.12 + 0.08 * math.sin(t * 2.2);
    return NpcAnimation(
      gesture: NpcGesture.bow,
      headTurn: 0.25 * math.sin(t * 0.9),
      bob: math.sin(t * 2.2) * 0.8,
      armRaise: 0,
      bowDepth: bow.clamp(0.0, 1.0),
      offsetX: 0,
      walkPhase: 0,
    );
  }
  if (playerNear) {
    return NpcAnimation(
      gesture: NpcGesture.wave,
      headTurn: 0.35 * math.sin(t * 1.4),
      bob: math.sin(t * 3.1) * 1.1,
      armRaise: 0.75 + 0.25 * math.sin(t * 7),
      bowDepth: 0.08 + 0.05 * math.sin(t * 1.8),
      offsetX: 0,
      walkPhase: 0,
    );
  }
  // Free time: stroll a short beat, then stand and look around.
  final cycle = t % 14;
  if (cycle < 5) {
    final dir = (t ~/ 14).isEven ? 1 : -1;
    final progress = cycle / 5;
    return NpcAnimation(
      gesture: NpcGesture.stroll,
      headTurn: dir * 0.55,
      bob: math.sin(t * 9) * 1.2,
      armRaise: 0,
      bowDepth: 0,
      offsetX: dir * math.sin(progress * math.pi) * 26,
      walkPhase: t * 9,
    );
  }
  return NpcAnimation(
    gesture: NpcGesture.idle,
    headTurn: math.sin(t * 0.55) * 0.8,
    bob: math.sin(t * 1.9) * 0.9,
    armRaise: 0,
    bowDepth: 0.03 + 0.02 * math.sin(t * 1.3),
    offsetX: 0,
    walkPhase: 0,
  );
}

/// Head-turn amount (-1..1) for looking from [from] toward [to].
double headTurnToward(Vec from, Vec to) {
  final dx = to.x - from.x;
  if (dx.abs() < 6) return 0;
  return (dx / 140).clamp(-1.0, 1.0);
}

/// Sun shadow for a character/prop at [y]: shadows stretch away from a
/// low afternoon sun and soften with depth. Returns (offsetX, length,
/// alpha) in world units.
({double offsetX, double length, double alpha}) sunShadow(
  double y,
  double sceneHeight, {
  double seconds = 0,
}) {
  final depth = sceneHeight <= 0 ? 0.5 : (y / sceneHeight).clamp(0.0, 1.0);
  // The sun drifts very slowly so shadows feel alive, not static decals.
  final drift = math.sin(seconds * 0.05) * 3;
  return (
    offsetX: 14 + depth * 16 + drift,
    length: 34 + depth * 30,
    alpha: 0.34 - depth * 0.08,
  );
}

/// Lighting/color tone zone for the 4 Dazaifu route scenes, from the
/// player's position: campus (fresh sakura morning), torii (warm
/// vermilion dawn), bridge (cool pond teal), hall (golden solemn).
/// Returns 'campus' | 'torii' | 'bridge' | 'hall' | 'none'.
String dazaifuSceneTone(String sceneId, double playerX) {
  if (sceneId == 'dz-tenmangu') {
    if (playerX < 430) return 'torii';
    if (playerX < 1280) return 'bridge';
    return 'hall';
  }
  if (sceneId == 'dazaifu-street') {
    return playerX < 1500 ? 'campus' : 'torii';
  }
  if (sceneId.startsWith('dz-')) return 'campus';
  return 'none';
}

class PlayerState {
  PlayerState({required this.sceneId, required this.position});

  String sceneId;
  Vec position;

  /// -1 facing left, 1 facing right.
  int facing = 1;
  bool moving = false;

  /// Walk-cycle phase in radians; advances while moving.
  double walkPhase = 0;

  /// Smoothed velocity (world units/sec): input is eased toward the
  /// target so starting/stopping/turning feels stable, not jerky.
  Vec velocity = const Vec(0, 0);

  static const double radius = 16;
  static const double speed = 230; // world units / second
}

class WorldEngine {
  WorldEngine({required this.scenes})
      : player = PlayerState(
          sceneId: 'street',
          position: streetDoorSpawn('tenmonkan'),
        );

  final Map<String, WorldScene> scenes;
  final PlayerState player;

  /// Tap-to-move destination in current scene, if any.
  Vec? moveTarget;

  WorldScene get scene => scenes[player.sceneId]!;

  /// Advance one frame. [input] is joystick/keyboard direction (-1..1).
  /// Returns a door the player just walked through, if any.
  Door? update(double dtSeconds, Vec input) {
    var dir = input;
    if (dir.length < 0.08 && moveTarget != null) {
      final to = moveTarget! - player.position;
      if (to.length < 8) {
        moveTarget = null;
      } else {
        dir = to.normalized;
      }
    } else if (dir.length >= 0.08) {
      moveTarget = null;
    }
    if (dir.length > 1) dir = dir.normalized;

    // Ease velocity toward the input direction (stable movement before
    // outfits/animation polish): quick to respond, no instant snaps.
    final target = dir.scale(PlayerState.speed);
    final blend = (dtSeconds * 9).clamp(0.0, 1.0);
    player.velocity = Vec(
      player.velocity.x + (target.x - player.velocity.x) * blend,
      player.velocity.y + (target.y - player.velocity.y) * blend,
    );
    player.moving = player.velocity.length > 14;
    if (!player.moving) {
      player.velocity = const Vec(0, 0);
      return null;
    }
    if (player.velocity.x.abs() > 12) {
      player.facing = player.velocity.x > 0 ? 1 : -1;
    }
    player.walkPhase +=
        dtSeconds * 11 * (player.velocity.length / PlayerState.speed);

    final step = player.velocity.scale(dtSeconds);
    // Axis-separated movement gives wall sliding.
    _tryMove(Vec(step.x, 0));
    _tryMove(Vec(0, step.y));

    for (final door in scene.doors) {
      if (door.zone.contains(player.position)) {
        player.sceneId = door.toSceneId;
        player.position = door.spawn;
        moveTarget = null;
        return door;
      }
    }
    return null;
  }

  void _tryMove(Vec delta) {
    if (delta.x == 0 && delta.y == 0) return;
    final next = player.position + delta;
    final r = PlayerState.radius;
    if (next.x < r + 6 ||
        next.x > scene.width - r - 6 ||
        next.y < r + 40 ||
        next.y > scene.height - r - 6) {
      return;
    }
    for (final obstacle in scene.obstacles) {
      if (obstacle.overlapsCircle(next, r)) return;
    }
    player.position = next;
  }

  /// Door within action-button distance, if any.
  Door? nearbyDoor({double range = 110}) {
    for (final door in scene.doors) {
      if (door.zone.center.distanceTo(player.position) <= range) return door;
    }
    return null;
  }

  /// NPC within talking distance, if any.
  SceneNpc? nearbyNpc({double range = 120}) {
    for (final npc in scene.npcs) {
      if (npc.position.distanceTo(player.position) <= range) return npc;
    }
    return null;
  }

  void teleport(String sceneId, Vec position) {
    player.sceneId = sceneId;
    player.position = position;
    moveTarget = null;
  }
}

/// Camera offset keeping the player centred, clamped to scene bounds.
/// Returns top-left of the visible world window.
Vec cameraOffset({
  required Vec player,
  required double sceneWidth,
  required double sceneHeight,
  required double viewWidth,
  required double viewHeight,
}) {
  double clampAxis(double playerPos, double scene, double view) {
    if (scene <= view) return (scene - view) / 2;
    return (playerPos - view / 2).clamp(0, scene - view);
  }

  return Vec(
    clampAxis(player.x, sceneWidth, viewWidth),
    clampAxis(player.y, sceneHeight, viewHeight),
  );
}

/// Third-person camera: player anchored lower-centre (behind/above feel),
/// so more of the street ahead is visible like the reference screenshot.
Vec thirdPersonCameraOffset({
  required Vec player,
  required double sceneWidth,
  required double sceneHeight,
  required double viewWidth,
  required double viewHeight,
  double anchorX = 0.5,
  double anchorY = 0.68,
}) {
  double clampAxis(double pos, double scene, double view, double anchor) {
    if (scene <= view) return (scene - view) / 2;
    return (pos - view * anchor).clamp(0, scene - view);
  }

  return Vec(
    clampAxis(player.x, sceneWidth, viewWidth, anchorX),
    clampAxis(player.y, sceneHeight, viewHeight, anchorY),
  );
}

/// Depth scale: characters lower in the scene (closer to camera) are bigger.
double depthScale(double y, double sceneHeight) {
  if (sceneHeight <= 0) return 1;
  final t = (y / sceneHeight).clamp(0.0, 1.0);
  return 0.72 + 0.5 * t;
}

/// Project a world point into minimap coordinates (0..width, 0..height).
Vec minimapPoint(
  Vec p,
  double sceneWidth,
  double sceneHeight,
  double width,
  double height,
) {
  return Vec(
    (p.x / sceneWidth).clamp(0.0, 1.0) * width,
    (p.y / sceneHeight).clamp(0.0, 1.0) * height,
  );
}
