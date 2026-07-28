// Web Audio API synthesis — generates all SFX and a looping BGM at runtime,
// so no audio asset files or native plugins are needed.
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

web.AudioContext? _ctx;
final Map<String, web.AudioBuffer> _buffers = {};
web.AudioBufferSourceNode? _bgmNode;
web.GainNode? _bgmGain;
bool _muted = false;
bool _ready = false;

bool get muted => _muted;
void setMuted(bool value) {
  _muted = value;
  if (_bgmGain != null) _bgmGain!.gain.value = value ? 0 : 0.5;
}

void init() {
  try {
    _ctx ??= web.AudioContext();
    _ctx!.resume();
    if (!_ready) {
      _buildBuffers(_ctx!.sampleRate);
      _ready = true;
    }
  } catch (_) {/* ignore audio failures */}
}

void sfx(String name) {
  if (_muted || _ctx == null) return;
  final buf = _buffers[name];
  if (buf == null) return;
  try {
    final src = _ctx!.createBufferSource();
    src.buffer = buf;
    final g = _ctx!.createGain();
    g.gain.value = 0.9;
    src.connect(g);
    g.connect(_ctx!.destination);
    src.start();
  } catch (_) {}
}

/// 캐릭터 대사 음성 — Web Speech API (ko-KR, 살짝 높은 피치)
void speak(String text) {
  if (_muted) return;
  try {
    // 이모지/특수기호는 빼고 읽는다
    final clean = text.replaceAll(RegExp(r'[♪♡★☆…~—]'), ' ');
    final u = web.SpeechSynthesisUtterance(clean);
    u.lang = 'ko-KR';
    u.pitch = 1.25;
    u.rate = 1.05;
    u.volume = 0.9;
    web.window.speechSynthesis.cancel(); // 겹치면 끊고 새 대사
    web.window.speechSynthesis.speak(u);
  } catch (_) {}
}

void startBgm() {
  if (_ctx == null) return;
  stopBgm();
  final buf = _buffers['bgm'];
  if (buf == null) return;
  try {
    final src = _ctx!.createBufferSource();
    src.buffer = buf;
    src.loop = true;
    final g = _ctx!.createGain();
    g.gain.value = _muted ? 0 : 0.5;
    src.connect(g);
    g.connect(_ctx!.destination);
    src.start();
    _bgmNode = src;
    _bgmGain = g;
  } catch (_) {}
}

void stopBgm() {
  try {
    _bgmNode?.stop();
  } catch (_) {}
  _bgmNode = null;
  _bgmGain = null;
}

// --------------------------------------------------------------------------
// Synthesis
// --------------------------------------------------------------------------
void _store(String name, double sr, Float32List samples) {
  final buf = _ctx!.createBuffer(1, samples.length, sr);
  buf.copyToChannel(samples.toJS, 0);
  _buffers[name] = buf;
}

double _sq(double freq, double t, [double duty = 0.5]) =>
    freq <= 0 ? 0 : ((freq * t) % 1.0 < duty ? 1.0 : -1.0);
double _saw(double freq, double t) =>
    freq <= 0 ? 0 : 2.0 * ((freq * t) % 1.0) - 1.0;
double _sine(double freq, double t) => sin(2 * pi * freq * t);

double _env(int i, int n, double sr, double attack, double release) {
  final t = i / sr;
  final dur = n / sr;
  final a = attack > 0 ? min(1.0, t / attack) : 1.0;
  final r = release > 0 ? min(1.0, (dur - t) / release) : 1.0;
  return max(0.0, min(a, r));
}

List<double> _note(double freq, double dur, double sr,
    {double vol = 0.3,
    String wave = 'sq',
    double attack = 0.005,
    double release = 0.05,
    double duty = 0.5}) {
  final n = (dur * sr).round();
  final out = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    double s;
    switch (wave) {
      case 'saw':
        s = _saw(freq, t);
        break;
      case 'sine':
        s = _sine(freq, t);
        break;
      default:
        s = _sq(freq, t, duty);
    }
    out[i] = s * vol * _env(i, n, sr, attack, release);
  }
  return out;
}

const _nf = <String, double>{
  'C3': 130.81, 'D3': 146.83, 'E3': 164.81, 'F3': 174.61, 'G3': 196.00,
  'A3': 220.00, 'B3': 246.94, 'C4': 261.63, 'D4': 293.66, 'E4': 329.63,
  'F4': 349.23, 'G4': 392.00, 'A4': 440.00, 'B4': 493.88, 'C5': 523.25,
  'D5': 587.33, 'E5': 659.25, 'G5': 783.99, 'A5': 880.0,
};
double _f(String n) => _nf[n] ?? 0;

Float32List _toF32(List<double> xs) {
  final out = Float32List(xs.length);
  for (var i = 0; i < xs.length; i++) {
    out[i] = xs[i].clamp(-1.0, 1.0);
  }
  return out;
}

void _buildBuffers(double sr) {
  final rnd = Random(7);

  // shoot
  {
    final n = (0.06 * sr).round();
    final o = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final t = i / sr;
      o[i] = _sq(900 - 500 * (i / n), t) * 0.16 * _env(i, n, sr, 0.002, 0.03);
    }
    _store('shoot', sr, _toF32(o));
  }
  // hit
  {
    final n = (0.05 * sr).round();
    final o = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final t = i / sr;
      o[i] = (_sq(220, t) * 0.5 + _saw(140, t) * 0.5) *
          0.2 *
          _env(i, n, sr, 0.001, 0.04);
    }
    _store('hit', sr, _toF32(o));
  }
  // gem
  _store(
      'gem',
      sr,
      _toF32([
        ..._note(_f('E5'), 0.05, sr, vol: 0.2, attack: 0.002, release: 0.03),
        ..._note(_f('A5'), 0.07, sr, vol: 0.2, attack: 0.002, release: 0.05),
      ]));
  // levelup
  {
    final o = <double>[];
    for (final nm in ['C4', 'E4', 'G4', 'C5']) {
      o.addAll(_note(_f(nm), 0.09, sr, vol: 0.3, attack: 0.004, release: 0.05));
    }
    o.addAll(_note(_f('E5'), 0.2, sr, vol: 0.3, attack: 0.004, release: 0.12));
    _store('levelup', sr, _toF32(o));
  }
  // hurt
  {
    final n = (0.18 * sr).round();
    final o = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final t = i / sr;
      o[i] = _saw(320 - 220 * (i / n), t) * 0.24 * _env(i, n, sr, 0.002, 0.1);
    }
    _store('hurt', sr, _toF32(o));
  }
  // explode
  {
    final n = (0.32 * sr).round();
    final o = List<double>.filled(n, 0);
    for (var i = 0; i < n; i++) {
      final t = i / sr;
      o[i] = (rnd.nextDouble() * 2 - 1) * 0.45 * (1 - i / n) +
          _sine(70 - 30 * (i / n), t) * 0.4 * _env(i, n, sr, 0.005, 0.2);
    }
    _store('explode', sr, _toF32(o));
  }
  // boss roar
  {
    final o = <double>[];
    o.addAll(_note(_f('C3'), 0.25, sr, vol: 0.35, wave: 'saw', release: 0.1));
    o.addAll(_note(_f('C3'), 0.25, sr, vol: 0.35, wave: 'saw', release: 0.1));
    o.addAll(_note(_f('E3'), 0.5, sr, vol: 0.35, wave: 'saw', release: 0.1));
    _store('boss', sr, _toF32(o));
  }
  // bgm loop
  _store('bgm', sr, _toF32(_buildBgm(sr)));
}

List<double> _buildBgm(double sr) {
  const bpm = 132.0;
  final beat = 60.0 / bpm;
  final step = beat / 2;
  const nf2 = <String, double>{
    'A2': 110.0, 'E3': 164.81, 'F2': 87.31, 'C3': 130.81,
    'G2': 98.0, 'D3': 146.83, 'B2': 123.47,
  };
  const bassPat = [
    'A2', 'A2', 'E3', 'A2', 'F2', 'F2', 'C3', 'F2',
    'G2', 'G2', 'D3', 'G2', 'E3', 'E3', 'B2', 'E3'
  ];
  const leadPat = [
    'A4', 'C5', 'E5', 'C5', 'F4', 'A4', 'C5', 'A4',
    'G4', 'B4', 'D5', 'B4', 'E5', 'B4', 'G4', 'E5'
  ];
  final bass = <double>[];
  for (final nm in bassPat) {
    bass.addAll(
        _note(nf2[nm] ?? 0, step, sr, vol: 0.22, release: step * 0.2));
  }
  final lead = <double>[];
  for (final nm in leadPat) {
    lead.addAll(_note(_f(nm), step, sr,
        vol: 0.11, release: step * 0.3, duty: 0.25));
  }
  final len = bass.length;
  final kick = List<double>.filled(len, 0);
  for (var s = 0; s < 16; s += 2) {
    final start = (s * step * sr).round();
    final kn = (0.08 * sr).round();
    for (var i = 0; i < kn; i++) {
      if (start + i < len) {
        final t = i / sr;
        kick[start + i] += _sine(120 - 70 * (i / kn), t) * 0.5 * (1 - i / kn);
      }
    }
  }
  final out = List<double>.filled(len, 0);
  for (var i = 0; i < len; i++) {
    out[i] = (bass[i] + (i < lead.length ? lead[i] : 0) + kick[i]) * 0.85;
  }
  return out;
}
