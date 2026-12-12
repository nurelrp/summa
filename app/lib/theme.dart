// Colours, fonts and the look of every chapter: bright flat style with chunky bottom edges.
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

const acc = Color(0xFFFF5A3C), accD = Color(0xFFD63F22);
const ok = Color(0xFF2FBF71), okD = Color(0xFF21985A);
const gold = Color(0xFFFFC21A), goldD = Color(0xFFD49C00);
const gemC = Color(0xFFA560E8), gemD = Color(0xFF7F42BF);

// Nunito is a variable font: the weight is set through the 'wght' axis
TextStyle nunito(double size, {int weight = 800, Color? color, double? height, double? spacing}) => TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      fontWeight: FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
      fontVariations: [FontVariation('wght', weight.toDouble())],
      color: color,
      height: height,
      letterSpacing: spacing,
    );

// digit colours: face and bottom edge
const digitColors = <int, (Color, Color)>{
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
Color digitText(int v) => v == 6 ? const Color(0xFF5A3F00) : Colors.white;

// chapter colours and icons
const chColors = [
  Color(0xFFFF5A3C), Color(0xFF5EC8F8), Color(0xFF9AA3B0), Color(0xFFFFC21A), Color(0xFFA560E8),
  Color(0xFF2FBF71), Color(0xFF5B6478), Color(0xFF14B8A6), Color(0xFFFF8A1F), Color(0xFF2D5BD8),
];
Color darker(Color c, [double f = .3]) => Color.lerp(c, Colors.black, f)!;
Color chText(int ci) => ci == 1 ? const Color(0xFF0B4F70) : ci == 3 ? const Color(0xFF5A3F00) : Colors.white;

enum Pattern { plus, snow, pebbles, cross, diamonds, grid, keyholes, stairs, hazard, stars, none }

class ChapterTheme {
  final Color bg, card, line, line2, ink, muted, frame, frameD;
  final Pattern pattern;
  final bool dark;
  final double frameWidth;
  final BorderRadius frameRadius;
  const ChapterTheme({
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
    this.frameRadius = const BorderRadius.all(Radius.circular(24)),
  });
}

const baseTheme = ChapterTheme(
  bg: Color(0xFFF6F7FB), line: Color(0xFFE4E7EF), line2: Color(0xFFD3D8E4),
  frame: Color(0xFFE4E7EF), frameD: Color(0xFFE4E7EF), pattern: Pattern.none,
);

const themes = [
  ChapterTheme(bg: Color(0xFFFFF3EE), line: Color(0xFFF7DDD3), line2: Color(0xFFEFC9BB), frame: Color(0xFFFFC9B8), frameD: Color(0xFFFFB39D), pattern: Pattern.plus),
  ChapterTheme(bg: Color(0xFFEAF6FE), line: Color(0xFFD3EBFA), line2: Color(0xFFB9DEF5), frame: Color(0xFFA9DBF7), frameD: Color(0xFF7CC9F2), pattern: Pattern.snow, frameWidth: 3, frameRadius: BorderRadius.only(topLeft: Radius.circular(26), topRight: Radius.circular(26), bottomLeft: Radius.circular(20), bottomRight: Radius.circular(20))),
  ChapterTheme(bg: Color(0xFFF2EFE9), line: Color(0xFFE2DDD3), line2: Color(0xFFD2CBBF), frame: Color(0xFFCFC6B8), frameD: Color(0xFFB3A999), pattern: Pattern.pebbles, frameWidth: 4, frameRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(38), bottomLeft: Radius.circular(34), bottomRight: Radius.circular(26))),
  ChapterTheme(bg: Color(0xFFFFF8E2), line: Color(0xFFF5E6B8), line2: Color(0xFFECD696), frame: Color(0xFFFFD766), frameD: Color(0xFFE8B730), pattern: Pattern.cross),
  ChapterTheme(bg: Color(0xFFF5EEFF), line: Color(0xFFE8DCFA), line2: Color(0xFFD9C6F5), frame: Color(0xFFCFB2F3), frameD: Color(0xFFB48AE8), pattern: Pattern.diamonds, frameWidth: 3),
  ChapterTheme(bg: Color(0xFFEDF9F2), line: Color(0xFFD3EEDD), line2: Color(0xFFB9E2C9), frame: Color(0xFF9FDCB8), frameD: Color(0xFF5FC58C), pattern: Pattern.grid),
  ChapterTheme(bg: Color(0xFF252A37), card: Color(0xFF313848), line: Color(0xFF414A5E), line2: Color(0xFF4F596F), ink: Color(0xFFF1F3F8), muted: Color(0xFFA2ABBF), frame: Color(0xFF5B6478), frameD: Color(0xFF171B25), pattern: Pattern.keyholes, dark: true, frameWidth: 4),
  ChapterTheme(bg: Color(0xFFE8F8F6), line: Color(0xFFCDEEE9), line2: Color(0xFFB0E3DB), frame: Color(0xFF8FD9CD), frameD: Color(0xFF14B8A6), pattern: Pattern.stairs),
  ChapterTheme(bg: Color(0xFFFFF2E4), line: Color(0xFFF6DCC0), line2: Color(0xFFEDC79D), frame: Color(0xFFFF8A1F), frameD: Color(0xFF2B2F3A), pattern: Pattern.hazard, frameWidth: 7),
  ChapterTheme(bg: Color(0xFF141B3C), card: Color(0xFF1F2856), line: Color(0xFF2E3A72), line2: Color(0xFF3A478A), ink: Color(0xFFF3F5FF), muted: Color(0xFF9EA8D8), frame: gold, frameD: Color(0xFFB3860A), pattern: Pattern.stars, dark: true, frameWidth: 3),
];

// the background pattern of a chapter, tiled over the whole screen
class PatternPainter extends CustomPainter {
  final Pattern p;
  const PatternPainter(this.p);

  @override
  void paint(Canvas canvas, Size size) {
    if (p == Pattern.none) return;
    if (p == Pattern.hazard) {
      final paint = Paint()..color = const Color(0xFFFF8A1F).withValues(alpha: .07);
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
    final step = switch (p) { Pattern.grid => 28.0, Pattern.cross || Pattern.plus => 50.0, Pattern.stars => 80.0, _ => 64.0 };
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint();
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        final o = Offset(x, y);
        switch (p) {
          case Pattern.plus:
            stroke
              ..color = acc.withValues(alpha: .13)
              ..strokeWidth = 4;
            canvas.drawLine(o + const Offset(25, 19), o + const Offset(25, 31), stroke);
            canvas.drawLine(o + const Offset(19, 25), o + const Offset(31, 25), stroke);
          case Pattern.snow:
            stroke
              ..color = const Color(0xFF5EC8F8).withValues(alpha: .28)
              ..strokeWidth = 3;
            for (final (cx, cy, rr) in const [(18.0, 20.0, 10.0), (48.0, 50.0, 7.0)]) {
              for (var a = 0; a < 3; a++) {
                final ang = a * math.pi / 3 + math.pi / 2;
                final d = Offset(math.cos(ang), math.sin(ang)) * rr;
                canvas.drawLine(o + Offset(cx, cy) - d, o + Offset(cx, cy) + d, stroke);
              }
            }
          case Pattern.pebbles:
            fill.color = const Color(0xFF8F8778).withValues(alpha: .14);
            canvas.drawOval(Rect.fromCenter(center: o + const Offset(14, 16), width: 20, height: 13), fill);
            canvas.drawOval(Rect.fromCenter(center: o + const Offset(46, 44), width: 14, height: 10), fill);
            canvas.drawOval(Rect.fromCenter(center: o + const Offset(54, 12), width: 8, height: 6), fill);
          case Pattern.cross:
            stroke
              ..color = const Color(0xFFE0A800).withValues(alpha: .22)
              ..strokeWidth = 4;
            canvas.drawLine(o + const Offset(19, 19), o + const Offset(31, 31), stroke);
            canvas.drawLine(o + const Offset(31, 19), o + const Offset(19, 31), stroke);
          case Pattern.diamonds:
            fill.color = gemC.withValues(alpha: .13);
            canvas.save();
            canvas.translate(o.dx + 32, o.dy + 32);
            canvas.rotate(math.pi / 4);
            canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-7, -7, 14, 14), const Radius.circular(3)), fill);
            canvas.restore();
          case Pattern.grid:
            stroke
              ..color = ok.withValues(alpha: .16)
              ..strokeWidth = 1;
            canvas.drawLine(o, o + Offset(step, 0), stroke);
            canvas.drawLine(o, o + Offset(0, step), stroke);
          case Pattern.keyholes:
            fill.color = Colors.white.withValues(alpha: .045);
            canvas.drawCircle(o + const Offset(32, 27), 6, fill);
            canvas.drawPath(
                Path()
                  ..moveTo(o.dx + 29.5, o.dy + 30)
                  ..lineTo(o.dx + 34.5, o.dy + 30)
                  ..lineTo(o.dx + 36.5, o.dy + 40)
                  ..lineTo(o.dx + 27.5, o.dy + 40)
                  ..close(),
                fill);
          case Pattern.stairs:
            stroke
              ..color = const Color(0xFF14B8A6).withValues(alpha: .2)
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
            fill.color = Colors.white.withValues(alpha: .5);
            canvas.drawCircle(o + const Offset(10, 12), 1.5, fill);
            canvas.drawCircle(o + const Offset(58, 30), 1, fill);
            canvas.drawCircle(o + const Offset(72, 70), 1.2, fill);
            fill.color = gold.withValues(alpha: .5);
            canvas.drawCircle(o + const Offset(30, 62), 2, fill);
          default:
        }
      }
    }
  }

  @override
  bool shouldRepaint(PatternPainter old) => old.p != p;
}

// a flat chunky box: solid face with a darker bottom edge
BoxDecoration chunky(Color face, Color edge, {double radius = 16, double depth = 4, Border? border}) => BoxDecoration(
      color: face,
      borderRadius: BorderRadius.circular(radius),
      border: border,
      boxShadow: [BoxShadow(color: edge, offset: Offset(0, depth))],
    );
