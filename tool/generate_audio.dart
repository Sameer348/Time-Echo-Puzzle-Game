// Time Echo: synthesises every sound and the music loop from pure maths
// (no samples),
// so all audio is original. Run from the project root:
//   dart run tool/generate_audio.dart
//   afconvert -f m4af -d aac -b 64000 assets/audio/music.wav assets/audio/music.m4a
//   rm assets/audio/music.wav
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const sr = 44100;
final rng = Random(7);

void main() {
  Directory('assets/audio').createSync(recursive: true);
  _write('click', _blip(1200, 0.06), level: 0.4);
  _write('step', _step(), level: 0.3);
  _write('jump', _sweep(320, 760, 0.16, 0.5), level: 0.45);
  _write('land', _land(), level: 0.5);
  _write('record', _record(), level: 0.45);
  _write('rewind', _rewind(), level: 0.6);
  _write('echo', _echo(), level: 0.45);
  _write('plate', _plate(), level: 0.5);
  _write('door', _door(), level: 0.55);
  _write('lever', _lever(), level: 0.5);
  _write('portal', _portal(), level: 0.5);
  _write('death', _death(), level: 0.6);
  _write('complete', _complete(), level: 0.75);
  _write('music', _music(), rate: 22050, level: 0.7);
  stdout.writeln('Audio written to assets/audio/');
}

Float64List _buf(double s, [int rate = sr]) => Float64List((s * rate).round());

/// Low-passed white noise, [k] = smoothing (smaller = darker).
Iterable<double> _noise(int n, double k) sync* {
  var lp = 0.0;
  for (var i = 0; i < n; i++) {
    lp += ((rng.nextDouble() * 2 - 1) - lp) * k;
    yield lp;
  }
}

void _bell(Float64List o, double start, double f, double amp, double decay) {
  const parts = [1.0, 2.0, 3.01, 4.17];
  const amps = [1.0, 0.32, 0.12, 0.06];
  final s0 = (start * sr).round();
  final n = min(o.length - s0, (decay * 6 * sr).round());
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    var v = 0.0;
    for (var p = 0; p < parts.length; p++) {
      v += amps[p] * sin(2 * pi * f * parts[p] * t) * exp(-t / (decay / (1 + p * 0.7)));
    }
    o[s0 + i] += amp * v * min(1.0, t / 0.002);
  }
}

Float64List _blip(double f, double d) {
  final o = _buf(d);
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    o[i] = sin(2 * pi * f * t) * exp(-t / (d / 4));
  }
  return o;
}

/// Soft footstep: a short dark noise tick.
Float64List _step() {
  final o = _buf(0.06);
  final nz = _noise(o.length, 0.25).toList();
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    o[i] = nz[i] * exp(-t / 0.012) + 0.3 * sin(2 * pi * 140 * t) * exp(-t / 0.02);
  }
  return o;
}

Float64List _sweep(double f0, double f1, double d, double tri) {
  final o = _buf(d);
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    ph += 2 * pi * (f0 + (f1 - f0) * t / d) / sr;
    o[i] = (sin(ph) + tri * sin(3 * ph) / 3) * sin(pi * t / d);
  }
  return o;
}

Float64List _land() {
  final o = _buf(0.16);
  final nz = _noise(o.length, 0.08).toList();
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    o[i] = sin(2 * pi * (110 - 220 * t) * t) * exp(-t / 0.05) + 2 * nz[i] * exp(-t / 0.03);
  }
  return o;
}

/// Recording starts: two soft rising beeps.
Float64List _record() {
  final o = _buf(0.32);
  _bell(o, 0, 880, 0.4, 0.05);
  _bell(o, 0.1, 1318.5, 0.4, 0.08);
  return o;
}

/// Tape-style rewind: warbling noise over a falling sweep.
Float64List _rewind() {
  const d = 0.75;
  final o = _buf(d);
  final nz = _noise(o.length, 0.3).toList();
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    final f = 1400 * pow(0.12, t / d) * (1 + 0.04 * sin(2 * pi * 18 * t));
    ph += 2 * pi * f / sr;
    final env = sin(pi * t / d);
    o[i] = env * (0.6 * sin(ph) + 0.25 * sin(2.01 * ph) + 0.5 * nz[i] * (0.5 + 0.5 * sin(2 * pi * 24 * t)));
  }
  return o;
}

/// Echo replay: a shimmering chorus chord.
Float64List _echo() {
  final o = _buf(1.1);
  for (final f in [659.25, 987.77, 1318.5]) {
    _bell(o, 0, f, 0.3, 0.35);
    _bell(o, 0.012, f * 1.006, 0.2, 0.35);
  }
  return o;
}

Float64List _plate() {
  final o = _buf(0.22);
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    o[i] = 0.7 * sin(2 * pi * 220 * t) * exp(-t / 0.06) + 0.5 * sin(2 * pi * 1760 * t) * exp(-t / 0.01);
  }
  return o;
}

/// Door sliding open: filtered noise and a rising hum.
Float64List _door() {
  const d = 0.55;
  final o = _buf(d);
  final nz = _noise(o.length, 0.06).toList();
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    ph += 2 * pi * (90 + 160 * t / d) / sr;
    o[i] = sin(pi * t / d) * (4 * nz[i] + 0.5 * sin(ph) + 0.2 * sin(2 * ph));
  }
  return o;
}

Float64List _lever() {
  final o = _buf(0.18);
  final nz = _noise(o.length, 0.7).toList();
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    final t2 = max(0.0, t - 0.06);
    o[i] = nz[i] * (exp(-t / 0.006) + (t > 0.06 ? exp(-t2 / 0.008) : 0)) + 0.4 * sin(2 * pi * 330 * t) * exp(-t / 0.05);
  }
  return o;
}

Float64List _portal() {
  const d = 0.6;
  final o = _buf(d);
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    ph += 2 * pi * (400 + 500 * sin(pi * t / d) + 60 * sin(2 * pi * 30 * t)) / sr;
    o[i] = sin(pi * t / d) * (sin(ph) + 0.3 * sin(1.5 * ph));
  }
  return o;
}

/// Glitchy collapse: stepped falling tone and static.
Float64List _death() {
  const d = 0.7;
  final o = _buf(d);
  final nz = _noise(o.length, 0.9).toList();
  var ph = 0.0;
  for (var i = 0; i < o.length; i++) {
    final t = i / sr;
    final stepT = (t * 24).floor() / 24;
    ph += 2 * pi * (620 * pow(0.25, stepT / d)) / sr;
    final sq = sin(ph) > 0 ? 1.0 : -1.0;
    o[i] = exp(-t / 0.3) * (0.35 * sq + 0.3 * nz[i] * (stepT * 24 % 2 == 0 ? 1 : 0.3));
  }
  return o;
}

/// Level complete: bright rising arpeggio and a held chord.
Float64List _complete() {
  final o = _buf(2.4);
  const arp = [523.25, 659.25, 783.99, 1046.5, 1318.5];
  for (var k = 0; k < arp.length; k++) {
    _bell(o, k * 0.08, arp[k], 0.35, 0.3);
  }
  for (final f in [1046.5, 1318.5, 1567.98]) {
    _bell(o, 0.45, f, 0.2, 0.8);
  }
  return o;
}

/// Calm synth loop in A minor, rendered circularly so it loops seamlessly.
Float64List _music() {
  const rate = 22050;
  const bpm = 72.0;
  const beat = 60 / bpm;
  const bars = 8;
  final len = (bars * 4 * beat * rate).round();
  final o = Float64List(len);
  void add(int i, double v) => o[i % len] += v;

  void pad(double start, double dur, List<double> fs, double amp) {
    final s0 = (start * rate).round();
    final n = ((dur + 2.5) * rate).round();
    for (var i = 0; i < n; i++) {
      final t = i / rate;
      final env = t < 1.2 ? t / 1.2 : (t < dur ? 1.0 : exp(-(t - dur) / 0.9));
      var v = 0.0;
      for (final f in fs) {
        v += sin(2 * pi * f * t) + 0.45 * sin(2 * pi * f * 1.005 * t + 1.1) + 0.15 * sin(2 * pi * f * 2 * t);
      }
      add(s0 + i, amp * env * v / fs.length);
    }
  }

  void pluck(double start, double f, double amp) {
    final s0 = (start * rate).round();
    for (var i = 0; i < (1.6 * rate).round(); i++) {
      final t = i / rate;
      add(s0 + i, amp * (sin(2 * pi * f * t) * exp(-t / 0.45) + 0.25 * sin(2 * pi * f * 3 * t) * exp(-t / 0.08)) * min(1.0, t / 0.004));
    }
  }

  void tick(double start, double amp) {
    final s0 = (start * rate).round();
    for (var i = 0; i < (0.05 * rate).round(); i++) {
      final t = i / rate;
      add(s0 + i, amp * sin(2 * pi * 5200 * t) * exp(-t / 0.006));
    }
  }

  // Am – F – C – G, with a clock-like tick: time is the theme.
  const chords = [
    [220.0, 261.63, 329.63],
    [174.61, 220.0, 261.63],
    [196.0, 261.63, 329.63],
    [196.0, 246.94, 293.66],
  ];
  final r = Random(11);
  for (var bar = 0; bar < bars; bar++) {
    final t0 = bar * 4 * beat;
    final ch = chords[bar % 4];
    pad(t0, 4 * beat, ch, 0.14);
    pad(t0, 4 * beat, [ch[0] / 2], 0.16);
    for (var b = 0; b < 8; b++) {
      tick(t0 + b * beat / 2, b.isEven ? 0.05 : 0.025);
      if (r.nextDouble() < 0.55) pluck(t0 + b * beat / 2, ch[r.nextInt(3)] * (r.nextBool() ? 2 : 4), 0.05);
    }
  }
  return o;
}

void _write(String name, Float64List data, {int rate = sr, double level = 0.9}) {
  var peak = 0.0;
  for (final v in data) {
    peak = max(peak, v.abs());
  }
  final gain = peak > 0 ? level / peak : 1.0;
  final dataLen = data.length * 2;
  final b = ByteData(44 + dataLen);
  void str(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  b.setUint32(4, 36 + dataLen, Endian.little);
  str(8, 'WAVEfmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 1, Endian.little);
  b.setUint32(24, rate, Endian.little);
  b.setUint32(28, rate * 2, Endian.little);
  b.setUint16(32, 2, Endian.little);
  b.setUint16(34, 16, Endian.little);
  str(36, 'data');
  b.setUint32(40, dataLen, Endian.little);
  for (var i = 0; i < data.length; i++) {
    b.setInt16(44 + i * 2, (data[i] * gain * 32767).round().clamp(-32768, 32767), Endian.little);
  }
  File('assets/audio/$name.wav').writeAsBytesSync(b.buffer.asUint8List());
}
