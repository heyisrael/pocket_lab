import 'dart:math' as math;
import 'package:flutter/material.dart';

@immutable
class LabColors extends ThemeExtension<LabColors> {
  const LabColors({
    required this.bg,
    required this.panel,
    required this.soft,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.ok,
  });
  final Color bg,
      panel,
      soft,
      ink,
      muted,
      line,
      accent,
      accentSoft,
      onAccent,
      ok;
  static const light = LabColors(
    bg: Color(0xfff8f8fa),
    panel: Colors.white,
    soft: Color(0xfff1f2f5),
    ink: Color(0xff252731),
    muted: Color(0xff6b6f7c),
    line: Color(0xffe4e6ec),
    accent: Color(0xffb84f38),
    accentSoft: Color(0xfffaece6),
    onAccent: Colors.white,
    ok: Color(0xff3f7a63),
  );
  static const dark = LabColors(
    bg: Color(0xff15171c),
    panel: Color(0xff1d2027),
    soft: Color(0xff262a33),
    ink: Color(0xffeceef5),
    muted: Color(0xffa3a9b6),
    line: Color(0xff2e333d),
    accent: Color(0xffe99b83),
    accentSoft: Color(0xff382c28),
    onAccent: Color(0xff15171c),
    ok: Color(0xff91c7ac),
  );
  static LabColors of(BuildContext context) =>
      Theme.of(context).extension<LabColors>()!;
  @override
  LabColors copyWith() => this;
  @override
  LabColors lerp(covariant LabColors? other, double t) =>
      t < .5 ? this : other ?? this;
}

ThemeData labTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? LabColors.dark : LabColors.light;
  return ThemeData(
    brightness: brightness,
    extensions: [c],
    scaffoldBackgroundColor: c.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
    ).copyWith(primary: c.accent, surface: c.panel, onSurface: c.ink),
    textTheme: TextTheme(
      bodyMedium: TextStyle(fontSize: 14, height: 1.6, color: c.ink),
      bodySmall: TextStyle(fontSize: 12, height: 1.6, color: c.muted),
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    dividerColor: c.line,
  );
}

TextStyle type(
  BuildContext context, {
  double size = 14,
  bool bold = false,
  Color? color,
  double? height,
  double spacing = 0,
}) => TextStyle(
  fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily ?? 'Roboto',
  fontSize: size,
  fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
  color: color ?? LabColors.of(context).ink,
  height: height ?? 1.6,
  letterSpacing: spacing,
);

class LabCard extends StatelessWidget {
  const LabCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.selected = false,
    this.radius = 16,
    this.dashed = false,
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool selected, dashed;
  final double radius;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final c = LabColors.of(context);
    return CustomPaint(
      foregroundPainter: dashed ? _DashedBorder(c.line, radius) : null,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? c.panel,
          border: dashed
              ? null
              : Border.all(color: selected ? c.accent : c.line),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    );
  }
}

class LabButton extends StatelessWidget {
  const LabButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.primary = false,
    this.link = false,
    this.full = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool primary, link, full;
  @override
  Widget build(BuildContext context) {
    final c = LabColors.of(context);
    final fg = primary
        ? c.panel
        : link
        ? c.accent
        : c.ink;
    return Opacity(
      opacity: onPressed == null ? .5 : 1,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        child: Material(
          color: primary ? c.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: full ? double.infinity : null,
              constraints: BoxConstraints(minHeight: link ? 40 : 44),
              padding: EdgeInsets.symmetric(
                horizontal: link ? 0 : 16,
                vertical: link ? 8 : 12,
              ),
              decoration: BoxDecoration(
                border: !primary && !link ? Border.all(color: c.line) : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: full ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    LabIcon(icon!, size: 16, color: fg),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: type(context, bold: !link, color: fg),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IconTap extends StatelessWidget {
  const IconTap(this.icon, {super.key, required this.label, this.onTap});
  final String icon, label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: LabIcon(icon, color: LabColors.of(context).muted),
          ),
        ),
      ),
    ),
  );
}

class Tile extends StatelessWidget {
  const Tile(this.icon, {super.key, this.size = 40});
  final String icon;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = LabColors.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(size == 32 ? 8 : 12),
      ),
      alignment: Alignment.center,
      child: LabIcon(icon, color: c.accent),
    );
  }
}

class LabChip extends StatelessWidget {
  const LabChip(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final c = LabColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label, style: type(context, size: 12, color: c.muted)),
    );
  }
}

class LabIcon extends StatelessWidget {
  const LabIcon(this.name, {super.key, this.size = 20, this.color});
  final String name;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _IconPainter(name, color ?? LabColors.of(context).ink),
    ),
  );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.name, this.color);
  final String name;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double a, double b) =>
        canvas.drawLine(Offset(x, y), Offset(a, b), p);
    void path(List<Offset> points, {bool close = false}) {
      final q = Path()..addPolygon(points, close);
      canvas.drawPath(q, p);
    }

    switch (name) {
      case 'spark':
        path([
          const Offset(12, 3),
          const Offset(14.4, 9.6),
          const Offset(21, 12),
          const Offset(14.4, 14.4),
          const Offset(12, 21),
          const Offset(9.6, 14.4),
          const Offset(3, 12),
          const Offset(9.6, 9.6),
        ], close: true);
      case 'chat':
        canvas.drawPath(
          Path()
            ..moveTo(20, 11.5)
            ..arcToPoint(
              const Offset(11.5, 20),
              radius: const Radius.circular(8.5),
            )
            ..lineTo(4, 20)
            ..lineTo(5.3, 16)
            ..arcToPoint(
              const Offset(20, 11.5),
              radius: const Radius.circular(8.5),
              largeArc: true,
            ),
          p,
        );
      case 'lines':
        line(5, 5, 19, 5);
        line(5, 10, 19, 10);
        line(5, 15, 14, 15);
        line(5, 20, 11, 20);
      case 'pen':
        path([
          const Offset(4, 16),
          const Offset(3, 21),
          const Offset(8, 20),
          const Offset(20, 8),
          const Offset(16, 4),
        ], close: true);
        line(14, 6, 18, 10);
      case 'language':
        line(3, 5, 15, 5);
        line(9, 2, 9, 5);
        canvas.drawPath(
          Path()
            ..moveTo(5, 8)
            ..cubicTo(7, 13, 9, 14, 14, 16)
            ..moveTo(13, 5)
            ..cubicTo(12, 11, 9, 15, 3, 18),
          p,
        );
        path([const Offset(15, 21), const Offset(19, 9), const Offset(23, 21)]);
        line(17, 17, 22, 17);
      case 'chip':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(6, 6, 12, 12),
            const Radius.circular(3),
          ),
          p,
        );
        line(9, 2, 9, 6);
        line(15, 2, 15, 6);
        line(9, 18, 9, 22);
        line(15, 18, 15, 22);
        line(2, 9, 6, 9);
        line(2, 15, 6, 15);
        line(18, 9, 22, 9);
        line(18, 15, 22, 15);
      case 'chart':
        line(4, 20, 4, 11);
        line(12, 20, 12, 4);
        line(20, 20, 20, 8);
      case 'arrow':
        line(5, 12, 19, 12);
        path([const Offset(14, 7), const Offset(19, 12), const Offset(14, 17)]);
      case 'down':
        path([const Offset(6, 9), const Offset(12, 15), const Offset(18, 9)]);
      case 'back':
        path([const Offset(14, 6), const Offset(8, 12), const Offset(14, 18)]);
      case 'up':
        line(12, 19, 12, 5);
        path([const Offset(6, 11), const Offset(12, 5), const Offset(18, 11)]);
      case 'moon':
        canvas.drawPath(
          Path()
            ..moveTo(20, 15.5)
            ..arcToPoint(const Offset(8.5, 4), radius: const Radius.circular(9))
            ..arcToPoint(
              const Offset(20, 15.5),
              radius: const Radius.circular(9),
              largeArc: true,
              clockwise: false,
            ),
          p,
        );
      case 'sun':
        canvas.drawCircle(const Offset(12, 12), 4, p);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(12 + 8 * math.cos(a), 12 + 8 * math.sin(a)),
            Offset(12 + 10 * math.cos(a), 12 + 10 * math.sin(a)),
            p,
          );
        }
      case 'sliders':
        line(4, 7, 11, 7);
        line(15, 7, 20, 7);
        line(4, 17, 7, 17);
        line(11, 17, 20, 17);
        canvas.drawCircle(const Offset(13, 7), 2, p);
        canvas.drawCircle(const Offset(9, 17), 2, p);
      case 'plus':
        line(12, 5, 12, 19);
        line(5, 12, 19, 12);
      case 'close':
        line(6, 6, 18, 18);
        line(6, 18, 18, 6);
      case 'folder':
        path([
          const Offset(3, 7),
          const Offset(3, 5),
          const Offset(10, 5),
          const Offset(12, 8),
          const Offset(21, 8),
          const Offset(21, 20),
          const Offset(3, 20),
        ], close: true);
      case 'download':
        line(12, 3, 12, 15);
        path([const Offset(7, 10), const Offset(12, 15), const Offset(17, 10)]);
        path([
          const Offset(4, 16),
          const Offset(4, 21),
          const Offset(20, 21),
          const Offset(20, 16),
        ]);
      case 'copy':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8, 8, 12, 13),
            const Radius.circular(2),
          ),
          p,
        );
        path([
          const Offset(16, 8),
          const Offset(16, 3),
          const Offset(3, 3),
          const Offset(3, 16),
          const Offset(8, 16),
        ]);
      case 'check':
        path([const Offset(5, 12), const Offset(9, 16), const Offset(19, 6)]);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.name != name || old.color != color;
}

class OrbitArt extends StatefulWidget {
  const OrbitArt({super.key, this.size = 120, this.mark = false});
  final double size;
  final bool mark;
  @override
  State<OrbitArt> createState() => _OrbitArtState();
}

class _OrbitArtState extends State<OrbitArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.mark ? 6 : 24),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      animation.stop();
    } else if (!animation.isAnimating) {
      animation.repeat();
    }
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => CustomPaint(
          painter: _OrbitPainter(
            animation.value,
            LabColors.of(context),
            widget.mark,
          ),
        ),
      ),
    ),
  );
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.phase, this.colors, this.mark);
  final double phase;
  final LabColors colors;
  final bool mark;
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    canvas.translate(c.dx, c.dy);
    if (mark) {
      final s = size.width / 120;
      canvas.scale(s);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-60, -60, 120, 120),
          const Radius.circular(28),
        ),
        Paint()..color = colors.accent,
      );
      canvas.drawCircle(
        Offset.zero,
        28,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = colors.onAccent,
      );
      canvas.drawCircle(Offset.zero, 9, Paint()..color = colors.onAccent);
      canvas.drawCircle(
        Offset(
          28 * math.cos(phase * 2 * math.pi),
          28 * math.sin(phase * 2 * math.pi),
        ),
        6,
        Paint()..color = colors == LabColors.dark ? colors.bg : colors.ink,
      );
    } else {
      canvas.scale(size.width / 160);
      for (final angle in [-25, 35, 95]) {
        canvas.save();
        canvas.rotate(angle * math.pi / 180 + phase * 2 * math.pi);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 130, height: 46),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = colors.accent.withValues(alpha: .5),
        );
        canvas.restore();
      }
      canvas.drawCircle(Offset.zero, 26, Paint()..color = colors.accent);
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.phase != phase || old.colors != colors;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key});
  @override
  Widget build(BuildContext context) {
    final c = LabColors.of(context);
    final s = type(context, size: 36, bold: true, spacing: -1.08, height: 1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('p', style: s),
        CustomPaint(size: const Size(28, 28), painter: _WordAtom(c)),
        Text('cket', style: s),
        const SizedBox(width: 12),
        Text('lab', style: s.copyWith(color: c.accent)),
      ],
    );
  }
}

class _WordAtom extends CustomPainter {
  _WordAtom(this.c);
  final LabColors c;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      const Offset(14, 14),
      9,
      Paint()
        ..color = c.ink
        ..strokeWidth = 4.1
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(const Offset(14, 14), 3.3, Paint()..color = c.accent);
  }

  @override
  bool shouldRepaint(_WordAtom old) => old.c != c;
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.color, this.radius);
  final Color color;
  final double radius;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 8) {
        canvas.drawPath(
          metric.extractPath(start, math.min(start + 4, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) =>
      old.color != color || old.radius != radius;
}
