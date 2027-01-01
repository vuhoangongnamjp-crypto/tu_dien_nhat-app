import 'dart:js_interop';

import 'game_sfx.dart';

@JS('AudioContext')
extension type _AudioContext._(JSObject _) implements JSObject {
  external factory _AudioContext();
  external double get currentTime;
  external JSObject get destination;
  external _Oscillator createOscillator();
  external _Gain createGain();
  external void resume();
}

@JS()
extension type _Oscillator._(JSObject _) implements JSObject {
  external set type(String value);
  external _AudioParam get frequency;
  external void connect(JSObject destination);
  external void start(double when);
  external void stop(double when);
}

@JS()
extension type _Gain._(JSObject _) implements JSObject {
  external _AudioParam get gain;
  external void connect(JSObject destination);
}

@JS()
extension type _AudioParam._(JSObject _) implements JSObject {
  external set value(double v);
  external void setValueAtTime(double v, double t);
  external void exponentialRampToValueAtTime(double v, double t);
}

_AudioContext? _ctx;

/// Synthesize the notes with oscillators. The context is created lazily
/// inside a user-gesture call chain (door walk / tap answer) so browser
/// autoplay policies allow it; any failure stays silent.
void playSfxNotes(List<SfxNote> notes) {
  try {
    final ctx = _ctx ??= _AudioContext();
    ctx.resume();
    final now = ctx.currentTime;
    for (final note in notes) {
      final osc = ctx.createOscillator()..type = 'sine';
      osc.frequency.value = note.freq;
      final gain = ctx.createGain();
      final t0 = now + note.start;
      gain.gain.setValueAtTime(note.gain, t0);
      gain.gain.exponentialRampToValueAtTime(0.0001, t0 + note.dur);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(t0);
      osc.stop(t0 + note.dur + 0.02);
    }
  } catch (_) {
    // Audio is a nice-to-have; never break the game for it.
  }
}
