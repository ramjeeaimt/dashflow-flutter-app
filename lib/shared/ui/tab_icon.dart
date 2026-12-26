import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/core/theme/app_dimens.dart';
import 'package:flutter/material.dart';

/// The pictures of the bottom bar. They are made of lines and not taken from an
/// icon font, because [TabIconView] draws them stroke by stroke. All of them
/// are designed on a square of 24.
enum TabIcon {
  home,
  clock,
  person,
  people,
  note,
  calendar;

  static const double _side = 24;

  static Path _line(List<Offset> points) => Path()..addPolygon(points, false);

  static Path _circle(double x, double y, double radius) =>
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: radius));

  static Path _box(double left, double top, double right, double bottom) =>
      Path()..addRRect(
        RRect.fromLTRBR(left, top, right, bottom, const Radius.circular(5)),
      );

  /// A head over soft, round shoulders that go from [top] to [bottom].
  static Path _figure(
    double x, {
    required double head,
    required double headRadius,
    required double top,
    required double bottom,
    required double halfWidth,
  }) {
    final widest = top + (bottom - top) * 0.6;
    final bend = halfWidth * 0.55;
    return _circle(x, head, headRadius)
      ..moveTo(x - halfWidth, widest)
      ..cubicTo(x - halfWidth, top + 1.4, x - bend, top, x, top)
      ..cubicTo(x + bend, top, x + halfWidth, top + 1.4, x + halfWidth, widest)
      ..cubicTo(x + halfWidth, bottom - 0.4, x + bend, bottom, x, bottom)
      ..cubicTo(
        x - bend,
        bottom,
        x - halfWidth,
        bottom - 0.4,
        x - halfWidth,
        widest,
      )
      ..close();
  }

  /// The outline.
  Path get _body => switch (this) {
    home =>
      Path()
        ..moveTo(10, 3.7)
        ..quadraticBezierTo(12, 2.2, 14, 3.7)
        ..lineTo(19.2, 7.7)
        ..quadraticBezierTo(20.9, 9, 20.9, 11.2)
        ..lineTo(20.9, 16.4)
        ..quadraticBezierTo(20.9, 21.2, 16.1, 21.2)
        ..lineTo(7.9, 21.2)
        ..quadraticBezierTo(3.1, 21.2, 3.1, 16.4)
        ..lineTo(3.1, 11.2)
        ..quadraticBezierTo(3.1, 9, 4.8, 7.7)
        ..close(),
    clock => _circle(12, 12, 9.2),
    person => _figure(
      12,
      head: 7,
      headRadius: 4.3,
      top: 13.9,
      bottom: 21.5,
      halfWidth: 7.8,
    ),
    people => _figure(
      9,
      head: 7.4,
      headRadius: 3.8,
      top: 13.8,
      bottom: 20.8,
      halfWidth: 6.7,
    ),
    note => _box(4, 2.7, 20, 21.3),
    calendar => _box(3, 4.2, 21, 21.3),
  };

  /// Lines inside the outline.
  List<Path> get _inside => switch (this) {
    home => [
      // A smile.
      Path()
        ..moveTo(8.7, 15)
        ..quadraticBezierTo(12, 18.4, 15.3, 15),
    ],
    clock => [
      _line(const [Offset(12, 7), Offset(12, 12.3), Offset(15.6, 14.3)]),
    ],
    note => [
      _line(const [Offset(8.3, 8), Offset(15.7, 8)]),
      _line(const [Offset(8.3, 12), Offset(15.7, 12)]),
      _line(const [Offset(8.3, 16), Offset(12.3, 16)]),
    ],
    calendar => [
      _line(const [Offset(3.4, 9.4), Offset(20.6, 9.4)]),
      _line(const [Offset(8.8, 15.1), Offset(11.1, 17.3), Offset(15.3, 13.1)]),
    ],
    person || people => const [],
  };

  /// Lines next to the outline.
  List<Path> get _outside => switch (this) {
    people => [
      Path()
        ..moveTo(15.9, 4)
        ..arcToPoint(
          const Offset(15.9, 10.8),
          radius: const Radius.circular(3.6),
        ),
      Path()
        ..moveTo(18.4, 14.2)
        ..cubicTo(20.8, 14.8, 22.2, 16, 22.2, 17.4)
        ..cubicTo(22.2, 18.9, 21, 19.9, 18.9, 20.2),
    ],
    calendar => [
      _line(const [Offset(8, 2.3), Offset(8, 5.9)]),
      _line(const [Offset(16, 2.3), Offset(16, 5.9)]),
    ],
    _ => const [],
  };
}

/// A [TabIcon] that draws itself when its tab opens: the faint lines run out
/// along their own way, come back in the brand colour, the outline first and the details after it.
class TabIconView extends StatefulWidget {
  final TabIcon icon;
  final bool open;
  final Color color;
  final Color openColor;
  const TabIconView(
    this.icon, {
    super.key,
    required this.open,
    required this.color,
    required this.openColor,
  });

  /// How long a picture draws itself, and the part of it in which the lines come
  /// back.
  static const duration = Duration(milliseconds: 800);
  static const comingBack = Interval(0.35, 1, curve: Curves.easeInOut);

  @override
  State<TabIconView> createState() => _TabIconViewState();
}

class _TabIconViewState extends State<TabIconView>
    with SingleTickerProviderStateMixin {
  late final _drawing = AnimationController(
    vsync: this,
    duration: TabIconView.duration,
    reverseDuration: const Duration(milliseconds: 200),
    // The tab the app starts on is simply there.
    value: widget.open ? 1 : 0,
  );

  @override
  void didUpdateWidget(TabIconView old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _drawing.value = widget.open ? 1 : 0;
    } else if (widget.open) {
      _drawing.forward(from: 0);
    } else {
      _drawing.reverse(from: 1);
    }
  }

  @override
  void dispose() {
    _drawing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(AppSize.tabIcon),
    painter: _TabIconPainter(widget, _drawing),
  );
}

class _TabIconPainter extends CustomPainter {
  final TabIconView view;
  final Animation<double> drawing;
  _TabIconPainter(this.view, this.drawing) : super(repaint: drawing);

  static const _thin = 1.6;
  static const _thick = 2.0;

  static const _runOut = Interval(0, 0.35, curve: Curves.easeIn);
  static const _comeBack = Interval(0.35, 0.85, curve: Curves.easeInOut);

  /// The small lines follow once most of the outline is there.
  static const _details = Interval(0.65, 1, curve: Curves.easeOut);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / TabIcon._side);
    final t = drawing.value;
    final body = view.icon._body;
    final inside = view.icon._inside;
    final outside = view.icon._outside;

    // Closing only fades back.
    if (!view.open || t == 1) {
      _stroke(
        canvas,
        [body, ...inside, ...outside],
        Color.lerp(view.color, view.openColor, t)!,
        width: _thin + (_thick - _thin) * t,
      );
      return;
    }

    final gone = _runOut.transform(t);
    if (gone < 1) {
      _stroke(
        canvas,
        [body, ...inside, ...outside],
        AppColors.faded(view.openColor),
        from: gone,
      );
      return;
    }
    _stroke(
      canvas,
      [body],
      view.openColor,
      to: _comeBack.transform(t),
      width: _thick,
    );
    _stroke(
      canvas,
      [...inside, ...outside],
      view.openColor,
      to: _details.transform(t),
      width: _thick,
    );
  }

  /// Draws the part of every line between [from] and [to], which run from 0 to
  /// 1 along the line.
  void _stroke(
    Canvas canvas,
    List<Path> paths,
    Color color, {
    double from = 0,
    double to = 1,
    double width = _thin,
  }) {
    if (from >= to) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final path in paths) {
      if (from == 0 && to == 1) {
        canvas.drawPath(path, paint);
        continue;
      }
      for (final line in path.computeMetrics()) {
        canvas.drawPath(
          line.extractPath(line.length * from, line.length * to),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TabIconPainter old) =>
      old.view != view || old.drawing != drawing;
}
