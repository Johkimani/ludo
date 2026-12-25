import 'dart:js_interop';

import 'package:ludo_game/models/token.dart';
import 'package:ludo_game/utils/local_prefs.dart';
import 'package:web/web.dart' as web;

/// Synthesizes snappy, zero-download sound effects using the browser Web Audio
/// API. Safe to call repeatedly; silently no-ops if audio is blocked or muted.
class SoundFx {
  static const String _mutePrefKey = 'ludo_sound_muted';
  static bool _initialized = false;
  static bool _muted = false;
  static web.AudioContext? _ctx;

  static bool get isMuted {
    if (!_initialized) init();
    return _muted;
  }

  static void init() {
    if (_initialized) return;
    _initialized = true;
    _muted = LocalPrefs.getString(_mutePrefKey) == 'true';
  }

  static void toggleMute() {
    setMuted(!isMuted);
  }

  static void setMuted(bool muted) {
    _initialized = true;
    _muted = muted;
    LocalPrefs.setString(_mutePrefKey, muted ? 'true' : 'false');
  }

  static web.AudioContext? _ensureContext() {
    if (isMuted) return null;
    try {
      _ctx ??= web.AudioContext();
      if (_ctx!.state == 'suspended') {
        _ctx!.resume();
      }
      return _ctx;
    } catch (_) {
      return null;
    }
  }

  static void _tone(
    web.AudioContext ctx, {
    required String type,
    required double freqStart,
    double? freqEnd,
    required double startOffset,
    required double duration,
    double volume = 0.14,
  }) {
    final double t0 = ctx.currentTime + startOffset;
    final double t1 = t0 + duration;

    final web.OscillatorNode osc = ctx.createOscillator();
    final web.GainNode gain = ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freqStart, t0);
    if (freqEnd != null) {
      osc.frequency.exponentialRampToValueAtTime(
        freqEnd.clamp(25.0, 8000.0),
        t1,
      );
    }

    gain.gain.setValueAtTime(0.0001, t0);
    gain.gain.linearRampToValueAtTime(volume, t0 + 0.012);
    gain.gain.exponentialRampToValueAtTime(0.0001, t1);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(t0);
    osc.stop(t1 + 0.02);
  }

  static void _noise(
    web.AudioContext ctx, {
    required double startOffset,
    required double duration,
    double volume = 0.10,
    double filterFreq = 900.0,
    String filterType = 'bandpass',
  }) {
    final int sampleCount = (ctx.sampleRate * duration).round().clamp(64, 48000);
    final web.AudioBuffer buffer = ctx.createBuffer(
      1,
      sampleCount,
      ctx.sampleRate,
    );
    final JSFloat32Array data = buffer.getChannelData(0);
    final List<double> samples = List<double>.generate(
      sampleCount,
      (i) => (((i * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff) * 2.0 - 1.0,
    );
    for (int i = 0; i < sampleCount; i++) {
      data.toDart[i] = samples[i];
    }

    final double t0 = ctx.currentTime + startOffset;
    final double t1 = t0 + duration;

    final web.AudioBufferSourceNode src = ctx.createBufferSource();
    src.buffer = buffer;

    final web.BiquadFilterNode filter = ctx.createBiquadFilter();
    filter.type = filterType;
    filter.frequency.setValueAtTime(filterFreq, t0);

    final web.GainNode gain = ctx.createGain();
    gain.gain.setValueAtTime(0.0001, t0);
    gain.gain.linearRampToValueAtTime(volume, t0 + 0.01);
    gain.gain.exponentialRampToValueAtTime(0.0001, t1);

    src.connect(filter);
    filter.connect(gain);
    gain.connect(ctx.destination);
    src.start(t0);
    src.stop(t1 + 0.02);
  }

  static void playDiceRoll() {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      for (int i = 0; i < 4; i++) {
        _noise(
          ctx,
          startOffset: i * 0.055,
          duration: 0.045,
          volume: 0.11,
          filterFreq: 1100.0 + i * 240.0,
        );
      }
      _tone(
        ctx,
        type: 'triangle',
        freqStart: 220,
        freqEnd: 420,
        startOffset: 0.21,
        duration: 0.08,
        volume: 0.08,
      );
    } catch (_) {}
  }

  static void playStep() {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      _tone(
        ctx,
        type: 'sine',
        freqStart: 320,
        freqEnd: 180,
        startOffset: 0,
        duration: 0.045,
        volume: 0.06,
      );
    } catch (_) {}
  }

  static void playSafeStar() {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      _tone(ctx, type: 'sine', freqStart: 587, startOffset: 0.00, duration: 0.14, volume: 0.10);
      _tone(ctx, type: 'sine', freqStart: 880, startOffset: 0.07, duration: 0.18, volume: 0.09);
      _tone(ctx, type: 'triangle', freqStart: 1175, startOffset: 0.14, duration: 0.22, volume: 0.08);
    } catch (_) {}
  }

  static void playHomeEntry() {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      _tone(ctx, type: 'triangle', freqStart: 523, startOffset: 0.00, duration: 0.14, volume: 0.12);
      _tone(ctx, type: 'triangle', freqStart: 659, startOffset: 0.09, duration: 0.14, volume: 0.12);
      _tone(ctx, type: 'triangle', freqStart: 784, startOffset: 0.18, duration: 0.24, volume: 0.14);
      _tone(ctx, type: 'sine', freqStart: 1047, startOffset: 0.26, duration: 0.30, volume: 0.11);
    } catch (_) {}
  }

  static void playVictory() {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      const notes = [523.0, 659.0, 784.0, 1047.0, 784.0, 1047.0];
      const times = [0.0, 0.11, 0.22, 0.34, 0.50, 0.62];
      const durs = [0.16, 0.16, 0.16, 0.22, 0.16, 0.50];
      for (int i = 0; i < notes.length; i++) {
        _tone(
          ctx,
          type: i == notes.length - 1 ? 'triangle' : 'sine',
          freqStart: notes[i],
          startOffset: times[i],
          duration: durs[i],
          volume: 0.14,
        );
      }
    } catch (_) {}
  }

  static void playEmote() {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      _tone(
        ctx,
        type: 'sine',
        freqStart: 480,
        freqEnd: 760,
        startOffset: 0,
        duration: 0.09,
        volume: 0.09,
      );
    } catch (_) {}
  }

  static void playCapture(TokenArchetype archetype) {
    final ctx = _ensureContext();
    if (ctx == null) return;
    try {
      switch (archetype) {
        case TokenArchetype.dragon:
          // Deep fiery dragon roar + flame crackle burst
          _tone(ctx, type: 'sawtooth', freqStart: 220, freqEnd: 62, startOffset: 0.00, duration: 0.42, volume: 0.16);
          _tone(ctx, type: 'triangle', freqStart: 135, freqEnd: 48, startOffset: 0.04, duration: 0.36, volume: 0.14);
          _noise(ctx, startOffset: 0.02, duration: 0.40, volume: 0.22, filterFreq: 520, filterType: 'lowpass');
          _noise(ctx, startOffset: 0.16, duration: 0.18, volume: 0.12, filterFreq: 1900, filterType: 'bandpass');
        case TokenArchetype.runner:
          // Crisp dual metallic blade shing-slash
          _noise(ctx, startOffset: 0.00, duration: 0.09, volume: 0.19, filterFreq: 3800, filterType: 'highpass');
          _tone(ctx, type: 'triangle', freqStart: 2100, freqEnd: 420, startOffset: 0.00, duration: 0.14, volume: 0.12);
          _noise(ctx, startOffset: 0.11, duration: 0.11, volume: 0.20, filterFreq: 3200, filterType: 'highpass');
          _tone(ctx, type: 'triangle', freqStart: 1750, freqEnd: 310, startOffset: 0.11, duration: 0.16, volume: 0.12);
        case TokenArchetype.robot:
          // Charging servo + twin heavy laser blasts
          _tone(ctx, type: 'sine', freqStart: 260, freqEnd: 880, startOffset: 0.00, duration: 0.07, volume: 0.11);
          _tone(ctx, type: 'sawtooth', freqStart: 1350, freqEnd: 150, startOffset: 0.07, duration: 0.16, volume: 0.14);
          _tone(ctx, type: 'square', freqStart: 1020, freqEnd: 110, startOffset: 0.19, duration: 0.18, volume: 0.11);
        case TokenArchetype.ufo:
          // Sci-fi tractor beam abduction wobble
          _tone(ctx, type: 'sine', freqStart: 520, freqEnd: 980, startOffset: 0.00, duration: 0.11, volume: 0.13);
          _tone(ctx, type: 'sine', freqStart: 980, freqEnd: 340, startOffset: 0.10, duration: 0.14, volume: 0.13);
          _tone(ctx, type: 'sine', freqStart: 760, freqEnd: 1320, startOffset: 0.22, duration: 0.16, volume: 0.11);
        case TokenArchetype.reaper:
          // Hollow doom bell + eerie scythe cleave
          _tone(ctx, type: 'sine', freqStart: 220, freqEnd: 205, startOffset: 0.00, duration: 0.45, volume: 0.16);
          _tone(ctx, type: 'triangle', freqStart: 440, freqEnd: 410, startOffset: 0.00, duration: 0.30, volume: 0.09);
          _noise(ctx, startOffset: 0.04, duration: 0.26, volume: 0.18, filterFreq: 1850, filterType: 'bandpass');
          _tone(ctx, type: 'sawtooth', freqStart: 300, freqEnd: 78, startOffset: 0.06, duration: 0.30, volume: 0.11);
        case TokenArchetype.headless:
          // Spectral pumpkin boom + ghostly whoosh
          _tone(ctx, type: 'sine', freqStart: 170, freqEnd: 42, startOffset: 0.00, duration: 0.32, volume: 0.22);
          _tone(ctx, type: 'sawtooth', freqStart: 140, freqEnd: 65, startOffset: 0.02, duration: 0.28, volume: 0.10);
          _noise(ctx, startOffset: 0.05, duration: 0.26, volume: 0.16, filterFreq: 680, filterType: 'lowpass');
        case TokenArchetype.brawler:
          // Heavy timber club bonk + wooden crack
          _tone(ctx, type: 'triangle', freqStart: 240, freqEnd: 52, startOffset: 0.00, duration: 0.20, volume: 0.24);
          _noise(ctx, startOffset: 0.00, duration: 0.10, volume: 0.20, filterFreq: 750, filterType: 'bandpass');
          _tone(ctx, type: 'square', freqStart: 160, freqEnd: 44, startOffset: 0.09, duration: 0.12, volume: 0.10);
        case TokenArchetype.starfish:
          // Playful bubbly ocean splash cascade
          _tone(ctx, type: 'sine', freqStart: 280, freqEnd: 640, startOffset: 0.00, duration: 0.09, volume: 0.13);
          _tone(ctx, type: 'sine', freqStart: 390, freqEnd: 860, startOffset: 0.07, duration: 0.10, volume: 0.13);
          _tone(ctx, type: 'sine', freqStart: 520, freqEnd: 1120, startOffset: 0.14, duration: 0.12, volume: 0.11);
          _noise(ctx, startOffset: 0.05, duration: 0.22, volume: 0.13, filterFreq: 2100, filterType: 'bandpass');
        case TokenArchetype.classic:
          // Crisp classic wooden knock + bright pop
          _tone(ctx, type: 'triangle', freqStart: 520, freqEnd: 160, startOffset: 0.00, duration: 0.12, volume: 0.16);
          _tone(ctx, type: 'sine', freqStart: 780, freqEnd: 340, startOffset: 0.05, duration: 0.09, volume: 0.12);
      }
    } catch (_) {}
  }
}
