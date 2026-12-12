// Sounds are synthesised into small WAV files in memory (no sound files in the app), like the web version's WebAudio synth.
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

enum Wave { triangle, square, sine, saw }

class Note {
  final double freq, dur, vol, at;
  final Wave wave;
  const Note(this.freq, {this.dur = .09, this.wave = Wave.triangle, this.vol = .14, this.at = 0});
}

const _rate = 22050;

Uint8List _wav(List<Note> notes) {
  final end = notes.map((n) => n.at + n.dur + .02).reduce(math.max);
  final len = (end * _rate).ceil();
  final mix = Float64List(len);
  for (final n in notes) {
    final start = (n.at * _rate).floor(), count = (n.dur * _rate).floor();
    for (var i = 0; i < count && start + i < len; i++) {
      final t = i / _rate, ph = (t * n.freq) % 1;
      final s = switch (n.wave) {
        Wave.sine => math.sin(2 * math.pi * ph),
        Wave.square => ph < .5 ? 1.0 : -1.0,
        Wave.saw => 2 * ph - 1,
        Wave.triangle => 4 * (ph < .5 ? ph : 1 - ph) - 1,
      };
      final env = n.vol * math.pow(.001 / n.vol, i / count); // exponential fade like the web synth
      mix[start + i] += s * env;
    }
  }
  final data = ByteData(44 + len * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + len * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, _rate, Endian.little)
    ..setUint32(28, _rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, len * 2, Endian.little);
  for (var i = 0; i < len; i++) {
    data.setInt16(44 + i * 2, (mix[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

double _st(double base, num semis) => base * math.pow(2, semis / 12);

class Sfx {
  bool on = true;
  final _cache = <String, Uint8List>{};
  final _players = List.generate(4, (_) => AudioPlayer());
  var _next = 0;

  void _play(String key, List<Note> Function() notes) {
    if (!on) return;
    try {
      final bytes = _cache.putIfAbsent(key, () => _wav(notes()));
      final p = _players[_next++ % _players.length];
      p.stop().then((_) => p.play(BytesSource(bytes, mimeType: 'audio/wav'))).catchError((_) {});
    } catch (_) {/* no audio on this device */}
  }

  void pick(int i) => _play('pick$i', () => [Note(330 * math.pow(2, math.min(i, 12) / 12 * 1.5).toDouble(), dur: .08)]);
  void ok(int n) {
    final k = math.min(4, 1 + n ~/ 2);
    _play('ok$k', () => [for (var i = 0; i < k; i++) Note(_st(523, const [0, 4, 7, 12][i]), dur: .16, at: i * .06)]);
  }

  void bad() => _play('bad', () => const [Note(160, dur: .18, wave: Wave.square, vol: .07), Note(120, dur: .22, wave: Wave.square, vol: .06, at: .08)]);
  void boom() => _play('boom', () => const [Note(90, dur: .35, wave: Wave.saw, vol: .12), Note(60, dur: .4, wave: Wave.sine, vol: .2, at: .02)]);
  void gem() => _play('gem', () => [for (var i = 0; i < 4; i++) Note(_st(784, const [0, 7, 12, 19][i]), dur: .12, wave: Wave.sine, vol: .1, at: i * .05)]);
  void win() => _play('win', () => [for (var i = 0; i < 5; i++) Note(_st(523, const [0, 4, 7, 12, 16][i]), dur: .25, vol: .15, at: i * .1)]);
  void lose() => _play('lose', () => [for (var i = 0; i < 4; i++) Note(_st(330, const [7, 4, 0, -5][i]), dur: .25, wave: Wave.sine, vol: .12, at: i * .14)]);
  void tick() => _play('tick', () => const [Note(1250, dur: .05, wave: Wave.square, vol: .05)]);
  void unlock() => _play('unlock', () => const [Note(880, dur: .07, wave: Wave.square, vol: .06), Note(1320, dur: .1, vol: .1, at: .06)]);
  void hammer() => _play('hammer', () => const [Note(140, dur: .12, wave: Wave.square, vol: .12), Note(90, dur: .2, wave: Wave.sine, vol: .18, at: .03)]);

  static void buzz([int strength = 1]) {
    switch (strength) {
      case 0:
        HapticFeedback.selectionClick();
      case 1:
        HapticFeedback.lightImpact();
      default:
        HapticFeedback.mediumImpact();
    }
  }
}

final sfx = Sfx();
