import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'game.dart';

const _ink = Color(0xff05090d);

Paint _fill(Color c) => Paint()..color = c;
Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Path _poly(List<double> p) {
  final path = Path()..moveTo(p[0], p[1]);
  for (var i = 2; i < p.length; i += 2) {
    path.lineTo(p[i], p[i + 1]);
  }
  return path..close();
}

/// شكل كرتوني: تدرّج لوني مع حدّ داكن
void _shape(Canvas c, Path p, Color a, Color b, [double outline = 2.5]) {
  final r = p.getBounds();
  c.drawPath(p, Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [a, b]));
  c.drawPath(p, _line(_ink, outline));
}

Path _oval(double x, double y, double w, double h) => Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));

void _glow(Canvas c, Offset o, double r, Color color, [double a = .5]) {
  c.drawCircle(
      o,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(o, r, [color.withValues(alpha: a), color.withValues(alpha: a * .35), color.withValues(alpha: 0)], [0, .45, 1]));
}

void _limb(Canvas c, Offset a, Offset b, Offset d, double w, Color color) {
  final p = Path()
    ..moveTo(a.dx, a.dy)
    ..lineTo(b.dx, b.dy)
    ..lineTo(d.dx, d.dy);
  c.drawPath(p, _line(_ink, w + 4));
  c.drawPath(p, _line(color, w));
}

void _shadow(Canvas c, double x, double y, double w) {
  final r = Rect.fromCenter(center: Offset.zero, width: w, height: w);
  c.save();
  c.translate(x, y + 3);
  c.scale(1, .2);
  c.drawOval(r, Paint()..shader = ui.Gradient.radial(Offset.zero, w / 2, [const Color(0xcc000000), const Color(0x00000000)]));
  c.restore();
}

/// الخلفية الثابتة تُرسم مرة واحدة لكل مرحلة
class Scenery {
  late final ui.Picture far, near;
  final Stage s;
  final int index;
  Scenery(this.index, List<Rect> ledges) : s = stages[index] {
    far = _record((c) => _far(c));
    near = _record((c) => _near(c, ledges));
  }

  ui.Picture _record(void Function(Canvas) draw) {
    final rec = ui.PictureRecorder();
    draw(Canvas(rec));
    return rec.endRecording();
  }

  void dispose() {
    far.dispose();
    near.dispose();
  }

  void _stone(Canvas c, Rect r, Color base, Random rnd) {
    final col = Color.lerp(base, _ink, rnd.nextDouble() * .45)!;
    final rr = RRect.fromRectAndRadius(r.deflate(1.5), Radius.circular(5 + rnd.nextDouble() * 6));
    c.drawRRect(rr, Paint()..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [Color.lerp(col, Colors.white, .09)!, Color.lerp(col, _ink, .35)!]));
    c.drawLine(r.topLeft + const Offset(7, 4), r.topRight + const Offset(-9, 4), _line(Colors.white.withValues(alpha: .09), 2));
    if (rnd.nextDouble() < .4) {
      var p = Offset(r.left + rnd.nextDouble() * r.width, r.top + 3);
      for (var i = 0; i < 4; i++) {
        final n = Offset((p.dx + rnd.nextDouble() * 24 - 12).clamp(r.left, r.right), min(r.bottom - 3, p.dy + rnd.nextDouble() * 14));
        c.drawLine(p, n, _line(_ink.withValues(alpha: .75), 1.5));
        p = n;
      }
    }
    for (var i = 0; i < 5; i++) {
      c.drawCircle(Offset(r.left + rnd.nextDouble() * r.width, r.top + rnd.nextDouble() * r.height), rnd.nextDouble() * 2.2, _fill(_ink.withValues(alpha: .35)));
    }
  }

  void _far(Canvas c) {
    final rnd = Random(index * 31 + 1);
    final len = s.length;
    c.drawRect(Rect.fromLTWH(0, 0, len, viewH), _fill(s.deep));
    final base = Color.lerp(s.wall, s.deep, .35)!;
    for (var row = 0; row < 11; row++) {
      for (var x = -(row % 2) * 40.0; x < len;) {
        final w = 60 + rnd.nextDouble() * 55;
        _stone(c, Rect.fromLTWH(x, row * 42.0, w, 42), base, rnd);
        x += w;
      }
    }
    for (var x = 160.0; x < len; x += 360) {
      final arch = Path()
        ..moveTo(x, 440)
        ..lineTo(x, 220)
        ..quadraticBezierTo(x + 75, 100, x + 150, 220)
        ..lineTo(x + 150, 440)
        ..close();
      if (index == 1) {
        c.drawPath(_oval(x + 75, 320, 190, 260), _fill(_ink.withValues(alpha: .75)));
      } else {
        c.drawPath(arch, Paint()..shader = ui.Gradient.linear(Offset(x, 150), Offset(x, 440), [_ink, Color.lerp(s.deep, s.glow, .18)!]));
        c.drawPath(arch, _line(Color.lerp(s.wall, _ink, .3)!, 14));
        c.drawPath(arch, _line(_ink, 3));
      }
      if (index == 2) {
        _shape(c, _poly([x + 190, 130, x + 240, 130, x + 240, 290, x + 215, 260, x + 190, 290]), const Color(0xff3b2a72), const Color(0xff120c2c));
        c.drawCircle(Offset(x + 215, 185), 13, _line(const Color(0xffb7a04f), 3));
      }
      if (index == 3) {
        final o = Offset(x + 220, 300);
        c.drawOval(Rect.fromCenter(center: o, width: 44, height: 50), _fill(const Color(0xff8d8778)));
        c.drawCircle(o + const Offset(-10, 0), 7, _fill(_ink));
        c.drawCircle(o + const Offset(10, 0), 7, _fill(_ink));
        c.drawPath(_poly([o.dx - 18, o.dy - 20, o.dx - 40, o.dy - 55, o.dx - 6, o.dy - 24]), _fill(const Color(0xff8d8778)));
        c.drawPath(_poly([o.dx + 18, o.dy - 20, o.dx + 40, o.dy - 55, o.dx + 6, o.dy - 24]), _fill(const Color(0xff8d8778)));
      }
    }
  }

  void _near(Canvas c, List<Rect> ledges) {
    final rnd = Random(index * 77 + 5);
    final len = s.length;
    // السقف الحجري والصواعد
    for (var x = 0.0; x < len;) {
      final w = 55 + rnd.nextDouble() * 60, h = 34 + rnd.nextDouble() * 24;
      _stone(c, Rect.fromLTWH(x, -6, w, h), s.wall, rnd);
      if (rnd.nextDouble() < (index == 1 ? .8 : .25)) {
        final l = 25 + rnd.nextDouble() * 70;
        _shape(c, _poly([x + 8, h - 8, x + 36, h - 8, x + 22, h + l]), s.wall, _ink);
      }
      x += w;
    }
    // خيوط العنكبوت
    for (var x = 90.0; x < len; x += 280 + rnd.nextDouble() * 200) {
      final o = Offset(x, 38);
      final web = _line(const Color(0x55cfeee8), 1);
      final ends = List.generate(7, (i) => o + Offset(cos(i * pi / 6) * 85, sin(i * pi / 6) * 85));
      for (final e in ends) {
        c.drawLine(o, e, web);
      }
      for (var k = 1; k <= 4; k++) {
        for (var i = 0; i < 6; i++) {
          final a = Offset.lerp(o, ends[i], k / 4.5)!, b = Offset.lerp(o, ends[i + 1], k / 4.5)!;
          final m = Offset.lerp(Offset.lerp(a, b, .5)!, o, .15)!;
          c.drawPath(Path()
            ..moveTo(a.dx, a.dy)
            ..quadraticBezierTo(m.dx, m.dy, b.dx, b.dy), web);
        }
      }
      c.drawLine(o + const Offset(60, 0), o + Offset(60, 60 + rnd.nextDouble() * 90), web);
    }
    // الأرضية
    c.drawRect(Rect.fromLTWH(0, ground, len, viewH - ground), _fill(_ink));
    for (var row = 0; row < 3; row++) {
      for (var x = -row * 37.0; x < len;) {
        final w = 80 + rnd.nextDouble() * 70;
        _stone(c, Rect.fromLTWH(x, ground + row * 35, w, 36), Color.lerp(s.wall, s.deep, row * .3)!, rnd);
        x += w;
      }
    }
    // حجارة مكسورة وأخشاب وعظام
    for (var x = 60.0; x < len; x += 130 + rnd.nextDouble() * 190) {
      final kind = rnd.nextInt(3);
      if (kind == 0) {
        for (var i = 0; i < 4; i++) {
          final px = x + i * 13, sz = 7 + rnd.nextDouble() * 12;
          _shape(c, _poly([px - sz, ground, px - sz * .5, ground - sz, px + sz * .6, ground - sz * .8, px + sz, ground]), s.wall, _ink, 1.5);
        }
      } else if (kind == 1) {
        _limb(c, Offset(x, ground - 4), Offset(x + 30, ground - 18), Offset(x + 62, ground - 34), 7, const Color(0xff4a3524));
        _limb(c, Offset(x + 8, ground - 30), Offset(x + 32, ground - 17), Offset(x + 60, ground - 3), 7, const Color(0xff3a2a1d));
      } else {
        c.drawCircle(Offset(x, ground - 9), 9, _fill(const Color(0xffa8a28c)));
        c.drawCircle(Offset(x - 3, ground - 10), 2.5, _fill(_ink));
        c.drawCircle(Offset(x + 4, ground - 10), 2.5, _fill(_ink));
        c.drawLine(Offset(x + 12, ground - 3), Offset(x + 38, ground - 6), _line(const Color(0xffa8a28c), 4));
      }
    }
    for (final l in ledges) {
      _stone(c, l, Color.lerp(s.wall, Colors.white, .1)!, rnd);
      c.drawRRect(RRect.fromRectAndRadius(l, const Radius.circular(5)), _line(_ink, 3));
      c.drawLine(l.topLeft + const Offset(5, 1), l.topRight + const Offset(-5, 1), _line(s.glow.withValues(alpha: .4), 3));
    }
    // العمود الحجري ذو الضوء الأخضر
    final px = len / 2;
    for (var y = 40.0; y < ground - 20; y += 40) {
      if (y > 170 && y < 280) continue;
      _stone(c, Rect.fromLTWH(px - 42, y, 84, 40), s.wall, rnd);
    }
    _stone(c, Rect.fromLTWH(px - 62, ground - 30, 124, 30), s.wall, rnd);
    _stone(c, Rect.fromLTWH(px - 58, 150, 116, 26), s.wall, rnd);
    _stone(c, Rect.fromLTWH(px - 58, 278, 116, 26), s.wall, rnd);
    _limb(c, Offset(px - 38, 176), Offset(px - 46, 228), Offset(px - 38, 278), 11, Color.lerp(s.wall, _ink, .2)!);
    _limb(c, Offset(px + 38, 176), Offset(px + 46, 228), Offset(px + 38, 278), 11, Color.lerp(s.wall, _ink, .2)!);
  }
}

class GamePainter extends CustomPainter {
  final Game g;
  final Scenery scene;
  GamePainter(this.g, this.scene) : super(repaint: g);

  @override
  bool shouldRepaint(GamePainter old) => old.g != g;

  @override
  void paint(Canvas c, Size size) {
    final k = size.height / viewH;
    g.viewW = size.width / k;
    final t = g.time, glow = g.stage.glow;
    c.save();
    c.clipRect(Offset.zero & size);
    c.scale(k);
    if (g.shake > 0) c.translate(sin(t * 90) * g.shake * 22, cos(t * 77) * g.shake * 16);

    c.save();
    c.translate(-g.cam * .5, 0);
    c.drawPicture(scene.far);
    c.restore();
    c.drawRect(Rect.fromLTWH(-20, -20, g.viewW + 40, viewH + 40), _fill(const Color(0x33000308)));

    c.save();
    c.translate(-g.cam, 0);
    c.drawPicture(scene.near);

    // الضوء السحري
    final px = g.stage.length / 2, pulse = 1 + sin(t * 2.4) * .06;
    final core = Offset(px, 227 + sin(t * 2) * 4);
    _glow(c, core, 430 * pulse, glow, .28);
    _glow(c, core, 90 * pulse, glow, .85);
    _shape(c, _poly([px, core.dy - 36, px + 18, core.dy, px, core.dy + 36, px - 18, core.dy]), Colors.white, glow);
    c.save();
    c.translate(px, ground + 8);
    c.scale(1, .18);
    _glow(c, Offset.zero, 260, glow, .5);
    c.restore();
    for (var x = 330.0; x < g.stage.length; x += 520) {
      if (x < g.cam - 200 || x > g.cam + g.viewW + 200) continue;
      final f = 1 + sin(t * 11 + x) * .1;
      _limb(c, Offset(x, 236), Offset(x, 222), Offset(x, 208), 6, const Color(0xff5a4630));
      _glow(c, Offset(x, 194), 120 * f, const Color(0xff2b9dff), .4);
      _shape(c, Path()
        ..moveTo(x - 10, 204)
        ..quadraticBezierTo(x - 14, 188, x + sin(t * 9 + x) * 5, 170 - 6 * f)
        ..quadraticBezierTo(x + 14, 188, x + 10, 204)
        ..close(), const Color(0xffd8fbff), const Color(0xff1678d0), 1);
    }

    _portal(c, t);
    for (final i in g.items) {
      if (!i.taken) _item(c, i, t);
    }
    for (final f in g.foes) {
      if (f.x > g.cam - 250 && f.x < g.cam + g.viewW + 250) _foe(c, f, t);
    }
    _hero(c, g.hero);
    for (final s in g.shots) {
      _shot(c, s, t);
    }
    for (final s in g.sparks) {
      final a = (s.life / s.max).clamp(0.0, 1.0);
      c.drawLine(Offset(s.x, s.y), Offset(s.x - s.vx * .02, s.y - s.vy * .02), _line(s.color.withValues(alpha: a), s.size)..blendMode = BlendMode.plus);
    }
    for (final p in g.pops) {
      final tp = TextPainter(
        text: TextSpan(
            text: p.text,
            style: TextStyle(
                color: p.color.withValues(alpha: min(1.0, p.life * 2)),
                fontSize: 19,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Colors.black, blurRadius: 3, offset: Offset(1, 2))])),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(c, Offset(p.x - tp.width / 2, p.y - tp.height / 2));
      tp.dispose();
    }
    c.restore();

    // ضباب وجزيئات مضيئة
    for (var i = 0; i < 9; i++) {
      final x = (i * 190 + t * (12 + i % 3 * 7) - g.cam * .8) % (g.viewW + 400) - 200;
      c.save();
      c.translate(x, 420.0 + (i % 3) * 28);
      c.scale(1, .3);
      c.drawCircle(Offset.zero, 170, Paint()..shader = ui.Gradient.radial(Offset.zero, 170, [glow.withValues(alpha: .11), glow.withValues(alpha: 0)]));
      c.restore();
    }
    for (var i = 0; i < 45; i++) {
      final x = (i * 137.0 + sin(t * .7 + i) * 30 - g.cam * (.4 + i % 4 * .2)) % g.viewW;
      final y = 450 - (i * 53.0 + t * (9 + i % 5 * 4)) % 420;
      _glow(c, Offset(x, y), 3.0 + i % 3 * 2, glow, .35 + .35 * sin(t * 3 + i).abs());
    }
    final center = Offset(g.viewW / 2, viewH / 2);
    c.drawRect(Rect.fromLTWH(-20, -20, g.viewW + 40, viewH + 40),
        Paint()..shader = ui.Gradient.radial(center, g.viewW * .68, [const Color(0x00000000), const Color(0x22000000), const Color(0xd0000000)], [0, .6, 1]));
    c.restore();
  }

  void _portal(Canvas c, double t) {
    final x = g.stage.length - 80, open = g.remaining == 0;
    final color = open ? g.stage.glow : const Color(0xff9a2b2b);
    final p = Path()
      ..moveTo(x - 48, ground)
      ..lineTo(x - 48, ground - 100)
      ..quadraticBezierTo(x, ground - 185, x + 48, ground - 100)
      ..lineTo(x + 48, ground)
      ..close();
    _shape(c, p, Color.lerp(color, _ink, .5)!, _ink);
    c.drawPath(p, _line(const Color(0xff52686e), 11));
    _glow(c, Offset(x, ground - 70), open ? 120 + sin(t * 4) * 12 : 60, color, .55);
    if (open) {
      for (var i = 0; i < 4; i++) {
        c.drawArc(Rect.fromCircle(center: Offset(x, ground - 70), radius: 12.0 + i * 8), t * (3 - i * .5) + i, 3, false, _line(Colors.white70, 2.5));
      }
    } else {
      for (var i = -2; i <= 2; i++) {
        c.drawLine(Offset(x + i * 17, ground - 120), Offset(x + i * 17, ground), _line(const Color(0xff2e3538), 6));
      }
    }
  }

  void _item(Canvas c, Item i, double t) {
    if (i.chest) {
      _glow(c, Offset(i.x, i.y - 18), 55, const Color(0xffffb52e), .4);
      _shape(c, Path()..addRRect(RRect.fromLTRBR(i.x - 24, i.y - 26, i.x + 24, i.y, const Radius.circular(4))), const Color(0xff8a5a2c), const Color(0xff3a2210));
      _shape(c, Path()
        ..moveTo(i.x - 24, i.y - 26)
        ..quadraticBezierTo(i.x, i.y - 50, i.x + 24, i.y - 26)
        ..close(), const Color(0xffa06a33), const Color(0xff4a2c14));
      _shape(c, Path()..addRect(Rect.fromLTWH(i.x - 5, i.y - 30, 10, 13)), const Color(0xffffe08a), const Color(0xffa9791c), 1.5);
    } else {
      final y = i.y - 24 + sin(t * 4) * 4;
      _glow(c, Offset(i.x, y), 34, const Color(0xff5cff7a), .6);
      _shape(c, _oval(i.x, y + 3, 18, 20), const Color(0xffb6ffb0), const Color(0xff12803a));
      _shape(c, Path()..addRect(Rect.fromLTWH(i.x - 4, y - 14, 8, 8)), const Color(0xffc9a46a), const Color(0xff6a4a24), 1.5);
    }
  }

  void _shot(Canvas c, Shot s, double t) {
    final d = s.vx > 0 ? 1.0 : -1.0;
    if (s.type == 0) {
      c.drawLine(Offset(s.x - d * 26, s.y), Offset(s.x, s.y), _line(const Color(0xffb88a52), 3));
      c.drawPath(_poly([s.x + d * 10, s.y, s.x - d * 2, s.y - 5, s.x - d * 2, s.y + 5]), _fill(const Color(0xffdfeaf0)));
      c.drawPath(_poly([s.x - d * 20, s.y, s.x - d * 32, s.y - 6, s.x - d * 28, s.y, s.x - d * 32, s.y + 6]), _fill(const Color(0xff49e0c0)));
    } else if (s.type == 1) {
      _glow(c, Offset(s.x, s.y), 42, const Color(0xffff6a1f), .8);
      c.drawCircle(Offset(s.x, s.y), 10 + sin(t * 30) * 2, _fill(const Color(0xffffe0a0)));
    } else {
      _glow(c, Offset(s.x, ground), 55, const Color(0xffff5a2a), .6);
      _shape(c, _poly([s.x - 24, ground, s.x - 8, ground - 24, s.x, ground - 8, s.x + 10, ground - 32, s.x + 24, ground]), const Color(0xffffc070), const Color(0xff8a2a10));
    }
  }

  void _hero(Canvas c, Knight h) {
    _shadow(c, h.x, h.grounded ? h.y : ground, 76);
    c.save();
    c.translate(h.x, h.y);
    c.scale(h.dir.toDouble(), 1);
    if (g.lost) {
      c.rotate(-pi / 2 * min(1.0, g.endT * 3));
    } else if (h.roll > 0) {
      c.translate(0, -32);
      c.rotate((1 - h.roll / .38) * pi * 2);
      c.scale(.82);
      c.translate(0, 38);
    }
    if (h.inv > 0 && h.roll == 0 && h.spin == 0 && (g.time * 18).floor().isOdd) {
      c.saveLayer(const Rect.fromLTRB(-120, -150, 120, 30), _fill(const Color(0x77ffffff)));
    } else {
      c.save();
    }
    final run = h.grounded && h.vx.abs() > 40;
    final sw = run ? sin(h.anim) : 0.0;
    final bob = run ? cos(h.anim * 2).abs() * 3 : sin(h.anim) * 1.5;
    final air = !h.grounded;
    final wave = sin(g.time * 7) * 6 + (run ? 14 : 0);
    // العباءة
    _shape(c, Path()
      ..moveTo(-4, -56 - bob)
      ..quadraticBezierTo(-28 - wave, -40, -30 - wave, -8)
      ..lineTo(-20 - wave * .5, -14)
      ..lineTo(-12, -6)
      ..lineTo(6, -30)
      ..close(), const Color(0xff1c8c80), const Color(0xff082a33));
    // الساقان
    _limb(c, const Offset(-6, -26), Offset(-8 - sw * 11, air ? -16 : -13), Offset(-7 - sw * 19, air ? -8 : -3.0 - max(0.0, -sw) * 7), 9, const Color(0xff2b3a44));
    _limb(c, const Offset(7, -26), Offset(10 + sw * 11, air ? -18 : -13), Offset(8 + sw * 19, air ? -3 : -3.0 - max(0.0, sw) * 7), 9, const Color(0xff3c505c));
    c.translate(0, -bob);
    // الدرع
    final tier = min(Save.armor, 8) / 8;
    final light = Color.lerp(const Color(0xff9fb4bc), const Color(0xffffe9a8), tier)!;
    final dark = Color.lerp(const Color(0xff33454f), const Color(0xff6e5018), tier)!;
    _shape(c, _poly([-15, -54, 15, -54, 13, -28, 0, -20, -13, -28]), light, dark);
    _shape(c, _poly([-13, -30, 13, -30, 15, -22, -15, -22]), const Color(0xff6a4a2c), const Color(0xff2c1c10), 1.5);
    c.drawLine(const Offset(0, -52), const Offset(0, -32), _line(dark, 2));
    c.drawLine(const Offset(5, -47), const Offset(10, -39), _line(_ink.withValues(alpha: .5), 1));
    // الخوذة
    _shape(c, Path()
      ..moveTo(-15, -56)
      ..quadraticBezierTo(-19, -86, 2, -87)
      ..quadraticBezierTo(21, -84, 17, -56)
      ..close(), light, dark);
    _shape(c, _poly([-2, -70, 18, -70, 17, -63, 6, -62, 6, -57, 1, -57, 1, -63, -2, -64]), _ink, _ink, 1);
    _glow(c, const Offset(11, -67), 8, const Color(0xff6ffff0), .9);
    _shape(c, Path()
      ..moveTo(2, -85)
      ..quadraticBezierTo(-10, -104, -30 - wave * .3, -88)
      ..quadraticBezierTo(-14, -92, -8, -80)
      ..close(), const Color(0xffe04848), const Color(0xff5a1020));
    for (final dx in [-10.0, 0.0, 10.0]) {
      c.drawCircle(Offset(dx, -76), 1.4, _fill(light));
    }
    _shape(c, _oval(-11, -51, 16, 13), light, dark);

    final metal = Color.lerp(const Color(0xffeaf6ff), const Color(0xff7dffe4), min(Save.sword, 8) / 8)!;
    if (h.shoot > 0) {
      _limb(c, const Offset(6, -48), const Offset(16, -45), const Offset(28, -47), 7, dark);
      c.drawArc(const Rect.fromLTWH(10, -74, 28, 54), -pi / 2, pi, false, _line(const Color(0xff9a6a34), 5));
      c.drawPath(Path()
        ..moveTo(24, -74)
        ..lineTo(12, -47)
        ..lineTo(24, -20), _line(Colors.white70, 1.2));
    } else {
      // زاوية السيف
      var a = .75 + sw * .15;
      var p = 0.0;
      if (h.atk > 0) {
        p = 1 - h.atk / h.atkLen;
        final e = Curves.easeOutCubic.transform(p);
        a = switch (h.combo) { 0 => -2.2 + e * 3.4, 1 => 1.5 - e * 3.2, _ => -2.9 + e * 4.4 };
      }
      if (h.spin > 0) a = g.time * 28;
      if (h.block) a = -1.3;
      if (h.atk > 0 || h.spin > 0) {
        final rect = Rect.fromCircle(center: const Offset(6, -42), radius: h.spin > 0 ? 96 : (h.combo == 2 ? 70 : 58));
        final start = h.combo == 0 ? -2.2 : (h.combo == 1 ? a : -2.9);
        final sweep = h.spin > 0 ? pi * 2 : (a - start).abs().clamp(0.0, 2.6);
        c.drawArc(rect, h.spin > 0 ? 0 : (h.combo == 1 ? start : a - sweep), sweep, false,
            _line(metal.withValues(alpha: .65 * (1 - p * .6)), 13)..blendMode = BlendMode.plus);
      }
      final hand = Offset(6 + cos(a) * 17, -42 + sin(a) * 17);
      _limb(c, const Offset(6, -49), Offset(8 + cos(a) * 6, -39 + sin(a) * 6), hand, 7, dark);
      c.save();
      c.translate(hand.dx, hand.dy);
      c.rotate(a);
      _shape(c, _poly([5, -4, 40, -4, 50, 0, 40, 4, 5, 4]), metal, const Color(0xff5d7884), 2);
      _shape(c, Path()..addRect(const Rect.fromLTWH(1, -9, 5, 18)), const Color(0xffffd77a), const Color(0xff7a5414), 1.5);
      c.drawLine(const Offset(-7, 0), const Offset(1, 0), _line(const Color(0xff5a3a20), 5));
      _glow(c, const Offset(30, 0), 14.0 + Save.sword * 2, metal, .25);
      c.restore();
    }
    if (h.block) {
      _shape(c, _poly([20, -70, 38, -66, 37, -32, 28, -17, 19, -32]), light, dark, 3);
      c.drawCircle(const Offset(28, -46), 6, _fill(const Color(0xff2fd0b0)));
      _glow(c, const Offset(28, -46), 34, const Color(0xff4fe8ff), .35);
    } else if (h.shoot == 0) {
      _shape(c, _oval(-14, -39, 18, 24), const Color(0xff5d7480), const Color(0xff1d2c36));
      c.drawCircle(const Offset(-14, -39), 3.5, _fill(const Color(0xffc9a04a)));
    }
    if (h.flash > 0) _glow(c, const Offset(0, -44), 55, Colors.red, h.flash * 4);
    c.restore();
    c.restore();
  }

  void _foe(Canvas c, Foe f, double t) {
    final fade = f.dead ? (1 - (f.t - .7)).clamp(0.0, 1.0) : 1.0;
    if (fade <= 0) return;
    _shadow(c, f.x, f.y, f.w * 1.4 * fade);
    c.save();
    c.translate(f.x, f.y);
    c.scale(f.dir.toDouble(), 1);
    if (fade < 1) c.saveLayer(Rect.fromLTRB(-260, -320, 260, 60), _fill(Color.fromRGBO(255, 255, 255, fade)));
    // حركة الجسم: تحضير الهجوم، الانقضاض، التأثر
    var lunge = 0.0, tilt = 0.0;
    if (f.st == St.windup) {
      lunge = -min(1.0, f.t * 4) * 12;
      tilt = -.12 * min(1.0, f.t * 4);
    } else if (f.st == St.attack) {
      lunge = sin(min(1.0, f.t / .4) * pi) * f.w * .22;
      tilt = .18 * sin(min(1.0, f.t / .4) * pi);
    } else if (f.st == St.hurt) {
      lunge = -8;
      tilt = -.16;
    }
    final death = f.dead ? Curves.easeIn.transform(min(1.0, f.t * 2)) : 0.0;
    final walk = sin(f.anim * 9);
    final swing = f.st == St.windup ? -min(1.0, f.t * 3) : (f.st == St.attack ? min(1.0, f.t * 8) : 0.0);
    switch (f.kind) {
      case Kind.imp:
        c.scale(1 + death * .5, 1 - death * .8);
        c.translate(lunge, 0);
        c.rotate(tilt);
        _imp(c, walk, swing, t);
      case Kind.spider:
        if (f.dead) {
          c.translate(0, -30 * death);
          c.scale(1, 1 - 2 * death * .8);
        }
        c.translate(lunge, f.st == St.attack ? -sin(min(1.0, f.t / .4) * pi) * 24 : 0);
        _spider(c, walk, t, f.st == St.windup);
      case Kind.brute:
      case Kind.boss:
        c.rotate(death * -pi / 2.1);
        c.translate(lunge, -death * 20);
        c.rotate(tilt);
        if (f.kind == Kind.boss) c.scale(1.65);
        _brute(c, walk, swing, t, f.kind == Kind.boss);
      case Kind.bone:
        c.translate(lunge, 0);
        _bone(c, walk, swing, t, death);
    }
    if (f.flash > 0) _glow(c, Offset(0, -f.h * .4), f.w * .6, Colors.white, min(1.0, f.flash * 5));
    if (fade < 1) c.restore();
    c.restore();
    if (!f.dead && f.stun > 0) {
      for (var i = 0; i < 3; i++) {
        _glow(c, Offset(f.x + cos(t * 7 + i * 2.1) * 22, f.y - f.h - 10 + sin(t * 7 + i * 2.1) * 5), 9, Colors.yellow, .9);
      }
    }
    if (!f.dead && f.st == St.windup) _glow(c, Offset(f.x, f.y - f.h - 16), 18, Colors.redAccent, .9);
    if (!f.dead && f.kind != Kind.boss && f.hp < f.maxHp) {
      final r = Rect.fromLTWH(f.x - 28, f.y - f.h - 14, 56, 6);
      c.drawRect(r.inflate(1.5), _fill(_ink));
      c.drawRect(Rect.fromLTWH(r.left, r.top, 56 * f.hp / f.maxHp, 6), _fill(const Color(0xffe23b3b)));
    }
  }

  void _imp(Canvas c, double walk, double swing, double t) {
    const a = Color(0xff6fd08a), b = Color(0xff15462f);
    _limb(c, const Offset(-7, -18), Offset(-12 - walk * 6, -9), Offset(-8 - walk * 10, -2), 6, b);
    _limb(c, const Offset(8, -18), Offset(13 + walk * 6, -9), Offset(10 + walk * 10, -2), 6, b);
    _shape(c, _oval(0, -26, 30, 28), a, b);
    _shape(c, _poly([-14, -50, -34, -66, -10, -60]), a, b);
    _shape(c, _poly([14, -50, 30, -70, 8, -62]), a, b);
    _shape(c, _oval(3, -47, 34, 28), a, b);
    _glow(c, const Offset(8, -50), 9, Colors.yellow, .9);
    _glow(c, const Offset(18, -50), 7, Colors.yellow, .9);
    _shape(c, _poly([4, -41, 19, -42, 15, -35, 7, -35]), _ink, _ink, 1);
    c.drawPath(_poly([7, -41, 10, -36, 12, -41]), _fill(Colors.white));
    final h = Offset(21 + swing * 12, -28 + swing * 8);
    _limb(c, const Offset(6, -30), const Offset(15, -22), h, 5, a);
    _shape(c, _poly([h.dx, h.dy, h.dx + 20, h.dy - 14, h.dx + 8, h.dy + 3]), Colors.white, const Color(0xff6a7a80), 1.5);
  }

  void _spider(Canvas c, double walk, double t, bool raise) {
    for (var i = 0; i < 4; i++) {
      final s = i.isEven ? walk : -walk;
      final x = -24.0 + i * 15;
      _limb(c, Offset(x * .4, -22), Offset(x * 1.5 - 5, -48 - s * 4), Offset(x * 2 + s * 6, raise && i == 3 ? -40 : -1), 4, const Color(0xff1d3a48));
    }
    _shape(c, _oval(-14, -27, 42, 36), const Color(0xff3d6c7c), const Color(0xff0a1a24));
    _shape(c, _poly([-18, -43, -12, -56, -8, -42]), const Color(0xffcfd8c8), const Color(0xff5a6050), 1.5);
    c.drawPath(_poly([-22, -33, -8, -27, -22, -19, -16, -27]), _fill(const Color(0xff49ffc0)));
    _shape(c, _oval(14, -24, 28, 24), const Color(0xff34596a), const Color(0xff0a1a24));
    for (final o in const [Offset(18, -29), Offset(25, -27), Offset(15, -23), Offset(23, -21)]) {
      _glow(c, o, 5, Colors.redAccent, 1);
    }
    c.drawPath(_poly([20, -15, 23, -4, 25, -15]), _fill(Colors.white));
    c.drawPath(_poly([27, -16, 32, -6, 31, -18]), _fill(Colors.white));
  }

  void _spike(Canvas c, double x, double y, double dx, double dy) {
    _shape(c, _poly([x - 8, y, x + dx, y + dy, x + 8, y + 3]), const Color(0xfffff3d8), const Color(0xff8a7654), 2);
  }

  void _brute(Canvas c, double walk, double swing, double t, bool boss) {
    final a = boss ? const Color(0xffd8402c) : const Color(0xffe8543a);
    final b = boss ? const Color(0xff3c0610) : const Color(0xff5c0e12);
    final br = sin(t * 3) * 2;
    if (boss) _glow(c, const Offset(0, -75), 100, Colors.deepOrange, .22);
    _limb(c, const Offset(-20, -45), Offset(-30 - walk * 9, -24), Offset(-26 - walk * 16, -6), 20, b);
    _limb(c, const Offset(-14, -80), Offset(-48, -62), Offset(-44, -32 + walk * 5), 17, b);
    _limb(c, const Offset(18, -45), Offset(28 + walk * 9, -24), Offset(24 + walk * 16, -6), 21, a);
    for (var i = 0; i < 5; i++) {
      _spike(c, -42.0 + i * 11, -80 - i * 10 - br, -20.0 + i * 2, -24);
    }
    _shape(c, Path()
      ..moveTo(-30, -35)
      ..cubicTo(-70, -70, -45, -128 - br, 5, -122 - br)
      ..cubicTo(52, -118, 56, -75, 36, -40)
      ..quadraticBezierTo(4, -24, -30, -35)
      ..close(), a, b, 3.5);
    for (var i = 0; i < 4; i++) {
      c.drawArc(Rect.fromLTWH(-8, -84.0 + i * 11, 38, 16), .3, 2.2, false, _line(const Color(0xffe8d9b8), 3.5));
    }
    c.drawLine(const Offset(-32, -92), const Offset(-10, -70), _line(_ink.withValues(alpha: .55), 2));
    // الرأس
    _shape(c, _oval(30, -104 - br, 54, 48), a, b, 3);
    _shape(c, Path()
      ..moveTo(16, -122)
      ..quadraticBezierTo(-4, -148, 14, -166)
      ..quadraticBezierTo(12, -142, 30, -127)
      ..close(), const Color(0xfffff0cc), const Color(0xff6e5a3a));
    _shape(c, Path()
      ..moveTo(40, -125)
      ..quadraticBezierTo(70, -138, 62, -168)
      ..quadraticBezierTo(58, -145, 32, -128)
      ..close(), const Color(0xfffff0cc), const Color(0xff6e5a3a));
    _glow(c, const Offset(36, -111), 13, Colors.amber, 1);
    _glow(c, const Offset(51, -109), 10, Colors.amber, 1);
    c.drawLine(const Offset(26, -122), const Offset(44, -112), _line(_ink, 4));
    final open = swing.abs() * 7;
    _shape(c, _poly([22, -98, 56, -100, 53, -84 + open, 30, -82 + open]), const Color(0xff2a0206), _ink);
    for (var i = 0; i < 4; i++) {
      c.drawPath(_poly([24.0 + i * 8, -98, 28.0 + i * 8, -89, 31.0 + i * 8, -99]), _fill(const Color(0xfffff6e0)));
    }
    c.drawPath(_poly([30, -82 + open, 33, -97 + open, 38, -82 + open]), _fill(const Color(0xfffff6e0)));
    c.drawPath(_poly([45, -83 + open, 51, -98 + open, 52, -84 + open]), _fill(const Color(0xfffff6e0)));
    // الذراع الأمامية
    final hand = swing < 0 ? Offset(30 + swing * 25, -40 + swing * 100) : Offset(46 + swing * 30, -38 + swing * 18);
    final elbow = Offset((14 + hand.dx) / 2 + 16, (-80 + hand.dy) / 2);
    _limb(c, const Offset(8, -86), elbow, hand, 22, a);
    _spike(c, elbow.dx, elbow.dy - 8, 14, -20);
    _shape(c, _oval(hand.dx, hand.dy, 32, 28), a, b, 3);
    for (var i = 0; i < 3; i++) {
      _spike(c, hand.dx + 6, hand.dy - 8 + i * 8, 22, 4);
    }
    _shape(c, _oval(6, -92, 32, 26), const Color(0xffd9cba8), const Color(0xff6e5a3a));
    _spike(c, 2, -102, -6, -24);
    _spike(c, 14, -101, 8, -20);
  }

  void _bone(Canvas c, double walk, double swing, double t, double death) {
    const a = Color(0xfff0ead2), b = Color(0xff6c705e);
    // تتناثر العظام عند الموت
    Offset p(double x, double y, int i) => Offset(x + death * ((i % 5) - 2) * 18, y + (-9 - y) * death);
    for (var i = 0; i < 7; i++) {
      final o = p(-30 - i * 10.0, -42 - sin(t * 4 + i * .7) * 6 + i * 3, i);
      _shape(c, _oval(o.dx, o.dy, 17 - i * 1.5, 14.0 - i), a, b, 1.5);
    }
    for (var i = 0; i < 2; i++) {
      final x = -18.0 + i * 34, s = i == 0 ? walk : -walk;
      _limb(c, p(x, -45, i), p(x - 12 + s * 8, -25, i + 1), p(x + s * 14, -3, i + 2), 7, a);
    }
    final flap = sin(t * 4) * 12;
    final wing = [p(-8, -70, 1), p(-34, -125 - flap, 3), p(-74, -112 - flap, 0)];
    c.drawPath(
        _poly([wing[0].dx, wing[0].dy, wing[1].dx, wing[1].dy, wing[2].dx, wing[2].dy, -52, -84, -42, -92, -30, -68]),
        _fill(const Color(0xff1f8a78).withValues(alpha: .6 * (1 - death))));
    _limb(c, wing[0], wing[1], wing[2], 5, a);
    _limb(c, p(-30, -46, 2), p(-6, -66, 3), p(18, -64, 4), 9, a);
    for (var i = 0; i < 5; i++) {
      final x = -22.0 + i * 10;
      c.drawArc(Rect.fromLTWH(x - 6 + death * i * 6, -64 + death * 50, 20, 34), -.2, 2.6, false, _line(a, 4));
    }
    _glow(c, p(2, -48, 0), 28, const Color(0xff35f2c0), .8 * (1 - death));
    final head = p(48 + swing * 10, -104 - swing * 6, 4);
    _limb(c, p(18, -64, 4), p(38, -76, 1), head, 8, a);
    final h = head.dx, v = head.dy, jaw = swing.abs() * 12;
    _shape(c, _poly([h - 14, v - 12, h + 8, v - 16, h + 38, v - 2, h + 34, v + 5, h - 8, v + 6]), a, b);
    _shape(c, _poly([h - 8, v + 8, h + 30, v + 8 + jaw, h + 26, v + 15 + jaw, h - 6, v + 16]), a, b);
    _shape(c, _poly([h - 8, v - 12, h - 34, v - 32, h + 2, v - 15]), a, b, 1.5);
    for (var i = 0; i < 4; i++) {
      c.drawPath(_poly([h + 6 + i * 7, v + 3, h + 9 + i * 7, v + 11, h + 12 + i * 7, v + 3]), _fill(a));
    }
    c.drawCircle(Offset(h + 2, v - 5), 6, _fill(_ink));
    _glow(c, Offset(h + 3, v - 5), 11, const Color(0xff4affd0), 1 - death);
    if (swing < 0) _glow(c, Offset(h + 34, v + 8), -swing * 30, Colors.orange, .9);
  }
}
