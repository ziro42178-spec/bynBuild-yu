import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'art.dart';
import 'audio.dart';
import 'game.dart';

const teal = Color(0xff35f2c0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  try {
    await Save.load();
  } catch (_) {
    // إذا تعذّر تحميل الحفظ تبدأ اللعبة من جديد
  }
  runApp(const App());
  Sfx.init();
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => _AppState();
}

class _AppState extends State<App> {
  late final AppLifecycleListener _life;
  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: Sfx.stopMusic, onShow: Sfx.startMusic);
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'زنزانة الظلام',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, colorSchemeSeed: teal, scaffoldBackgroundColor: const Color(0xff07141c)),
        builder: (_, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Menu(),
      );
}

BoxDecoration panel([Color border = teal]) => BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xee173540), Color(0xee07131a)]),
      border: Border.all(color: border.withValues(alpha: .7), width: 2),
      borderRadius: BorderRadius.circular(14),
      boxShadow: [BoxShadow(color: border.withValues(alpha: .25), blurRadius: 14)],
    );

Widget btn(String text, VoidCallback? onTap, {double width = 220}) => Padding(
      padding: const EdgeInsets.all(5),
      child: Opacity(
        opacity: onTap == null ? .4 : 1,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: width,
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
            decoration: panel(),
            child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );

class Menu extends StatefulWidget {
  const Menu({super.key});
  @override
  State<Menu> createState() => _MenuState();
}

class _MenuState extends State<Menu> {
  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: RadialGradient(radius: 1.1, colors: [Color(0xff145a55), Color(0xff08212b), Color(0xff02070a)])),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  const Text('DARK DUNGEON', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 6, color: teal, shadows: [Shadow(color: teal, blurRadius: 24)])),
                  const Text('زنزانة الظلام', style: TextStyle(fontSize: 22, color: Colors.white70)),
                  const SizedBox(height: 6),
                  Text('🪙 ${Save.coins}    ⭐ المستوى ${Save.level}    XP ${Save.xp}'),
                  const SizedBox(height: 10),
                  Wrap(alignment: WrapAlignment.center, children: [
                    for (var i = 0; i < stages.length; i++)
                      btn(i <= Save.unlocked ? '${i + 1}. ${stages[i].name}' : '🔒 ${stages[i].name}', i <= Save.unlocked ? () => _open(Play(i)) : null),
                  ]),
                  const SizedBox(height: 8),
                  Wrap(alignment: WrapAlignment.center, children: [
                    btn('⚒ التطوير والقدرات', () => _open(const Shop())),
                    btn(Sfx.enabled ? '🔊 الصوت يعمل' : '🔇 الصوت متوقف', () {
                      setState(() => Sfx.enabled = !Sfx.enabled);
                      Sfx.enabled ? Sfx.startMusic() : Sfx.stopMusic();
                      Save.store();
                    }),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );
}

class Shop extends StatefulWidget {
  const Shop({super.key});
  @override
  State<Shop> createState() => _ShopState();
}

class _ShopState extends State<Shop> {
  void _buy(int cost, VoidCallback apply) {
    setState(() {
      Save.coins -= cost;
      apply();
    });
    Save.store();
    Sfx.play('coin');
  }

  Widget _row(String title, String info, String action, VoidCallback? onTap) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: panel(),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text(info, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
          btn(action, onTap, width: 140),
        ]),
      );

  Widget _upgrade(String name, String info, int lvl, VoidCallback apply) {
    final cost = 60 + lvl * 70, max = lvl >= 8;
    return _row('$name  ($lvl/8)', info, max ? 'الحد الأقصى' : '🪙 $cost', !max && Save.coins >= cost ? () => _buy(cost, apply) : null);
  }

  Widget _ability(String id, String name, String info, int cost, int level) {
    final owned = Save.abilities.contains(id);
    final locked = Save.level < level;
    return _row(name, info, owned ? '✅ مفتوحة' : (locked ? '🔒 مستوى $level' : '🪙 $cost'),
        !owned && !locked && Save.coins >= cost ? () => _buy(cost, () => Save.abilities.add(id)) : null);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('التطوير  •  🪙 ${Save.coins}  •  ⭐ ${Save.level}')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(padding: const EdgeInsets.all(12), children: [
                _upgrade('⚔ السيف', 'ضرر أعلى بالسيف', Save.sword, () => Save.sword++),
                _upgrade('🛡 الدرع', 'صحة أكبر وضرر مستلم أقل', Save.armor, () => Save.armor++),
                _upgrade('🏹 القوس', 'سهام أقوى', Save.bow, () => Save.bow++),
                _ability('jump', 'القفزة المزدوجة', 'اقفز مرة ثانية في الهواء', 120, 2),
                _ability('spin', 'الإعصار الفولاذي', 'ضربة دائرية قوية لكل من حولك', 260, 3),
                _ability('arrows', 'الرمية الثلاثية', 'ثلاثة سهام دفعة واحدة', 400, 4),
              ]),
            ),
          ),
        ),
      );
}

class Play extends StatefulWidget {
  final int index;
  const Play(this.index, {super.key});
  @override
  State<Play> createState() => _PlayState();
}

class _PlayState extends State<Play> with SingleTickerProviderStateMixin {
  late final Game g = Game(widget.index);
  late final Scenery scene = Scenery(widget.index, g.ledges);
  late final Ticker ticker;
  late final AppLifecycleListener life;
  Duration last = Duration.zero;
  int? movePointer;

  @override
  void initState() {
    super.initState();
    ticker = createTicker((now) {
      final dt = min((now - last).inMicroseconds / 1e6, 1 / 30);
      last = now;
      g.update(dt);
    })..start();
    life = AppLifecycleListener(onInactive: () => _pause(true));
  }

  @override
  void dispose() {
    ticker.dispose();
    life.dispose();
    scene.dispose();
    g.dispose();
    Save.store();
    super.dispose();
  }

  void _pause(bool v) {
    if (g.over) return;
    g.paused = v;
    g.move = 0;
    g.setBlock(false);
    movePointer = null;
    setState(() {});
  }

  void _goto(int i) => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Play(i)));

  Widget _key(String icon, String label, VoidCallback down, {VoidCallback? up, double size = 62, double cool = 0}) => Listener(
        onPointerDown: (_) => down(),
        onPointerUp: (_) => up?.call(),
        onPointerCancel: (_) => up?.call(),
        child: Container(
          width: size,
          height: size,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: cool > 0 ? const Color(0x99222222) : const Color(0x9912313a),
            border: Border.all(color: teal.withValues(alpha: cool > 0 ? .2 : .75), width: 2),
          ),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(icon, style: TextStyle(fontSize: size * .3)),
            Text(label, style: TextStyle(fontSize: size * .15, fontWeight: FontWeight.bold)),
          ]),
        ),
      );

  Widget _movePad() {
    void aim(PointerEvent e) => g.move = e.localPosition.dx < 85 ? -1 : 1;
    void end(PointerEvent e) {
      if (e.pointer != movePointer) return;
      movePointer = null;
      g.move = 0;
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        movePointer = e.pointer;
        aim(e);
      },
      onPointerMove: (e) {
        if (e.pointer == movePointer) aim(e);
      },
      onPointerUp: end,
      onPointerCancel: end,
      child: Container(
        width: 170,
        height: 80,
        decoration: BoxDecoration(color: const Color(0x7712313a), borderRadius: BorderRadius.circular(40), border: Border.all(color: teal.withValues(alpha: .6), width: 2)),
        child: const Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [Text('◀', style: TextStyle(fontSize: 32)), Text('▶', style: TextStyle(fontSize: 32))]),
      ),
    );
  }

  Widget _bar(double v, Color color, double width) => Container(
        width: width,
        height: 14,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xff8a7644))),
        child: FractionallySizedBox(
          alignment: Alignment.centerRight,
          widthFactor: v.clamp(0.0, 1.0),
          child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6))),
        ),
      );

  Widget _hud() {
    final boss = g.bossFoe;
    final spin = Save.abilities.contains('spin');
    return Stack(children: [
      Positioned(
        top: 8,
        right: 10,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: panel(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('❤ ${g.hero.hp.ceil()} / ${g.hero.maxHp.round()}', style: const TextStyle(fontSize: 12)),
            _bar(g.hero.hp / g.hero.maxHp, const Color(0xffe0463c), 180),
            const SizedBox(height: 4),
            Text('🪙 ${Save.coins}   ⭐ ${Save.level}   👹 ${g.remaining}', style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
      Positioned(top: 8, left: 10, child: _key('⏸', 'إيقاف', () => _pause(true), size: 48)),
      Positioned(
        top: 10,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Column(children: [
            Text(boss != null ? 'الزعيم العملاق' : g.stage.name, style: const TextStyle(fontWeight: FontWeight.bold, shadows: [Shadow(blurRadius: 6)])),
            if (boss != null) _bar(boss.hp / boss.maxHp, const Color(0xffff7a1f), 260),
            if (g.remaining == 0 && !g.over) const Text('البوابة مفتوحة! توجّه يميناً ▶', style: TextStyle(color: teal)),
          ]),
        ),
      ),
      Positioned(
        bottom: 12,
        left: 12,
        right: 12,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _movePad(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(children: [
                if (spin) _key('🌀', 'إعصار', g.special, size: 56, cool: g.hero.spinCool),
                _key('🏹', 'قوس', g.fire, size: 56, cool: g.hero.bowCool),
                _key('⤴', 'قفز', g.jump),
              ]),
              Row(children: [
                _key('💨', 'تفادي', g.dodge, size: 56, cool: g.hero.rollCool),
                _key('🛡', 'دفاع', () => g.setBlock(true), up: () => g.setBlock(false)),
                _key('⚔', 'هجوم', g.attack, size: 76),
              ]),
            ]),
          ]),
        ),
      ),
      if (g.paused || (g.over && g.endT > 1))
        Positioned.fill(
          child: Container(
            color: Colors.black54,
            alignment: Alignment.center,
            child: SingleChildScrollView(
              child: Column(children: [
                Text(g.paused ? 'إيقاف مؤقت' : (g.won ? (g.index == stages.length - 1 ? '🏆 هزمت الزعيم وأنهيت اللعبة!' : '✨ اكتملت المرحلة') : '💀 سقط المحارب'),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: teal)),
                if (g.over) Text('غنيمتك: 🪙 ${g.earnedCoins}   XP ${g.earnedXp}'),
                const SizedBox(height: 10),
                if (g.paused) btn('متابعة', () => _pause(false)),
                if (g.won && g.index < stages.length - 1) btn('المرحلة التالية', () => _goto(g.index + 1)),
                btn('إعادة المرحلة', () => _goto(g.index)),
                btn('القائمة الرئيسية', () => Navigator.pop(context)),
              ]),
            ),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: g.paused || g.over,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _pause(true);
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: GamePainter(g, scene)))),
            Positioned.fill(child: SafeArea(child: ListenableBuilder(listenable: g, builder: (_, __) => _hud()))),
          ]),
        ),
      );
}
