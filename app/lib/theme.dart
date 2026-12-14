// Colours, fonts and the look of every chapter: bright flat style with chunky bottom edges.
import 'dart:math' as math;
import 'dart:ui' show PlatformDispatcher;
import 'package:material_ui/material_ui.dart';
import 'save.dart';

const acc = Color(0xFFFF5A3C), accD = Color(0xFFD63F22);
const ok = Color(0xFF2FBF71), okD = Color(0xFF21985A);
const gold = Color(0xFFFFC21A), goldD = Color(0xFFD49C00);
const gemC = Color(0xFFA560E8), gemD = Color(0xFF7F42BF);

// Nunito is a variable font: the weight is set through the 'wght' axis
// In the «Bright» style the same calls draw Manrope (its weights stop at 800).
TextStyle nunito(double size, {int weight = 800, Color? color, double? height, double? spacing}) => TextStyle(
      fontFamily: isBright ? 'Manrope' : 'Nunito',
      fontSize: size,
      fontWeight: FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', isBright ? weight.clamp(200, 800).toDouble() : weight.toDouble())],
      color: color,
      height: height,
      letterSpacing: spacing,
    );

// digit colours: face and bottom edge (the classic set; the shop sells others, see skins)
const _classic = <int, (Color, Color)>{
  1: (Color(0xFF3DB33D), Color(0xFF2A8A2A)),
  2: (Color(0xFF1E9BE8), Color(0xFF1577B5)),
  3: (Color(0xFFA560E8), Color(0xFF7F42BF)),
  4: (Color(0xFFFF8A1F), Color(0xFFD16A08)),
  5: (Color(0xFFF2453D), Color(0xFFC02C25)),
  6: (Color(0xFFFFC21A), Color(0xFFD49C00)),
  7: (Color(0xFF2D5BD8), Color(0xFF1E42A8)),
  8: (Color(0xFF14B8A6), Color(0xFF0C8A7C)),
  9: (Color(0xFFE8559E), Color(0xFFBC3A7B)),
};
// tile colour sets sold in the shop; the same as SKINS in ui.js
class Skin {
  final int price;
  final Map<int, (Color, Color)> colors;
  final Map<int, Color> ink; // digits with dark text
  const Skin(this.price, this.colors, [this.ink = const {}]);
}

(Color, Color) _c(int f, int d) => (Color(f), Color(d));
final skins = <String, Skin>{
  'classic': const Skin(0, _classic, {6: Color(0xFF5A3F00)}),
  'pastel': Skin(150, {
    1: _c(0xFF7FD8A4, 0xFF4FB07C), 2: _c(0xFF7CC4F4, 0xFF4A9AD0), 3: _c(0xFFC3A3F3, 0xFF9A78D6), 4: _c(0xFFFFB877, 0xFFE08F4A), 5: _c(0xFFFF8F8A, 0xFFD9635E),
    6: _c(0xFFFFE27A, 0xFFD9B843), 7: _c(0xFF8EA6F0, 0xFF5F78CC), 8: _c(0xFF6FDCCF, 0xFF3FB3A6), 9: _c(0xFFF7A1C9, 0xFFD474A2),
  }, const {1: Color(0xFF1D5135), 2: Color(0xFF173F5C), 3: Color(0xFF3D2566), 4: Color(0xFF5C3410), 5: Color(0xFF5C1D1A), 6: Color(0xFF5A4600), 7: Color(0xFF1C2A5C), 8: Color(0xFF124A43), 9: Color(0xFF5C1C3B)}),
  'neon': Skin(250, {
    1: _c(0xFF00C853, 0xFF008C3A), 2: _c(0xFF00B0FF, 0xFF0081CC), 3: _c(0xFFD500F9, 0xFF9E00B8), 4: _c(0xFFFF6D00, 0xFFC45400), 5: _c(0xFFFF1744, 0xFFC4002E),
    6: _c(0xFFFFD600, 0xFFC7A600), 7: _c(0xFF2979FF, 0xFF0050CC), 8: _c(0xFF1DE9B6, 0xFF00B386), 9: _c(0xFFF50057, 0xFFB80041),
  }, const {6: Color(0xFF4A3D00), 8: Color(0xFF003D2E)}),
  'night': Skin(200, {
    1: _c(0xFF2E6B3F, 0xFF1B4427), 2: _c(0xFF24578A, 0xFF163A5F), 3: _c(0xFF5B3A8C, 0xFF3C2560), 4: _c(0xFF8A5222, 0xFF5E3714), 5: _c(0xFF8A2E2B, 0xFF5E1C1A),
    6: _c(0xFF8A7020, 0xFF5E4C12), 7: _c(0xFF2B3F8A, 0xFF1A285E), 8: _c(0xFF1F6E66, 0xFF124741), 9: _c(0xFF8A2F5C, 0xFF5E1D3D),
  }),
};
Skin get skin => skins[save.skin] ?? skins['classic']!;
Map<int, (Color, Color)> get digitColors => skin.colors;
Color digitText(int v) => skin.ink[v] ?? Colors.white;

// chapter colours and icons
const chColors = [
  Color(0xFFFF5A3C), Color(0xFF5EC8F8), Color(0xFF9AA3B0), Color(0xFFFFC21A), Color(0xFFA560E8),
  Color(0xFF2FBF71), Color(0xFF5B6478), Color(0xFF14B8A6), Color(0xFFFF8A1F), Color(0xFFE8457C), Color(0xFF2D5BD8),
  Color(0xFF65A30D), Color(0xFF0891B2), Color(0xFFC026D3), Color(0xFFB45309),
];
// the colours of portal pairs on the board
const portalColors = [Color(0xFF7C3AED), Color(0xFFF59E0B), Color(0xFF10B981)];
Color darker(Color c, [double f = .3]) => Color.lerp(c, Colors.black, f)!;
Color chText(int ci) => ci == 1 ? const Color(0xFF0B4F70) : ci == 3 ? const Color(0xFF5A3F00) : Colors.white;

enum Pattern { plus, snow, pebbles, cross, diamonds, grid, keyholes, stairs, hazard, plusminus, stars, colon, rings, mirror, crowns, none }

class ChapterTheme {
  final int ci; // chapter index, -1 for the menu
  final Color bg, card, line, line2, ink, muted, frame, frameD;
  final Pattern pattern;
  final bool dark;
  final double frameWidth, patternFade;
  final BorderRadius frameRadius;
  final List<Color>? mesh; // «Bright» style: base colour and three spots of the gradient behind the screen
  const ChapterTheme({
    this.ci = -1,
    required this.bg,
    this.card = Colors.white,
    required this.line,
    required this.line2,
    this.ink = const Color(0xFF1F2433),
    this.muted = const Color(0xFF7B8296),
    required this.frame,
    required this.frameD,
    required this.pattern,
    this.dark = false,
    this.frameWidth = 2,
    this.patternFade = 1,
    this.frameRadius = const BorderRadius.all(Radius.circular(24)),
    this.mesh,
  });
}

// ---------- light / dark ----------
// bumped whenever a setting changes; widgets that call watchPrefs(context) rebuild
final prefsTick = ValueNotifier(0);

class PrefsScope extends InheritedNotifier<ValueNotifier<int>> {
  PrefsScope({super.key, required super.child}) : super(notifier: prefsTick);
}

void watchPrefs(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PrefsScope>();

bool get isDark => save.theme == 'dark' || (save.theme == 'auto' && PlatformDispatcher.instance.platformBrightness == Brightness.dark);

const _baseLight = ChapterTheme(
  bg: Color(0xFFF6F7FB), line: Color(0xFFE4E7EF), line2: Color(0xFFD3D8E4),
  frame: Color(0xFFE4E7EF), frameD: Color(0xFFE4E7EF), pattern: Pattern.none,
);
const _baseDark = ChapterTheme(
  bg: Color(0xFF121620), card: Color(0xFF1D2230), line: Color(0xFF2C3344), line2: Color(0xFF3A4257),
  ink: Color(0xFFEEF1F7), muted: Color(0xFF9AA3B8), frame: Color(0xFF2C3344), frameD: Color(0xFF2C3344), pattern: Pattern.none, dark: true,
);

ChapterTheme get baseTheme => isBright ? _bright(-1) : isDark ? _baseDark : _baseLight;
ChapterTheme themeOf(int ci) => isBright ? _bright(ci) : isDark ? _darkThemes[ci] : _lightThemes[ci];

// ---------- the «Bright» style (Settings → Style): mesh gradient, white bento cards, soft shadows ----------
bool get isBright => save.look == 'bright';
const navy = Color(0xFF1A1530);

ChapterTheme _bright(int ci) {
  final tint = ci < 0 ? null : chColors[ci];
  if (isDark) {
    return ChapterTheme(
      ci: ci, bg: const Color(0xFF2A2140), card: const Color(0xFF221A36), line: const Color(0xFF352B4F), line2: const Color(0xFF43385F),
      ink: const Color(0xFFF4F1FF), muted: const Color(0xFFB3A9D6), frame: const Color(0xFF221A36), frameD: const Color(0x66000000),
      pattern: Pattern.none, dark: true, frameRadius: const BorderRadius.all(Radius.circular(28)),
      mesh: [const Color(0xFF1B1233), const Color(0xFFA3346B), tint == null ? const Color(0xFFA86A1E) : Color.lerp(tint, const Color(0xFF1B1233), .45)!, const Color(0xFF3B2FA8)],
    );
  }
  return ChapterTheme(
    ci: ci, bg: const Color(0xFFFFF3F1), line: const Color(0xFFF3E4EC), line2: const Color(0xFFE6D3E1),
    ink: navy, muted: const Color(0xFF6C6488), frame: Colors.white, frameD: const Color(0x2946145A),
    pattern: Pattern.none, frameRadius: const BorderRadius.all(Radius.circular(28)),
    mesh: [const Color(0xFFFF8A7A), const Color(0xFFFF6B9A), tint == null ? const Color(0xFFFFB347) : Color.lerp(tint, const Color(0xFFFFB347), .25)!, const Color(0xFF6A5CFF)],
  );
}

// text that sits right on the screen background: white over the mesh
Color onBg(ChapterTheme th, Color c) => th.mesh != null ? Colors.white : c;

// the screen background: the chapter pattern, or the slowly drifting mesh in the «Bright» style
class Backdrop extends StatefulWidget {
  final ChapterTheme th;
  const Backdrop(this.th, {super.key});
  @override
  State<Backdrop> createState() => _BackdropState();
}

class _BackdropState extends State<Backdrop> with SingleTickerProviderStateMixin {
  late final AnimationController drift = AnimationController(vsync: this, duration: const Duration(seconds: 20));

  @override
  void initState() {
    super.initState();
    if (widget.th.mesh != null && !(WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations)) drift.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(Backdrop old) {
    super.didUpdateWidget(old);
    if (widget.th.mesh != null && !drift.isAnimating && !(WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations)) drift.repeat(reverse: true);
    if (widget.th.mesh == null) drift.stop();
  }

  @override
  void dispose() {
    drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final th = widget.th, m = th.mesh;
    if (m == null) return CustomPaint(painter: PatternPainter(th.pattern, th.patternFade));
    Widget spot(Alignment a, Color c, double r) => Positioned.fill(
          child: DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: a, radius: r, colors: [c, c.withValues(alpha: 0)]))),
        );
    return AnimatedBuilder(
      animation: drift,
      builder: (_, _) {
        final k = Curves.easeInOut.transform(drift.value);
        return Stack(children: [
          Positioned.fill(child: ColoredBox(color: m[0])),
          spot(Alignment(-1.0 + .3 * k, -1.0 + .2 * k), m[1], 1.25),
          spot(Alignment(1.1 - .25 * k, -.3 + .3 * k), m[2], 1.1),
          spot(Alignment(-.2 + .3 * k, 1.25 - .2 * k), m[3], 1.35),
        ]);
      },
    );
  }
}

// chapters 12–15: a light background tinted with the chapter colour
ChapterTheme _tinted(int ci, Pattern p) {
  final c = chColors[ci];
  Color mix(double f) => Color.lerp(Colors.white, c, f)!;
  return ChapterTheme(ci: ci, bg: mix(.07), line: mix(.16), line2: mix(.26), frame: mix(.45), frameD: darker(c, .2), pattern: p, frameWidth: 3);
}

final _lightThemes = [
  ChapterTheme(ci: 0, bg: Color(0xFFFFF3EE), line: Color(0xFFF7DDD3), line2: Color(0xFFEFC9BB), frame: Color(0xFFFFC9B8), frameD: Color(0xFFFFB39D), pattern: Pattern.plus),
  ChapterTheme(ci: 1, bg: Color(0xFFEAF6FE), line: Color(0xFFD3EBFA), line2: Color(0xFFB9DEF5), frame: Color(0xFFA9DBF7), frameD: Color(0xFF7CC9F2), pattern: Pattern.snow, frameWidth: 3, frameRadius: BorderRadius.only(topLeft: Radius.circular(26), topRight: Radius.circular(26), bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20))),
  ChapterTheme(ci: 2, bg: Color(0xFFF2EFE9), line: Color(0xFFE2DDD3), line2: Color(0xFFD2CBBF), frame: Color(0xFFCFC6B8), frameD: Color(0xFFB3A999), pattern: Pattern.pebbles, frameWidth: 4, frameRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(38), bottomLeft: Radius.circular(34), bottomRight: Radius.circular(26))),
  ChapterTheme(ci: 3, bg: Color(0xFFFFF8E2), line: Color(0xFFF5E6B8), line2: Color(0xFFECD696), frame: Color(0xFFFFD766), frameD: Color(0xFFE8B730), pattern: Pattern.cross),
  ChapterTheme(ci: 4, bg: Color(0xFFF5EEFF), line: Color(0xFFE8DCFA), line2: Color(0xFFD9C6F5), frame: Color(0xFFCFB2F3), frameD: Color(0xFFB48AE8), pattern: Pattern.diamonds, frameWidth: 3),
  ChapterTheme(ci: 5, bg: Color(0xFFEDF9F2), line: Color(0xFFD3EEDD), line2: Color(0xFFB9E2C9), frame: Color(0xFF9FDCB8), frameD: Color(0xFF5FC58C), pattern: Pattern.grid),
  ChapterTheme(ci: 6, bg: Color(0xFF252A37), card: Color(0xFF313848), line: Color(0xFF414A5E), line2: Color(0xFF4F596F), ink: Color(0xFFF1F3F8), muted: Color(0xFFA2ABBF), frame: Color(0xFF5B6478), frameD: Color(0xFF171B25), pattern: Pattern.keyholes, dark: true, frameWidth: 4),
  ChapterTheme(ci: 7, bg: Color(0xFFE8F8F6), line: Color(0xFFCDEEE9), line2: Color(0xFFB0E3DB), frame: Color(0xFF8FD9CD), frameD: Color(0xFF14B8A6), pattern: Pattern.stairs),
  ChapterTheme(ci: 8, bg: Color(0xFFFFF2E4), line: Color(0xFFF6DCC0), line2: Color(0xFFEDC79D), frame: Color(0xFFFF8A1F), frameD: Color(0xFF2B2F3A), pattern: Pattern.hazard, frameWidth: 7),
  ChapterTheme(ci: 9, bg: Color(0xFFFFF0F5), line: Color(0xFFF8D9E4), line2: Color(0xFFF0C2D3), frame: Color(0xFFF7A8C3), frameD: Color(0xFFE8457C), pattern: Pattern.plusminus, frameWidth: 3),
  ChapterTheme(ci: 10, bg: Color(0xFF141B3C), card: Color(0xFF1F2856), line: Color(0xFF2E3A72), line2: Color(0xFF3A478A), ink: Color(0xFFF3F5FF), muted: Color(0xFF9EA8D8), frame: gold, frameD: Color(0xFFB3860A), pattern: Pattern.stars, dark: true, frameWidth: 3),
  _tinted(11, Pattern.colon),
  _tinted(12, Pattern.rings),
  _tinted(13, Pattern.mirror),
  _tinted(14, Pattern.crowns),
];

// dark variants: a dark background tinted with the chapter colour, the same pattern, a frame in the chapter colour
final _darkThemes = [
  for (final t in _lightThemes)
    t.dark
        ? t
        : ChapterTheme(
            ci: t.ci,
            bg: Color.lerp(const Color(0xFF121620), chColors[t.ci], .07)!,
            card: Color.lerp(const Color(0xFF1D2230), chColors[t.ci], .07)!,
            line: Color.lerp(const Color(0xFF2C3344), chColors[t.ci], .12)!,
            line2: Color.lerp(const Color(0xFF3A4257), chColors[t.ci], .16)!,
            ink: const Color(0xFFEEF1F7),
            muted: const Color(0xFF9AA3B8),
            frame: t.pattern == Pattern.hazard ? t.frame : Color.lerp(chColors[t.ci], const Color(0xFF1D2230), .25)!,
            frameD: t.pattern == Pattern.hazard ? const Color(0xFF0D1019) : darker(chColors[t.ci], .55),
            pattern: t.pattern,
            dark: true,
            frameWidth: t.frameWidth,
            frameRadius: t.frameRadius,
            patternFade: .6,
          ),
];

// coloured text that reads on the theme: chapter names, links
Color accentInk(ChapterTheme th) {
  if (th.ci < 0) return th.dark ? const Color(0xFFFF8A70) : accD;
  if (th.ci == 10) return gold;
  if (th.ci == 11 && !th.dark) return const Color(0xFF3F6B08);
  if (th.ci == 6) return const Color(0xFFC3CADB);
  return th.dark ? Color.lerp(chColors[th.ci], Colors.white, .3)! : Color.lerp(chColors[th.ci], Colors.black, .15)!;
}

// body text a little softer than ink
Color bodyInk(ChapterTheme th) => th.dark ? const Color(0xFFC9CFDD) : const Color(0xFF4B5266);
Color starInk(ChapterTheme th) => th.dark ? gold : const Color(0xFFC48A00);

// the background pattern of a chapter, tiled over the whole screen
class PatternPainter extends CustomPainter {
  final Pattern p;
  final double fade; // lower on the dark variants of light chapters
  const PatternPainter(this.p, [this.fade = 1]);

  @override
  void paint(Canvas canvas, Size size) {
    if (p == Pattern.none) return;
    if (p == Pattern.hazard) {
      final paint = Paint()..color = const Color(0xFFFF8A1F).withValues(alpha: .07 * fade);
      for (double x = -size.height; x < size.width; x += 45) {
        final path = Path()
          ..moveTo(x, size.height)
          ..lineTo(x + 22, size.height)
          ..lineTo(x + 22 + size.height, 0)
          ..lineTo(x + size.height, 0)
          ..close();
        canvas.drawPath(path, paint);
      }
      return;
    }
    final step = switch (p) { Pattern.grid => 28.0, Pattern.cross || Pattern.plus || Pattern.plusminus => 50.0, Pattern.stars => 80.0, _ => 64.0 };
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint();
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        final o = Offset(x, y);
        switch (p) {
          case Pattern.colon:
            fill.color = chColors[11].withValues(alpha: .2 * fade);
            canvas.drawCircle(o + const Offset(20, 20), 3.5, fill);
            canvas.drawCircle(o + const Offset(20, 32), 3.5, fill);
          case Pattern.rings:
            stroke
              ..color = chColors[12].withValues(alpha: .18 * fade)
              ..strokeWidth = 3;
            canvas.drawCircle(o + const Offset(20, 20), 9, stroke);
            canvas.drawCircle(o + const Offset(20, 20), 3, stroke);
          case Pattern.mirror:
            stroke
              ..color = chColors[13].withValues(alpha: .16 * fade)
              ..strokeWidth = 3;
            canvas.drawPath((Path()..moveTo(22, 22)..lineTo(14, 30)..lineTo(22, 38)..moveTo(38, 22)..lineTo(46, 30)..lineTo(38, 38)).shift(o), stroke);
          case Pattern.crowns:
            fill.color = chColors[14].withValues(alpha: .16 * fade);
            canvas.drawPath((Path()..moveTo(14, 26)..lineTo(19, 16)..lineTo(24, 23)..lineTo(29, 16)..lineTo(34, 26)..close()).shift(o), fill);
          case Pattern.plus:
            stroke
              ..color = acc.withValues(alpha: .13 * fade)
              ..strokeWidth = 4;
            canvas.drawLine(o + const Offset(25, 19), o + const Offset(25, 31), stroke);
            canvas.drawLine(o + const Offset(19, 25), o + const Offset(31, 25), stroke);
          case Pattern.snow:
            stroke
              ..color = const Color(0xFF5EC8F8).withValues(alpha: .28 * fade)
              ..strokeWidth = 3;
            for (final (cx, cy, rr) in const [(18.0, 20.0, 10.0), (48.0, 50.0, 7.0)]) {
              for (var a = 0; a < 3; a++) {
                final ang = a * math.pi / 3 + math.pi / 2;
                final d = Offset(math.cos(ang), math.sin(ang)) * rr;
                canvas.drawLine(o + Offset(cx, cy) - d, o + Offset(cx, cy) + d, stroke);
              }
            }
          case Pattern.pebbles:
            fill.color = const Color(0xFF8F8778).withValues(alpha: .14 * fade);
            canvas.drawOval(Rect.fromCenter(center: o + const Offset(14, 16), width: 20, height: 13), fill);
            canvas.drawOval(Rect.fromCenter(center: o + const Offset(46, 44), width: 14, height: 10), fill);
            canvas.drawOval(Rect.fromCenter(center: o + const Offset(54, 12), width: 8, height: 6), fill);
          case Pattern.cross:
            stroke
              ..color = const Color(0xFFE0A800).withValues(alpha: .22 * fade)
              ..strokeWidth = 4;
            canvas.drawLine(o + const Offset(19, 19), o + const Offset(31, 31), stroke);
            canvas.drawLine(o + const Offset(31, 19), o + const Offset(19, 31), stroke);
          case Pattern.diamonds:
            fill.color = gemC.withValues(alpha: .13 * fade);
            canvas.save();
            canvas.translate(o.dx + 32, o.dy + 32);
            canvas.rotate(math.pi / 4);
            canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-7, -7, 14, 14), const Radius.circular(3)), fill);
            canvas.restore();
          case Pattern.grid:
            stroke
              ..color = ok.withValues(alpha: .16 * fade)
              ..strokeWidth = 1;
            canvas.drawLine(o, o + Offset(step, 0), stroke);
            canvas.drawLine(o, o + Offset(0, step), stroke);
          case Pattern.keyholes:
            fill.color = Colors.white.withValues(alpha: .045 * fade);
            canvas.drawCircle(o + const Offset(32, 27), 6, fill);
            canvas.drawPath(
                Path()
                  ..moveTo(o.dx + 29.5, o.dy + 30)
                  ..lineTo(o.dx + 34.5, o.dy + 30)
                  ..lineTo(o.dx + 36.5, o.dy + 40)
                  ..lineTo(o.dx + 27.5, o.dy + 40)
                  ..close(),
                fill);
          case Pattern.plusminus:
            // small ± signs, every other one shifted
            stroke
              ..color = chColors[9].withValues(alpha: .15 * fade)
              ..strokeWidth = 3.5;
            final m = o + Offset((y ~/ step).isOdd ? 25 : 0, 0);
            canvas.drawLine(m + const Offset(19, 18), m + const Offset(31, 18), stroke);
            canvas.drawLine(m + const Offset(25, 12), m + const Offset(25, 24), stroke);
            canvas.drawLine(m + const Offset(19, 31), m + const Offset(31, 31), stroke);
          case Pattern.stairs:
            stroke
              ..color = const Color(0xFF14B8A6).withValues(alpha: .2 * fade)
              ..strokeWidth = 4;
            canvas.drawPath(
                Path()
                  ..moveTo(o.dx + 10, o.dy + 48)
                  ..relativeLineTo(12, 0)
                  ..relativeLineTo(0, -12)
                  ..relativeLineTo(12, 0)
                  ..relativeLineTo(0, -12)
                  ..relativeLineTo(12, 0),
                stroke);
          case Pattern.stars:
            fill.color = Colors.white.withValues(alpha: .5 * fade);
            canvas.drawCircle(o + const Offset(10, 12), 1.5, fill);
            canvas.drawCircle(o + const Offset(58, 30), 1, fill);
            canvas.drawCircle(o + const Offset(72, 70), 1.2, fill);
            fill.color = gold.withValues(alpha: .5 * fade);
            canvas.drawCircle(o + const Offset(30, 62), 2, fill);
          default:
        }
      }
    }
  }

  @override
  bool shouldRepaint(PatternPainter old) => old.p != p || old.fade != fade;
}

// a flat chunky box: solid face with a darker bottom edge
// In the «Bright» style the edge becomes a soft shadow.
BoxDecoration chunky(Color face, Color edge, {double radius = 16, double depth = 4, Border? border}) => isBright
    ? BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(radius + 2),
        boxShadow: [BoxShadow(color: (isDark ? Colors.black : const Color(0xFF46145A)).withValues(alpha: isDark ? .3 : .14), blurRadius: depth * 3, offset: Offset(0, depth))],
      )
    : BoxDecoration(
        color: face,
        borderRadius: BorderRadius.circular(radius),
        border: border,
        boxShadow: [BoxShadow(color: edge, offset: Offset(0, depth))],
      );

// a screen over its backdrop: the «Bright» mesh fills the whole screen, under the status bar too
Widget withBackdrop(ChapterTheme th, Widget scaffold) =>
    th.mesh == null ? scaffold : Stack(children: [Positioned.fill(child: Backdrop(th)), scaffold]);
