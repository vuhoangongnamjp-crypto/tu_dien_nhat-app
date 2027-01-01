/// Tiny synthesized game sound effects (no audio assets, no licensing
/// worries): combini door chime, barcode beep and score ting are played
/// with WebAudio oscillators on web and are silent elsewhere.
library;

import 'game_sfx_stub.dart' if (dart.library.js_interop) 'game_sfx_web.dart'
    as platform;

enum GameSfx {
  /// Two-tone Japanese combini door chime (ting-tong).
  doorChime,

  /// Short high beep when the register scans an item.
  barcodeBeep,

  /// Bright arpeggio when points are earned.
  scoreTing,

  /// Gentle low buzz for a wrong reply (never harsh).
  gentleBuzz,

  /// Soft companion chime (smile + nod), no scoring sting.
  softChime,
}

/// One synthesized note: frequency, start offset and duration (seconds).
typedef SfxNote = ({double freq, double start, double dur, double gain});

/// Note recipes, pure data so they can be unit-tested off-web.
List<SfxNote> sfxNotes(GameSfx sfx) => switch (sfx) {
      // E5 -> C5, the classic shop-door two-tone.
      GameSfx.doorChime => const [
          (freq: 1318.5, start: 0, dur: 0.28, gain: 0.16),
          (freq: 1046.5, start: 0.22, dur: 0.42, gain: 0.16),
        ],
      GameSfx.barcodeBeep => const [
          (freq: 2093, start: 0, dur: 0.09, gain: 0.12),
          (freq: 2093, start: 0.14, dur: 0.09, gain: 0.12),
        ],
      GameSfx.scoreTing => const [
          (freq: 1568, start: 0, dur: 0.16, gain: 0.14),
          (freq: 2093, start: 0.1, dur: 0.22, gain: 0.14),
          (freq: 2637, start: 0.2, dur: 0.34, gain: 0.12),
        ],
      GameSfx.gentleBuzz => const [
          (freq: 220, start: 0, dur: 0.22, gain: 0.07)
        ],
      GameSfx.softChime => const [
          (freq: 1318.5, start: 0, dur: 0.3, gain: 0.08),
          (freq: 1760, start: 0.12, dur: 0.4, gain: 0.06),
        ],
    };

/// Play [sfx]; safe to call anywhere (no-op off web / before user
/// gesture unlocks audio, and never throws).
void playGameSfx(GameSfx sfx, {double volume = 0.45}) {
  final v = volume.clamp(0.0, 1.0);
  if (v <= 0) return;
  platform.playSfxNotes([
    for (final n in sfxNotes(sfx))
      (freq: n.freq, start: n.start, dur: n.dur, gain: n.gain * v / 0.45),
  ]);
}
