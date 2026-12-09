import 'dart:math';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio.dart';

const ground = 440.0;
const viewH = 540.0;

class Save {
  static late SharedPreferences _p;
  static int coins = 0, xp = 0, sword = 0, armor = 0, bow = 0, unlocked = 0;
  static final abilities = <String>{};
  static int get level => 1 + sqrt(xp / 60).floor();

  static Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    coins = _p.getInt('coins') ?? 0;
    xp = _p.getInt('xp') ?? 0;
    sword = _p.getInt('sword') ?? 0;
    armor = _p.getInt('armor') ?? 0;
    bow = _p.getInt('bow') ?? 0;
    unlocked = _p.getInt('unlocked') ?? 0;
    abilities.addAll(_p.getStringList('abilities') ?? []);
    Sfx.enabled = _p.getBool('sound') ?? true;
  }

  static Future<void> store() async {
    await _p.setInt('coins', coins);
    await _p.setInt('xp', xp);
    await _p.setInt('sword', sword);
    await _p.setInt('armor', armor);
    await _p.setInt('bow', bow);
    await _p.setInt('unlocked', unlocked);
    await _p.setStringList('abilities', abilities.toList());
    await _p.setBool('sound', Sfx.enabled);
  }
}

enum Kind { imp, spider, brute, bone, boss }

enum St { walk, windup, attack, hurt, dead }

class Stage {
  final String name;
  final double length;
  final Color wall, deep, glow;
  final List<(Kind, double)> foes;
  const Stage(this.name, this.length, this.wall, this.deep, this.glow, this.foes);
}

const stages = [
  Stage('زنزانة الحجارة', 2800, Color(0xff294a55), Color(0xff07141c), Color(0xff35f2c0), [
    (Kind.imp, 700), (Kind.imp, 1100), (Kind.spider, 1500), (Kind.imp, 1900), (Kind.brute, 2400)
  ]),
  Stage('كهف الوحوش', 3400, Color(0xff1f4a45), Color(0xff04130f), Color(0xff55ffa0), [
    (Kind.spider, 600), (Kind.spider, 850), (Kind.imp, 1300), (Kind.bone, 1800), (Kind.spider, 2200),
    (Kind.brute, 2600), (Kind.bone, 3050)
  ]),
  Stage('قلعة الظلام', 3900, Color(0xff2b3558), Color(0xff080a1a), Color(0xff4fb8ff), [
    (Kind.imp, 600), (Kind.imp, 700), (Kind.brute, 1200), (Kind.bone, 1700), (Kind.spider, 2100),
    (Kind.brute, 2600), (Kind.bone, 3000), (Kind.brute, 3500)
  ]),
  Stage('عرين الزعيم العملاق', 2400, Color(0xff3a3140), Color(0xff12060c), Color(0xff3dffd0), [
    (Kind.imp, 600), (Kind.bone, 950), (Kind.boss, 1800)
  ]),
];

class Foe {
  final Kind kind;
  double x, y = ground;
  late double hp, maxHp, w, h, speed, dmg, reach;
  late int coins, xp;
  St st = St.walk;
  double t = 0, anim = 0, cool = 1, flash = 0, stun = 0;
  int dir = -1, move = 0;
  bool struck = false, seen = false;

  Foe(this.kind, this.x, int stage) {
    final (a, b, c, d, e, f, g, k) = switch (kind) {
      Kind.imp => (40.0, 40.0, 60.0, 85.0, 9.0, 48.0, 8, 12),
      Kind.spider => (30.0, 70.0, 58.0, 120.0, 7.0, 52.0, 7, 10),
      Kind.brute => (150.0, 100.0, 140.0, 48.0, 22.0, 90.0, 30, 40),
      Kind.bone => (100.0, 120.0, 120.0, 55.0, 15.0, 330.0, 25, 35),
      Kind.boss => (700.0, 170.0, 230.0, 55.0, 28.0, 130.0, 300, 300),
    };
    final mult = kind == Kind.boss ? 1.0 : 1 + stage * .25;
    maxHp = hp = a * mult;
    w = b;
    h = c;
    speed = d;
    dmg = e * (1 + stage * .15);
    reach = f;
    coins = g;
    xp = k;
  }
  bool get dead => st == St.dead;
  void go(St s) {
    st = s;
    t = 0;
    struck = false;
  }
}

class Spark {
  double x, y, vx, vy, life, size;
  final double max;
  final Color color;
  final double gravity;
  Spark(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color, [this.gravity = 600]) : max = life;
}

class Shot {
  double x, y, vx, life = 2.5;
  final int type; // 0 سهم، 1 نار، 2 موجة أرضية
  final bool mine;
  final double dmg;
  Shot(this.x, this.y, this.vx, this.type, this.mine, this.dmg);
}

class Pop {
  double x, y, life = .8;
  final String text;
  final Color color;
  Pop(this.x, this.y, this.text, this.color);
}

class Item {
  double x, y;
  final bool chest;
  bool taken = false;
  Item(this.x, this.y, this.chest);
}

class Knight {
  double x = 120, y = ground, vx = 0, vy = 0;
  int dir = 1, combo = 0, jumps = 0;
  double hp = 100, maxHp = 100;
  double atk = 0, atkLen = .3, roll = 0, rollCool = 0, shoot = 0, bowCool = 0;
  double spin = 0, spinCool = 0, inv = 0, blockT = 0, anim = 0, step = 0, comboT = 0, flash = 0;
  bool block = false, grounded = true;
  final hitSet = <Foe>{};
}

class Game extends ChangeNotifier {
  final int index;
  final Stage stage;
  final hero = Knight();
  final foes = <Foe>[];
  final sparks = <Spark>[];
  final shots = <Shot>[];
  final pops = <Pop>[];
  final items = <Item>[];
  final ledges = <Rect>[];
  final _r = Random();
  double time = 0, cam = 0, viewW = 960, shake = 0, freeze = 0, endT = 0;
  int move = 0, earnedCoins = 0, earnedXp = 0;
  bool paused = false, won = false, lost = false;

  Game(this.index) : stage = stages[index] {
    hero.maxHp = hero.hp = 100.0 + 25 * Save.armor;
    for (final (k, x) in stage.foes) {
      foes.add(Foe(k, x, index));
    }
    for (var x = 420.0; x < stage.length - 500; x += 920) {
      ledges.add(Rect.fromLTWH(x, 340, 150, 22));
      ledges.add(Rect.fromLTWH(x + 190, 255, 120, 22));
      items.add(Item(x + 250, 255, true));
    }
  }

  int get remaining => foes.where((f) => !f.dead).length;
  bool get over => won || lost;
  Foe? get bossFoe {
    for (final f in foes) {
      if (f.kind == Kind.boss && f.seen && !f.dead) return f;
    }
    return null;
  }

  void jump() {
    final h = hero;
    if (paused || over || h.roll > 0) return;
    final maxJumps = Save.abilities.contains('jump') ? 2 : 1;
    if (h.grounded || (h.jumps < maxJumps && maxJumps > 1)) {
      h.jumps = h.grounded ? 1 : maxJumps;
      h.vy = -640;
      h.grounded = false;
      _burst(h.x, h.y, const Color(0xff8fa3a8), 6, 90);
      Sfx.play('jump', .5);
    }
  }

  void attack() {
    final h = hero;
    if (paused || over || h.roll > 0 || h.block || h.atk > .08 || h.spin > 0) return;
    h.combo = h.comboT > 0 ? (h.combo + 1) % 3 : 0;
    h.atkLen = h.combo == 2 ? .42 : .28;
    h.atk = h.atkLen;
    h.comboT = .65;
    h.shoot = 0;
    h.hitSet.clear();
    Sfx.play('swing', .6);
  }

  void dodge() {
    final h = hero;
    if (paused || over || h.rollCool > 0) return;
    if (move != 0) h.dir = move;
    h.roll = .38;
    h.rollCool = .85;
    h.inv = .42;
    h.atk = 0;
    Sfx.play('swing', .4);
  }

  void fire() {
    final h = hero;
    if (paused || over || h.bowCool > 0 || h.roll > 0 || h.block) return;
    h.bowCool = .75;
    h.shoot = .3;
    h.atk = 0;
    final d = 12.0 + 6 * Save.bow;
    final n = Save.abilities.contains('arrows') ? 3 : 1;
    for (var i = 0; i < n; i++) {
      shots.add(Shot(h.x + h.dir * 30, h.y - 48 - i * 14, h.dir * (760.0 - i * 40), 0, true, d));
    }
    Sfx.play('arrow');
  }

  void special() {
    final h = hero;
    if (paused || over || h.spinCool > 0 || !Save.abilities.contains('spin')) return;
    h.spin = .55;
    h.spinCool = 5;
    h.inv = .55;
    h.hitSet.clear();
    Sfx.play('fire');
  }

  void setBlock(bool v) {
    if (v && !hero.block) hero.blockT = 0;
    hero.block = v;
  }

  void _burst(double x, double y, Color c, int n, double power, [double g = 600]) {
    for (var i = 0; i < n; i++) {
      final a = _r.nextDouble() * pi * 2, s = power * (.3 + _r.nextDouble());
      sparks.add(Spark(x, y, cos(a) * s, sin(a) * s - power * .4, .25 + _r.nextDouble() * .4, 1.5 + _r.nextDouble() * 3, c, g));
    }
  }

  void _damageFoe(Foe f, double d, int from, bool heavy) {
    if (f.dead) return;
    f.hp -= d;
    f.flash = .15;
    f.seen = true;
    pops.add(Pop(f.x, f.y - f.h - 6, '${d.round()}', heavy ? const Color(0xffffd24a) : const Color(0xffffffff)));
    _burst(f.x - from * f.w * .25, f.y - f.h * .55,
        f.kind == Kind.bone ? const Color(0xffe8e0c8) : const Color(0xffff4a3d), heavy ? 22 : 10, 240);
    _burst(f.x - from * f.w * .35, f.y - f.h * .55, const Color(0xffffe28a), 5, 300);
    if (heavy) {
      shake = .22;
      freeze = .06;
    }
    Sfx.play('hit');
    if (f.hp <= 0) {
      f.go(St.dead);
      earnedCoins += f.coins;
      earnedXp += f.xp;
      Save.coins += f.coins;
      Save.xp += f.xp;
      pops.add(Pop(f.x, f.y - f.h - 30, '+${f.coins} 🪙  +${f.xp} XP', const Color(0xff7dffce)));
      _burst(f.x, f.y - f.h * .4, const Color(0xffffc83a), 18, 260);
      if (_r.nextDouble() < .35) items.add(Item(f.x, ground, false));
      Sfx.play('die');
      Sfx.play('coin', .5);
      Save.store();
    } else if (f.kind != Kind.boss && (heavy || f.kind == Kind.imp || f.kind == Kind.spider)) {
      f.go(St.hurt);
      f.x += from * 14;
    }
  }

  /// dir اتجاه حركة الضربة نحو اللاعب
  void _damageHero(double d, int dir, Foe? src) {
    final h = hero;
    if (h.inv > 0 || over) return;
    if (h.block && h.dir == -dir) {
      final parry = h.blockT < .22;
      _burst(h.x + h.dir * 28, h.y - 45, const Color(0xffffe9a0), parry ? 30 : 16, 330);
      Sfx.play('clang');
      shake = .14;
      h.x += dir * 14;
      h.inv = .25;
      if (parry) {
        pops.add(Pop(h.x, h.y - 100, 'صدّ مثالي!', const Color(0xffffe28a)));
        if (src != null && src.kind != Kind.boss) {
          src.stun = 1.3;
          src.go(St.hurt);
        }
        return;
      }
      d *= .2;
    } else {
      h.inv = .8;
      h.x += dir * 30;
      h.vy = -220;
      h.grounded = false;
      h.atk = 0;
      shake = d > 18 ? .3 : .15;
      _burst(h.x, h.y - 45, const Color(0xffff3b3b), 14, 220);
      Sfx.play('hurt');
    }
    d *= 1 - min(.5, Save.armor * .06);
    h.hp -= d;
    h.flash = .2;
    pops.add(Pop(h.x, h.y - 80, '-${d.round()}', const Color(0xffff6b6b)));
    if (h.hp <= 0) {
      h.hp = 0;
      lost = true;
      Save.store();
    }
  }

  void update(double dt) {
    if (paused) return;
    time += dt;
    if (freeze > 0) {
      freeze -= dt;
      notifyListeners();
      return;
    }
    shake = max(0, shake - dt);
    if (!over) _hero(dt);
    for (final f in foes) {
      _foe(f, dt);
    }
    _shots(dt);
    for (final s in sparks) {
      s.life -= dt;
      s.vy += s.gravity * dt;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
    }
    sparks.removeWhere((s) => s.life <= 0);
    for (final p in pops) {
      p.life -= dt;
      p.y -= 40 * dt;
    }
    pops.removeWhere((p) => p.life <= 0);
    if (over) endT += dt;
    final target = (hero.x - viewW * .45 + hero.dir * 50).clamp(0.0, max(0.0, stage.length - viewW));
    cam += (target - cam) * min(1.0, dt * 6);
    notifyListeners();
  }

  void _hero(double dt) {
    final h = hero;
    double dec(double v) => max(0, v - dt);
    h.rollCool = dec(h.rollCool);
    h.bowCool = dec(h.bowCool);
    h.spinCool = dec(h.spinCool);
    h.inv = dec(h.inv);
    h.shoot = dec(h.shoot);
    h.comboT = dec(h.comboT);
    h.flash = dec(h.flash);
    if (h.block) h.blockT += dt;

    if (h.roll > 0) {
      h.roll = dec(h.roll);
      h.vx = h.dir * 480;
    } else {
      if (move != 0 && h.atk == 0) h.dir = move;
      final speed = h.block ? 60.0 : (h.atk > 0 ? 70.0 : 230.0);
      h.vx = move * speed;
    }
    h.x = (h.x + h.vx * dt).clamp(30.0, stage.length - 30);

    final prevY = h.y;
    h.vy += 1600 * dt;
    h.y += h.vy * dt;
    final was = h.grounded;
    h.grounded = false;
    if (h.y >= ground) {
      h.y = ground;
      h.grounded = true;
    } else if (h.vy >= 0) {
      for (final l in ledges) {
        if (h.x > l.left - 10 && h.x < l.right + 10 && prevY <= l.top + 1 && h.y >= l.top) {
          h.y = l.top;
          h.grounded = true;
        }
      }
    }
    if (h.grounded) {
      if (!was && h.vy > 300) _burst(h.x, h.y, const Color(0xff8fa3a8), 8, 100);
      h.vy = 0;
      h.jumps = 0;
    }

    if (h.grounded && h.vx.abs() > 40 && h.roll == 0) {
      h.anim += dt * 11;
      h.step -= dt;
      if (h.step <= 0) {
        h.step = .29;
        Sfx.play('step', .45);
      }
    } else {
      h.anim += dt * 2;
    }

    final base = 18.0 + 8 * Save.sword;
    if (h.atk > 0) {
      h.atk = dec(h.atk);
      final p = 1 - h.atk / h.atkLen;
      if (p > .3 && p < .75) {
        final heavy = h.combo == 2;
        for (final f in foes) {
          final dx = (f.x - h.x) * h.dir;
          if (!f.dead && dx > -20 && dx < 70 + f.w / 2 && h.y > f.y - f.h - 10 && h.y - 90 < f.y && h.hitSet.add(f)) {
            _damageFoe(f, base * (heavy ? 1.8 : 1), h.dir, heavy);
          }
        }
      }
    }
    if (h.spin > 0) {
      h.spin = dec(h.spin);
      for (final f in foes) {
        if (!f.dead && (f.x - h.x).abs() < 120 + f.w / 2 && (f.y - h.y).abs() < 130 && h.hitSet.add(f)) {
          _damageFoe(f, base * 2.5, f.x >= h.x ? 1 : -1, true);
        }
      }
    }

    for (final i in items) {
      if (!i.taken && (i.x - h.x).abs() < 34 && (i.y - h.y).abs() < 30) {
        i.taken = true;
        if (i.chest) {
          final c = 40 + index * 20;
          Save.coins += c;
          earnedCoins += c;
          pops.add(Pop(i.x, i.y - 60, '+$c 🪙', const Color(0xffffd24a)));
          Save.store();
        } else {
          h.hp = min(h.maxHp, h.hp + h.maxHp * .25);
          pops.add(Pop(i.x, i.y - 60, '+❤', const Color(0xff7dff8a)));
        }
        _burst(i.x, i.y - 20, const Color(0xffffe28a), 18, 220);
        Sfx.play('coin');
      }
    }

    if (remaining == 0 && h.x > stage.length - 130) {
      won = true;
      Save.unlocked = max(Save.unlocked, min(stages.length - 1, index + 1));
      Save.store();
      Sfx.play('win');
    }
  }

  void _foe(Foe f, double dt) {
    f.t += dt;
    f.flash = max(0, f.flash - dt);
    if (f.dead) return;
    final h = hero;
    final dx = h.x - f.x, dist = dx.abs();
    if (!f.seen) {
      f.anim += dt;
      if (dist < 480) {
        f.seen = true;
        if (f.w > 90) Sfx.play('roar');
      }
      return;
    }
    f.cool = max(0, f.cool - dt);
    final rage = f.kind == Kind.boss && f.hp < f.maxHp / 2 ? 1.4 : 1.0;
    switch (f.st) {
      case St.walk:
        f.dir = dx >= 0 ? 1 : -1;
        final range = f.kind == Kind.boss && f.move != 0 ? 420.0 : f.reach;
        if (dist > range * .85) {
          f.x += f.dir * f.speed * rage * dt;
          f.anim += dt * rage;
        } else if (f.cool == 0 && !over) {
          f.go(St.windup);
          if (f.w > 90) Sfx.play('roar', .5);
        }
      case St.windup:
        final len = switch (f.kind) { Kind.imp => .35, Kind.spider => .3, Kind.brute => .65, Kind.bone => .6, Kind.boss => .75 };
        if (f.t >= len / rage) f.go(St.attack);
      case St.attack:
        final ranged = f.kind == Kind.bone || (f.kind == Kind.boss && f.move == 2);
        if (f.kind == Kind.spider) f.x += f.dir * 230 * dt;
        if (!f.struck && f.t > .1) {
          f.struck = true;
          if (ranged) {
            final n = f.kind == Kind.boss ? 3 : 1;
            for (var i = 0; i < n; i++) {
              shots.add(Shot(f.x + f.dir * f.w * .5, ground - 42 - i * 4, f.dir * (300.0 + i * 80), 1, false, f.dmg));
            }
            Sfx.play('fire');
          } else if (f.kind == Kind.boss && f.move == 1) {
            shots.add(Shot(f.x + 80, ground, 360, 2, false, f.dmg));
            shots.add(Shot(f.x - 80, ground, -360, 2, false, f.dmg));
            shake = .4;
            _burst(f.x + f.dir * 90, ground, const Color(0xff9aa5a8), 30, 300);
            Sfx.play('hit', 1);
          } else {
            Sfx.play('swing', .5);
            if (dx * f.dir > -30 && dx * f.dir < f.reach + 20 && h.y > ground - f.h * .75) {
              _damageHero(f.dmg, f.dir, f);
            }
            if (f.w > 90) {
              shake = .2;
              _burst(f.x + f.dir * f.reach * .8, ground, const Color(0xff9aa5a8), 14, 200);
            }
          }
        }
        if (f.st == St.attack && f.t > .4) {
          f.go(St.walk);
          f.cool = (f.kind == Kind.bone ? 1.8 : 1.1) / rage;
          if (f.kind == Kind.boss) f.move = _r.nextInt(3);
        }
      case St.hurt:
        f.stun = max(0, f.stun - dt);
        if (f.t > .22 && f.stun == 0) f.go(St.walk);
      case St.dead:
        break;
    }
    f.x = f.x.clamp(40.0, stage.length - 40);
  }

  void _shots(double dt) {
    for (final s in shots) {
      s.life -= dt;
      s.x += s.vx * dt;
      if (s.type != 0) _burst(s.x, s.type == 2 ? ground - 6 : s.y, stage.glow, 1, 60, -80);
      if (s.mine) {
        for (final f in foes) {
          if (!f.dead && (f.x - s.x).abs() < f.w * .45 && s.y > f.y - f.h && s.y < f.y) {
            _damageFoe(f, s.dmg, s.vx > 0 ? 1 : -1, false);
            s.life = 0;
            break;
          }
        }
      } else {
        final h = hero;
        final touch = (h.x - s.x).abs() < 24 && (s.type == 2 ? h.y > ground - 35 : (s.y > h.y - 85 && s.y < h.y));
        if (touch && h.inv == 0) {
          _damageHero(s.dmg, s.vx > 0 ? 1 : -1, null);
          s.life = 0;
        }
      }
    }
    shots.removeWhere((s) => s.life <= 0 || s.x < -50 || s.x > stage.length + 50);
  }
}
