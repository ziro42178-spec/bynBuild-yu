import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';

/// كل الأصوات تُولَّد برمجياً ثم تُحفظ في مجلد مؤقت.
class Sfx {
  static const rate = 22050;
  static final _files = <String, String>{};
  static final _pool = <AudioPlayer>[];
  static AudioPlayer? _music;
  static int _next = 0;
  static bool enabled = true;
  static bool _ready = false;

  static Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          audioFocus: AndroidAudioFocus.none,
          usageType: AndroidUsageType.game,
          contentType: AndroidContentType.music,
        ),
      ));
      final dir = await Directory.systemTemp.createTemp('dd_audio');
      Future<void> save(String name, List<double> s) async {
        final f = File('${dir.path}/$name.wav');
        await f.writeAsBytes(_wav(s));
        _files[name] = f.path;
      }

      final r = Random(7);
      double n() => r.nextDouble() * 2 - 1;
      double sn(double f, double t) => sin(2 * pi * f * t);
      List<double> gen(double sec, double Function(double t, double p) fn) =>
          List.generate((sec * rate).round(), (i) => fn(i / rate, i / (sec * rate)));
      var low = 0.0;
      double ln(double k) => low += (n() - low) * k;

      await save('swing', gen(.18, (t, p) => ln(.15 + p * .5) * sin(pi * p) * .8));
      await save('hit', gen(.2, (t, p) => (ln(.2) + sn(110 - 60 * p, t)) * pow(1 - p, 2) * .6));
      await save('clang', gen(.35, (t, p) => (sn(1870, t) + sn(2740, t) + sn(3910, t) * .6 + n() * .4) * pow(1 - p, 3) * .25));
      await save('step', gen(.07, (t, p) => ln(.08) * pow(1 - p, 2) * .9));
      await save('jump', gen(.15, (t, p) => sn(220 + 260 * p, t) * (1 - p) * .35));
      await save('hurt', gen(.3, (t, p) => (sn(190 - 90 * p, t).sign * .3 + n() * .15) * (1 - p)));
      await save('roar', gen(.7, (t, p) => (sn(70 + 25 * sn(9, t), t).sign * .35 + ln(.1)) * sin(pi * p) * .7));
      await save('die', gen(.6, (t, p) => (sn(160 - 120 * p, t) + ln(.12)) * (1 - p) * .5));
      await save('coin', gen(.22, (t, p) => sn(p < .35 ? 988 : 1319, t) * (1 - p) * .3));
      await save('arrow', gen(.15, (t, p) => (n() * .3 + sn(600 - 300 * p, t) * .3) * pow(1 - p, 2)));
      await save('fire', gen(.4, (t, p) => ln(.25) * sin(pi * p) * .8));
      await save('win', gen(1.0, (t, p) => sn([392.0, 523.0, 659.0, 784.0][min(3, (p * 5).floor())], t) * (1 - p) * .4));

      // موسيقى مظلمة متكررة: طنين منخفض + لحن بطيء + طبول
      const melody = [220.0, 261.6, 246.9, 207.7, 220.0, 174.6, 196.0, 164.8];
      await save('music', gen(16, (t, p) {
        final note = melody[(t / 2).floor() % 8];
        final nt = t % 2;
        final bell = (sn(note * 2, t) + sn(note * 3.01, t) * .3) * exp(-nt * 2.2) * min(1, nt * 60) * .14;
        final drone = (sn(55, t) + sn(55.5, t) + sn(82.5, t) * .5) * (.09 + .03 * sn(.125, t));
        final beat = t % 1.0;
        final drum = sn(50, beat) * exp(-beat * 14) * .3;
        final wind = ln(.02) * (.5 + .5 * sn(.0625, t)) * .5;
        return (bell + drone + drum + wind) * min(1, min(t * 8, (16 - t) * 8));
      }));

      for (var i = 0; i < 6; i++) {
        final pl = AudioPlayer();
        await pl.setReleaseMode(ReleaseMode.stop);
        _pool.add(pl);
      }
      _music = AudioPlayer();
      await _music!.setReleaseMode(ReleaseMode.loop);
      _ready = true;
      await startMusic();
    } catch (_) {
      // تعمل اللعبة بدون صوت إذا تعذّر تشغيله
    }
  }

  static Uint8List _wav(List<double> s) {
    final d = ByteData(44 + s.length * 2);
    void tag(int o, String v) {
      for (var i = 0; i < 4; i++) {
        d.setUint8(o + i, v.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    d.setUint32(4, 36 + s.length * 2, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    d.setUint32(16, 16, Endian.little);
    d.setUint16(20, 1, Endian.little);
    d.setUint16(22, 1, Endian.little);
    d.setUint32(24, rate, Endian.little);
    d.setUint32(28, rate * 2, Endian.little);
    d.setUint16(32, 2, Endian.little);
    d.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    d.setUint32(40, s.length * 2, Endian.little);
    for (var i = 0; i < s.length; i++) {
      d.setInt16(44 + i * 2, (s[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
    }
    return d.buffer.asUint8List();
  }

  static void play(String name, [double volume = .8]) {
    if (!_ready || !enabled) return;
    final p = _pool[_next++ % _pool.length];
    p.stop().then((_) => p.play(DeviceFileSource(_files[name]!), volume: volume)).catchError((_) {});
  }

  static Future<void> startMusic() async {
    if (!_ready || !enabled) return;
    try {
      await _music!.play(DeviceFileSource(_files['music']!), volume: .55);
    } catch (_) {}
  }

  static Future<void> stopMusic() async {
    try {
      await _music?.pause();
    } catch (_) {}
  }
}
