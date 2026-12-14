// Small shared pieces: tiles, chapter icons, goal icons, buttons, the rules pictures.
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'logic.dart';
import 'strings.dart';
import 'theme.dart';

// ---------- one tile of the board ----------
class TileFace extends StatelessWidget {
  final Tile t;
  final double size;
  final bool selected, good, hint;
  const TileFace(this.t, this.size, {super.key, this.selected = false, this.good = false, this.hint = false});

  @override
  Widget build(BuildContext context) {
    final pad = EdgeInsets.fromLTRB(size * .055, size * .055, size * .055, size * .12);
    return Padding(padding: pad, child: LayoutBuilder(builder: (context, box) => _face(box.maxWidth)));
  }

  Widget _face(double w) {
    switch (t.t) {
      case Kind.stone:
        final dark = t.hp >= 2;
        return Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF7D8693) : const Color(0xFFA7AFBA),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(15), topRight: Radius.circular(19), bottomLeft: Radius.circular(17), bottomRight: Radius.circular(13)),
            boxShadow: [BoxShadow(color: dark ? const Color(0xFF59616C) : const Color(0xFF7B838E), offset: const Offset(0, 4))],
          ),
          child: Stack(children: [
            Align(
                alignment: const Alignment(-.3, -.4),
                child: Container(width: w * .44, height: w * .3, decoration: BoxDecoration(color: dark ? const Color(0xFF9AA3B0) : const Color(0xFFC7CDD6), borderRadius: BorderRadius.circular(w)))),
            if (dark) Positioned(right: 7, bottom: 3, child: Text('2', style: nunito(w * .26, weight: 900, color: Colors.white))),
          ]),
        );
      case Kind.gem:
        return Center(child: _Bob(child: Transform.rotate(angle: math.pi / 4, child: Container(width: w * .56, height: w * .56, decoration: chunky(gemC, gemD, radius: 8, depth: 0).copyWith(boxShadow: const [BoxShadow(color: gemD, offset: Offset(4, 4))])))));
      case Kind.num:
        final (f, d) = t.bomb ? (const Color(0xFF2B2F3A), const Color(0xFF11141B)) : digitColors[t.v]!;
        final lift = selected ? -3.0 : 0.0;
        Widget face = Container(
          decoration: BoxDecoration(
            color: t.lock ? Color.lerp(f, const Color(0xFF9AA0AA), .65) : f,
            borderRadius: BorderRadius.circular(w * .25),
            // «Bright» style: flat tiles; the chosen ones get a navy (or white) ring and a soft shadow
            boxShadow: isBright
                ? (selected ? [BoxShadow(color: Colors.black.withValues(alpha: .3), blurRadius: 12, offset: const Offset(0, 6))] : null)
                : [BoxShadow(color: d, offset: Offset(0, selected ? 7 : 4))],
            border: selected
                ? Border.all(color: good ? ok : isBright ? (isDark ? Colors.white : navy) : Colors.white, width: good ? 5 : 4)
                : hint
                    ? Border.all(color: gold, width: 5)
                    : t.timer > 0
                        ? Border.all(color: const Color(0xFFFF8A1F), width: 3)
                        : null,
          ),
          alignment: Alignment.center,
          child: Text('${t.v}', style: nunito(w * .55, weight: 900, color: t.bomb ? Colors.white : digitText(t.v), height: 1)),
        );
        if (t.bomb) {
          face = Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: face),
            Positioned.fill(child: Padding(padding: EdgeInsets.all(w * .08), child: CustomPaint(painter: _DashRing(w * .18)))),
            Positioned(top: -5, left: w / 2 - 5, child: const _Fuse()),
          ]);
        }
        return Transform.translate(
          offset: Offset(0, lift),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: face),
            if (t.x2) Positioned(top: -6, right: -6, child: _badge('×2', const Color(0xFF1F2433), w * .2)),
            if (t.timer > 0)
              Positioned(
                  top: -7,
                  left: -6,
                  child: _Pulse(on: t.timer <= 2, child: _badge('${t.timer}', t.timer <= 2 ? acc : const Color(0xFFFF8A1F), w * .24, round: true))),
            if (t.lock) Positioned(right: -4, bottom: -2, child: LockBadge(w * .34)),
          ]),
        );
    }
  }

  Widget _badge(String s, Color bg, double fs, {bool round = false}) => Container(
        padding: EdgeInsets.symmetric(horizontal: round ? fs * .3 : fs * .35, vertical: fs * .05),
        constraints: round ? BoxConstraints(minWidth: fs * 1.6, minHeight: fs * 1.6) : null,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99), border: Border.all(color: Colors.white, width: 2)),
        child: Text(s, style: nunito(fs, weight: 900, color: Colors.white, height: 1.1)),
      );
}

class LockBadge extends StatelessWidget {
  final double w;
  const LockBadge(this.w, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: w,
        height: w * 1.15,
        child: CustomPaint(painter: _LockPainter(const Color(0xFF3F4657), badge: true)),
      );
}

class _LockPainter extends CustomPainter {
  final Color c;
  final bool badge;
  _LockPainter(this.c, {this.badge = false});
  @override
  void paint(Canvas canvas, Size s) {
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, s.height * .4, s.width, s.height * .6), const Radius.circular(5));
    final shackle = Rect.fromLTWH(s.width * .22, s.height * .08, s.width * .56, s.height * .6);
    Paint stroke(Color col, double w) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    if (badge) {
      // white outline, so the tile lock reads on light and dark chapters alike
      canvas.drawArc(shackle, math.pi, math.pi, false, stroke(Colors.white, s.width * .14 + 4));
      canvas.drawRRect(body.inflate(2), Paint()..color = Colors.white);
    }
    canvas.drawArc(shackle, math.pi, math.pi, false, stroke(c, s.width * .14));
    canvas.drawRRect(body, Paint()..color = c);
    if (!badge) return;
    final k = Offset(s.width / 2, s.height * .66);
    canvas.drawCircle(k, s.width * .09, Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromCenter(center: k.translate(0, s.width * .1), width: s.width * .07, height: s.width * .16), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LockPainter o) => false;
}

class _DashRing extends CustomPainter {
  final double r;
  _DashRing(this.r);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = acc.withValues(alpha: .85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(r)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashRing o) => false;
}

class _Fuse extends StatefulWidget {
  const _Fuse();
  @override
  State<_Fuse> createState() => _FuseState();
}

class _FuseState extends State<_Fuse> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, _) => Transform.scale(
            scale: 1 - c.value * .3,
            child: Container(width: 10, height: 10, decoration: BoxDecoration(color: Color.lerp(acc, gold, c.value), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)))),
      );
}

class _Pulse extends StatefulWidget {
  final bool on;
  final Widget child;
  const _Pulse({required this.on, required this.child});
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 400))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.on ? AnimatedBuilder(animation: c, builder: (_, child) => Transform.scale(scale: 1 + c.value * .18, child: child), child: widget.child) : widget.child;
}

class _Bob extends StatefulWidget {
  final Widget child;
  const _Bob({required this.child});
  @override
  State<_Bob> createState() => _BobState();
}

class _BobState extends State<_Bob> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: c, builder: (_, child) => Transform.translate(offset: Offset(0, -3 * Curves.easeInOut.transform(c.value)), child: child), child: widget.child);
}

// ---------- chapter icon ----------
class ChapterIcon extends StatelessWidget {
  final int ci;
  final double size;
  const ChapterIcon(this.ci, this.size, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = chColors[ci], fg = ci == 3 ? const Color(0xFF5A3F00) : Colors.white;
    Widget inner;
    switch (ci) {
      case 0:
        inner = Text('Σ', style: nunito(size * .45, weight: 900, color: fg));
      case 1:
        inner = Transform.rotate(
            angle: .14,
            child: Container(
                width: size * .46,
                height: size * .46,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(5), boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: .45), offset: const Offset(4, 4))])));
      case 2:
        inner = Container(width: size * .5, height: size * .42, decoration: BoxDecoration(color: const Color(0xFFC7CDD6), borderRadius: BorderRadius.circular(size)));
      case 3:
        inner = Text('×', style: nunito(size * .5, weight: 900, color: fg));
      case 4:
        inner = Transform.rotate(angle: math.pi / 4, child: Container(width: size * .4, height: size * .4, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))));
      case 5:
        inner = Text('÷', style: nunito(size * .5, weight: 900, color: fg));
      case 6:
        inner = SizedBox(width: size * .42, height: size * .5, child: CustomPaint(painter: _LockPainter(Colors.white)));
      case 7:
        inner = Text('123', style: nunito(size * .26, weight: 900, color: fg));
      case 9:
        inner = Text('±', style: nunito(size * .5, weight: 900, color: fg));
      case 11:
        inner = Text(':', style: nunito(size * .55, weight: 900, color: fg));
      case 12:
        inner = Container(
            width: size * .46,
            height: size * .46,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
            alignment: Alignment.center,
            child: Container(width: size * .14, height: size * .14, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)));
      case 13:
        inner = Text('⇆', style: nunito(size * .42, weight: 900, color: fg));
      case 14:
        inner = Icon(Icons.workspace_premium_rounded, color: Colors.white, size: size * .55);
      case 8:
        inner = Container(
            width: size * .46,
            height: size * .46,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
            alignment: const Alignment(0, -.5),
            child: Container(width: 3, height: size * .14, color: Colors.white));
      default:
        inner = Icon(Icons.star_rounded, color: Colors.white, size: size * .55);
    }
    return Container(width: size, height: size, decoration: chunky(c, darker(c, .2), radius: size * .3), alignment: Alignment.center, child: inner);
  }
}

// ---------- goal icons ----------
Widget goalIcon(GoalState g, double s) {
  BoxDecoration box(Color c) => BoxDecoration(color: c, borderRadius: BorderRadius.circular(s * .32));
  switch (g.kind) {
    case GoalKind.score:
      return Container(width: s, height: s, decoration: box(gold), alignment: Alignment.center, child: Icon(Icons.star_rounded, size: s * .7, color: const Color(0xFF5A3F00)));
    case GoalKind.digit:
      return Container(width: s, height: s, decoration: box(const Color(0xFF1F2433)), alignment: Alignment.center, child: Text('${g.v}', style: nunito(s * .55, weight: 900, color: Colors.white)));
    case GoalKind.ice:
      return Container(width: s, height: s, decoration: box(const Color(0xFFBFE8FF)).copyWith(border: Border.all(color: const Color(0xFF7CC9F2), width: 2)), child: CustomPaint(painter: IcePainter(1, radius: s * .3)));
    case GoalKind.stones:
      return Container(width: s, height: s, decoration: box(const Color(0xFF9AA3B0)));
    case GoalKind.gems:
      return SizedBox(width: s, height: s, child: Center(child: Transform.rotate(angle: math.pi / 4, child: Container(width: s * .55, height: s * .55, decoration: BoxDecoration(color: gemC, borderRadius: BorderRadius.circular(3))))));
    case GoalKind.locks:
      return Container(width: s, height: s, decoration: box(const Color(0xFF5B6478)), alignment: Alignment.center, child: SizedBox(width: s * .45, height: s * .55, child: CustomPaint(painter: _LockPainter(Colors.white))));
    case GoalKind.timers:
      return Container(width: s, height: s, decoration: box(const Color(0xFFFF8A1F)), alignment: Alignment.center, child: Icon(Icons.timer_rounded, size: s * .7, color: Colors.white));
  }
}

String goalText(GoalState g, {bool long = false}) {
  final have = math.min(g.have, g.need);
  switch (g.kind) {
    case GoalKind.score:
      return long ? tr('Набрать ${g.need} очков', 'Score ${g.need} points', '${g.need} упай топтоо') : '$have/${g.need}';
    case GoalKind.digit:
      return long ? tr('Убрать ${g.need} плиток с цифрой ${g.v}', 'Clear ${g.need} tiles with the digit ${g.v}', '${g.v} цифрасы бар ${g.need} плитканы алуу') : '$have/${g.need}';
    case GoalKind.ice:
      return long ? tr('Разбить весь лёд (${g.left})', 'Crack all the ice (${g.left})', 'Бардык музду талкалоо (${g.left})') : '${g.left}';
    case GoalKind.stones:
      return long ? tr('Разбить все камни (${g.left})', 'Break all the stones (${g.left})', 'Бардык таштарды талкалоо (${g.left})') : '${g.left}';
    case GoalKind.gems:
      return long ? tr('Опустить на дно ${g.need} кристалл${g.need < 5 ? 'а' : 'ов'}', 'Bring ${g.need} gems to the bottom', '${g.need} кристаллды түбүнө түшүрүү') : '${g.have}/${g.need}';
    case GoalKind.locks:
      return long ? tr('Открыть все замки (${g.left})', 'Open all the locks (${g.left})', 'Бардык кулпуларды ачуу (${g.left})') : '${g.left}';
    case GoalKind.timers:
      return long ? tr('Обезвредить часовые бомбы: ${g.need}', 'Defuse time bombs: ${g.need}', 'Сааттуу бомбаларды зыянсыздандыруу: ${g.need}') : '$have/${g.need}';
  }
}

// ---------- striped frost over a cell ----------
class IcePainter extends CustomPainter {
  final int hp;
  final double radius;
  IcePainter(this.hp, {this.radius = 12});
  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(rr);
    final a = Paint()..color = (hp >= 2 ? const Color(0xFFAFE1FF) : const Color(0xFFBEE8FF)).withValues(alpha: hp >= 2 ? .8 : .55);
    final b = Paint()..color = const Color(0xFFEBF8FF).withValues(alpha: hp >= 2 ? .6 : .3);
    canvas.drawRect(Offset.zero & s, b);
    for (double x = -s.height; x < s.width; x += 16) {
      canvas.drawPath(
          Path()
            ..moveTo(x, s.height)
            ..lineTo(x + 10, s.height)
            ..lineTo(x + 10 + s.height, 0)
            ..lineTo(x + s.height, 0)
            ..close(),
          a);
    }
    canvas.restore();
    canvas.drawRRect(
        rr.deflate(hp >= 2 ? 2.5 : 1.5),
        Paint()
          ..color = hp >= 2 ? const Color(0xFF5BBCF2) : const Color(0xFF8FD3FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = hp >= 2 ? 5 : 3);
  }

  @override
  bool shouldRepaint(IcePainter o) => o.hp != hp;
}

// ---------- chunky pressable button ----------
class Chunky extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color face, edge;
  final double radius, depth;
  final EdgeInsets padding;
  final Border? border;
  const Chunky({super.key, required this.child, this.onTap, required this.face, required this.edge, this.radius = 16, this.depth = 5, this.padding = const EdgeInsets.symmetric(horizontal: 24, vertical: 14), this.border});
  @override
  State<Chunky> createState() => _ChunkyState();
}

class _ChunkyState extends State<Chunky> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Opacity(
      opacity: enabled ? 1 : .45,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => down = true) : null,
        onTapCancel: () => setState(() => down = false),
        onTapUp: enabled ? (_) => setState(() => down = false) : null,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          transform: isBright ? (Matrix4.identity()..scaleByDouble(down ? .97 : 1, down ? .97 : 1, 1, 1)) : Matrix4.translationValues(0, down ? widget.depth : 0, 0),
          transformAlignment: Alignment.center,
          padding: widget.padding,
          decoration: isBright
              ? chunky(widget.face, widget.edge, radius: widget.radius, depth: down ? 2 : widget.depth + 2)
              : BoxDecoration(
                  color: widget.face,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: widget.border,
                  boxShadow: down ? null : [BoxShadow(color: widget.edge, offset: Offset(0, widget.depth))],
                ),
          child: widget.child,
        ),
      ),
    );
  }
}

class BigButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool ghost, small;
  final ChapterTheme? th;
  const BigButton(this.text, this.onTap, {super.key, this.ghost = false, this.small = false, this.th});
  @override
  Widget build(BuildContext context) {
    final th = this.th ?? baseTheme;
    return SizedBox(
      width: double.infinity,
      child: Chunky(
        onTap: onTap,
        // «Bright» style: a deep navy main button (white on dark), soft ghost button, normal case
        face: ghost ? (isBright ? th.bg : th.card) : isBright ? (th.dark ? Colors.white : navy) : acc,
        edge: ghost ? th.line2 : isBright ? navy : accD,
        border: ghost && !isBright ? Border.all(color: th.line2, width: 2) : null,
        padding: EdgeInsets.symmetric(horizontal: small ? 10 : 24, vertical: small ? 12 : 14),
        child: Text(isBright ? text : text.toUpperCase(), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.fade, softWrap: false,
            style: nunito(small ? 15 : 17, weight: 900, color: ghost ? th.ink : isBright && th.dark ? navy : Colors.white, spacing: isBright ? 0 : .6)),
      ),
    );
  }
}

// ---------- the rules pictures for each chapter ----------
class MiniTile extends StatelessWidget {
  final int v;
  final bool on, lock, ice, timer, t1;
  const MiniTile(this.v, {super.key, this.on = false, this.lock = false, this.ice = false, this.timer = false, this.t1 = false});
  @override
  Widget build(BuildContext context) {
    final (f, d) = digitColors[v]!;
    return SizedBox(
      width: 36,
      height: 38,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 32,
          height: 32,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
              color: lock ? Color.lerp(f, const Color(0xFF9AA0AA), .65) : f,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [BoxShadow(color: d, offset: const Offset(0, 3))],
              border: on ? Border.all(color: ok, width: 3) : null),
          alignment: Alignment.center,
          child: Text('$v', style: nunito(16, weight: 900, color: digitText(v))),
        ),
        if (ice) Positioned(left: 2, top: 2, width: 32, height: 32, child: IgnorePointer(child: CustomPaint(painter: IcePainter(1, radius: 10)))),
        if (lock) const Positioned(right: -2, bottom: 0, child: LockBadge(13)),
        if (timer)
          Positioned(
              top: -6,
              left: -5,
              child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: t1 ? acc : const Color(0xFFFF8A1F), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                  child: Text(t1 ? '1' : '4', style: nunito(10, weight: 900, color: Colors.white)))),
      ]),
    );
  }
}

Widget _sym(String s, Color c) => Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Text(s, style: nunito(18, weight: 900, color: c)));
Widget _stone({bool cracked = false}) => Container(
      width: 32,
      height: 32,
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: const Color(0xFFA7AFBA), borderRadius: BorderRadius.circular(11), boxShadow: const [BoxShadow(color: Color(0xFF7B838E), offset: Offset(0, 3))]),
      child: cracked ? const Center(child: Icon(Icons.bolt_rounded, color: Color(0xFF4B525C), size: 22)) : null,
    );
Widget _gem() => SizedBox(width: 36, height: 36, child: Center(child: Transform.rotate(angle: math.pi / 4, child: Container(width: 19, height: 19, decoration: BoxDecoration(color: gemC, borderRadius: BorderRadius.circular(4), boxShadow: const [BoxShadow(color: gemD, offset: Offset(3, 3))])))));

const demoTexts = [
  ('Соединяйте соседние плитки — сумма цепочки должна совпасть с целью.', 'Connect neighbouring tiles — the sum of the chain must match the target.', 'Коңшу плиткаларды туташтырыңыз — чынжырдын суммасы максатка дал келиши керек.'),
  ('Плитка во льду участвует в цепочке как обычная — и лёд под ней трескается. Толстый лёд надо разбить дважды.', 'A tile on ice joins a chain like any other — and the ice under it cracks. Thick ice must be cracked twice.', 'Муздагы плитка чынжырга кадимкидей кирет — анын астындагы муз жарылат. Калың музду эки жолу талкалоо керек.'),
  ('Камень нельзя взять в цепочку, но он трескается, когда цепочка проходит рядом. Бомба разбивает камень сразу.', 'A stone cannot join a chain, but it cracks when a chain passes next to it. A bomb breaks a stone at once.', 'Ташты чынжырга алууга болбойт, бирок чынжыр жанынан өткөндө ал жарылат. Бомба ташты дароо талкалайт.'),
  ('Цифры цепочки перемножаются. Единицы ничего не меняют, а лишняя цифра сразу «перелетает» цель.', 'The digits of the chain are multiplied. Ones change nothing, and one digit too many overshoots the target.', 'Чынжырдын цифралары көбөйтүлөт. Бирлер эч нерсени өзгөртпөйт, ал эми ашыкча цифра максаттан дароо ашып кетет.'),
  ('Убирайте плитки под кристаллом — он падает вниз. Кристалл засчитан, когда коснётся дна или камня.', 'Clear the tiles under a gem — it falls down. A gem counts when it touches the bottom or a stone.', 'Кристаллдын астындагы плиткаларды алыңыз — ал төмөн түшөт. Кристалл түпкө же ташка тийгенде эсептелет.'),
  ('Сумма может быть любой — главное, чтобы она делилась на цель без остатка. Минимум 3 плитки.', 'The sum can be anything — it just has to divide by the target with no remainder. At least 3 tiles.', 'Сумма каалагандай болушу мүмкүн — эң негизгиси, ал максатка калдыксыз бөлүнсүн. Жок дегенде 3 плитка.'),
  ('Плитку под замком брать нельзя. Проведите цепочку рядом — сверху, снизу или сбоку — и замок откроется.', 'A locked tile cannot be taken. Run a chain next to it — above, below or beside — and the lock opens.', 'Кулпудагы плитканы алууга болбойт. Чынжырды жанынан — үстүнөн, астынан же капталынан өткөрүңүз, кулпу ачылат.'),
  ('Цифры идут подряд по одной — вверх или вниз, не меняя направления. Сумма не важна, важна длина цепочки.', 'The digits go one step at a time — up or down, without turning back. The sum does not matter, the length does.', 'Цифралар бирден катары менен жүрөт — өйдө же ылдый, багытын өзгөртпөй. Сумма маанилүү эмес, чынжырдын узундугу маанилүү.'),
  ('Счётчик на плитке уменьшается каждый ход. Возьмите её в цепочку до нуля — иначе взрыв и поражение.', 'The counter on a tile goes down every move. Take it into a chain before zero — or it explodes and you lose.', 'Плиткадагы эсептегич ар бир жүрүштө азаят. Нөлгө жеткенче аны чынжырга алыңыз — болбосо жарылуу жана жеңилүү.'),
  ('Знаки чередуются: первую цифру прибавляем, вторую вычитаем, третью снова прибавляем. Минимум 3 плитки.', 'The signs alternate: add the first digit, subtract the second, add the third again. At least 3 tiles.', 'Белгилер алмашып турат: биринчи цифраны кошобуз, экинчисин кемитебиз, үчүнчүсүн кайра кошобуз. Жок дегенде 3 плитка.'),
  ('Всё сразу: правило меняется от уровня к уровню, на поле лёд, камни, замки, бомбы и кристаллы.', 'Everything at once: the rule changes from level to level, with ice, stones, locks, bombs and gems on the board.', 'Баары бирге: эреже деңгээлден деңгээлге өзгөрөт, талаада муз, таштар, кулпулар, бомбалар жана кристаллдар.'),
  ('Первую цифру делим на вторую, результат — на третью, и всё без остатка. Начинайте цепочку с большой цифры.', 'Divide the first digit by the second, the result by the third, all with no remainder. Start the chain from a big digit.', 'Биринчи цифраны экинчисине бөлөбүз, натыйжаны үчүнчүсүнө, баары калдыксыз. Чынжырды чоң цифрадан баштаңыз.'),
  ('Плитки на двух порталах одного цвета — соседи. Цепочка может уйти в портал и выйти с другой стороны поля.', 'Tiles on the two portals of one colour are neighbours. A chain can go into a portal and come out on the other side of the board.', 'Бир түстөгү эки порталдагы плиткалар — коңшулар. Чынжыр порталга кирип, талаанын экинчи жагынан чыга алат.'),
  ('Цепочка читается одинаково слева направо и справа налево, а сумма её цифр равна цели. Минимум 3 плитки.', 'The chain reads the same left to right and right to left, and its digits add up to the target. At least 3 tiles.', 'Чынжыр солдон оңго да, оңдон солго да бирдей окулат, ал эми цифраларынын суммасы максатка барабар. Жок дегенде 3 плитка.'),
  ('Правило меняется от уровня к уровню: деление, зеркало, сумма с порталами и плюс-минус.', 'The rule changes from level to level: division, mirror, sum with portals and plus-minus.', 'Эреже деңгээлден деңгээлге өзгөрөт: бөлүү, күзгү, порталдар менен сумма жана плюс-минус.'),
];

// a tile with a portal ring around it, for the rules cards
Widget _portal(int v) => Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(13), border: Border.all(color: portalColors[0], width: 3)),
      child: MiniTile(v, on: true),
    );

List<List<Widget>> demoRows(int ci, Color muted) {
  final okMark = _sym('✓', ok), no = _sym('✗', acc);
  Widget s(String x) => _sym(x, muted);
  return switch (ci) {
    0 => [[const MiniTile(4, on: true), s('+'), const MiniTile(5, on: true), s('+'), const MiniTile(3, on: true), s('='), _sym('12 ✓', ok)]],
    1 => [[const MiniTile(5, on: true, ice: true), const MiniTile(7, on: true), s('→'), const SizedBox(width: 36)]],
    2 => [[const MiniTile(6, on: true), const MiniTile(6, on: true), _stone(), s('→'), _stone(cracked: true)]],
    3 => [[const MiniTile(2, on: true), s('×'), const MiniTile(3, on: true), s('×'), const MiniTile(4, on: true), s('='), _sym('24 ✓', ok)]],
    4 => [[_gem(), s('↓'), const MiniTile(5, on: true), const MiniTile(7, on: true)]],
    5 => [[const MiniTile(4, on: true), s('+'), const MiniTile(5, on: true), s('+'), const MiniTile(6, on: true), s('='), _sym('15 ÷ 5 ✓', ok)]],
    6 => [[const MiniTile(3, lock: true), const MiniTile(4, on: true), const MiniTile(8, on: true), s('→'), const MiniTile(3)]],
    7 => [
        [const MiniTile(3, on: true), const MiniTile(4, on: true), const MiniTile(5, on: true), const MiniTile(6, on: true), okMark],
        [const MiniTile(8, on: true), const MiniTile(7, on: true), const MiniTile(6, on: true), okMark],
        [const MiniTile(3), const MiniTile(5), const MiniTile(6), no, const MiniTile(4), const MiniTile(5), const MiniTile(4), no],
      ],
    8 => [[const MiniTile(5, timer: true), s('→'), const MiniTile(5, timer: true, t1: true)]],
    9 => [[const MiniTile(7, on: true), s('−'), const MiniTile(2, on: true), s('+'), const MiniTile(4, on: true), s('='), _sym('9 ✓', ok)]],
    11 => [
        [const MiniTile(8, on: true), s(':'), const MiniTile(2, on: true), s(':'), const MiniTile(2, on: true), s('='), _sym('2 ✓', ok)],
        [const MiniTile(2), s(':'), const MiniTile(8), no],
      ],
    12 => [[_portal(4), s('⇢'), _portal(6), s('='), _sym('10 ✓', ok)]],
    13 => [
        [const MiniTile(3, on: true), const MiniTile(5, on: true), const MiniTile(3, on: true), _sym('11 ✓', ok)],
        [const MiniTile(3), const MiniTile(5), const MiniTile(4), no],
      ],
    14 => [
        [const MiniTile(8, on: true), s(':'), const MiniTile(4, on: true), s('·'), const MiniTile(3, on: true), const MiniTile(6, on: true), const MiniTile(3, on: true)],
        [_portal(5), const MiniTile(2, ice: true), const MiniTile(5, timer: true)],
      ],
    _ => [[const MiniTile(2, ice: true), _stone(), const MiniTile(3, lock: true), const MiniTile(5, timer: true), _gem()]],
  };
}

class Demo extends StatelessWidget {
  final int ci;
  final ChapterTheme th;
  const Demo(this.ci, this.th, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
        decoration: BoxDecoration(color: th.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: th.line, width: 2)),
        child: Column(children: [
          for (final row in demoRows(ci, th.muted))
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 3, children: row)),
          const SizedBox(height: 4),
          Text(tr(demoTexts[ci].$1, demoTexts[ci].$2, demoTexts[ci].$3), textAlign: TextAlign.center, style: nunito(14.5, weight: 600, color: bodyInk(th), height: 1.45)),
        ]),
      );
}
