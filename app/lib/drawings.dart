import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// What can lie on the table, and the pictures of activities and interests.
enum Thing { cup, tea, cookies, cards, games, food, walk, ball }

/// A thing on the table. The table is a 400 by 400 square with its centre at
/// 200, 200; angles are in degrees, clockwise from the top.
@immutable
class Placed {
  Placed(this.thing, double angle, double distance, {this.scale = 1, this.turn = 0})
      : at = tablePoint(angle, distance);

  const Placed.at(this.thing, this.at, {this.scale = 1, this.turn = 0});

  final Thing thing;
  final Offset at;
  final double scale;
  final double turn;

  @override
  bool operator ==(Object other) =>
      other is Placed && other.thing == thing && other.at == at && other.scale == scale && other.turn == turn;

  @override
  int get hashCode => Object.hash(thing, at, scale, turn);
}

Offset tablePoint(double angle, double distance) {
  final a = (angle - 90) * pi / 180;
  return Offset(200 + distance * cos(a), 200 + distance * sin(a));
}

/// The café table seen from above, the one picture of the app. Teal chairs are
/// taken, the orange one is yours, grey ones are open.
class TableArt extends StatelessWidget {
  const TableArt({
    super.key,
    required this.size,
    this.taken = const [],
    this.mine = const [],
    this.open = const [],
    this.things = const [],
    this.lamp = 1,
    this.day,
    this.seats = const [],
    this.still = false,
  });

  final double size;
  final List<double> taken;
  final List<double> mine;
  final List<double> open;
  final List<Placed> things;

  /// From 0 to 1. Low while waiting, full when there is a group.
  final double lamp;

  /// Daylight or evening. Follows light and dark mode when null.
  final bool? day;

  /// Name cards, by angle, drawn over the table.
  final List<(double, Widget)> seats;

  /// Without the opening, when the same table is already on the screen.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final still = this.still || MediaQuery.disableAnimationsOf(context);
    final isDay = day ?? Theme.of(context).brightness == Brightness.light;
    return SizedBox.square(
      dimension: size,
      child: FittedBox(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: Duration(milliseconds: still ? 0 : 1100),
          builder: (context, t, _) => SizedBox.square(
            dimension: 400,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ExcludeSemantics(
                  child: CustomPaint(
                    size: const Size.square(400),
                    painter: _TablePainter(
                      taken: taken, mine: mine, open: open, things: things, lamp: lamp, day: isDay, t: t),
                  ),
                ),
                for (final (i, (angle, card)) in seats.indexed)
                  Positioned(
                    left: tablePoint(angle, 106).dx - 43,
                    top: tablePoint(angle, 106).dy - 22 - 16 * (1 - _drop(i, t)),
                    child: Opacity(opacity: _drop(i, t), child: card),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _drop(int i, double t) =>
      Interval(0.1 + 0.08 * i, 0.5 + 0.08 * i, curve: Curves.easeOutCubic).transform(t);
}

class _TablePainter extends CustomPainter {
  const _TablePainter({
    required this.taken,
    required this.mine,
    required this.open,
    required this.things,
    required this.lamp,
    required this.day,
    required this.t,
  });

  final List<double> taken, mine, open;
  final List<Placed> things;
  final double lamp;
  final bool day;

  /// Progress of the opening: the chairs come in and the lamp goes up.
  final double t;

  static const _centre = Offset(200, 200);

  @override
  void paint(Canvas canvas, Size size) {
    final light = lamp * (0.15 + 0.85 * Curves.easeOut.transform(t));
    if (!day) _glow(canvas, 270, light, const [(0.5, Color(0x4DFFB067)), (0.78, Color(0x17E88A4A)), (1, Color(0x00E88A4A))]);

    final slide = 34 * (1 - const Interval(0, 0.65, curve: Curves.easeOutCubic).transform(t));
    final green = day
        ? const (Color(0xFF0B4F55), Color(0xFF5FAFAE), Color(0xFF7FC9C6))
        : const (AppColors.others, Color(0xFF1F5A5C), Color(0xFF2C7073));
    for (final a in taken) {
      _chair(canvas, a, 176 + slide, green);
    }
    for (final a in mine) {
      _chair(canvas, a, 192 + slide, const (AppColors.mine, Color(0xFFB9672F), Color(0xFFE08E4C)));
    }
    for (final a in open) {
      _chair(canvas, a, 192 + slide, day
          ? const (Color(0xFFB9C7C4), Color(0xFFDCE4E1), Color(0xFFE8EEEB))
          : const (Color(0xFF4F666A), Color(0xFF1B2C30), Color(0xFF22363A)));
    }

    canvas.drawCircle(const Offset(204, 210), 166, Paint()..color = Colors.black.withValues(alpha: day ? 0.16 : 0.4));
    canvas.drawCircle(_centre, 166, Paint()..color = Color(day ? 0xFFA86B3D : 0xFF3E1C10));
    _glow(canvas, 164, 1, day
        ? const [(0, Color(0xFFF0C08D)), (0.6, Color(0xFFDDA06A)), (1, Color(0xFFC58450))]
        : const [(0, Color(0xFFD08A50)), (0.6, Color(0xFFA35C32)), (1, Color(0xFF6A351F))]);
    _grain(canvas);
    _glow(canvas, 164, light, const [(0, Color(0x9EFFE3B8)), (0.45, Color(0x38FFC58A)), (1, Color(0x00FFB067))]);
    canvas.drawCircle(_centre, 163, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0x59FFE3B8));

    for (final p in things) {
      canvas.save();
      canvas.translate(p.at.dx, p.at.dy);
      canvas.rotate(p.turn * pi / 180);
      canvas.scale(p.scale);
      drawThing(canvas, p.thing, cream: day ? Colors.white : const Color(0xFFF6EEDF));
      canvas.restore();
    }
    if (!day && lamp < 0.8) {
      canvas.drawCircle(_centre, 164, Paint()..color = AppColors.night.withValues(alpha: 0.5 * (1 - lamp) + 0.1));
    }
  }

  void _glow(Canvas canvas, double radius, double strength, List<(double, Color)> stops) {
    canvas.drawCircle(_centre, radius, Paint()
      ..shader = RadialGradient(
        colors: [for (final (_, c) in stops) c.withValues(alpha: c.a * strength)],
        stops: [for (final (at, _) in stops) at.toDouble()],
      ).createShader(Rect.fromCircle(center: _centre, radius: radius)));
  }

  void _grain(Canvas canvas) {
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: _centre, radius: 164)));
    const planks = [0x0D000000, 0x08FFFFFF, 0x08000000, 0x0BFFFFFF, 0x0D000000, 0x05FFFFFF, 0x0F000000, 0x08FFFFFF];
    final seam = Paint()..color = const Color(0xFF2A120A).withValues(alpha: day ? 0.16 : 0.28);
    for (final (i, color) in planks.indexed) {
      final x = 36.0 + 42 * i;
      canvas.drawRect(Rect.fromLTWH(x, 30, 42, 340), Paint()..color = Color(color));
      canvas.drawLine(Offset(x, 30), Offset(x, 370), seam);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x1F2A120A);
    const grain = [
      (52, 6), (64, -5), (96, 8), (108, 5), (136, -7), (178, 6), (190, 9),
      (222, -6), (236, 5), (262, 7), (276, -8), (304, 6), (318, -4), (346, 7),
    ];
    for (final (x, d) in grain) {
      canvas.drawPath(
        Path()
          ..moveTo(x.toDouble(), 30)
          ..relativeCubicTo(d.toDouble(), 90, -d.toDouble(), 190, d / 2, 340),
        line);
    }
    canvas.restore();
  }

  void _chair(Canvas canvas, double angle, double distance, (Color, Color, Color) colors) {
    final (back, seat, highlight) = colors;
    canvas.save();
    canvas.translate(200, 200);
    canvas.rotate(angle * pi / 180);
    canvas.translate(0, -distance);
    _box(canvas, -31, -20, 66, 62, 24, Colors.black.withValues(alpha: day ? 0.14 : 0.28));
    _box(canvas, -32, -24, 64, 60, 22, seat);
    _box(canvas, -25, -15, 50, 44, 16, highlight);
    _box(canvas, -34, -30, 68, 15, 7.5, back);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TablePainter old) =>
      old.t != t ||
      old.day != day ||
      old.lamp != lamp ||
      !listEquals(old.taken, taken) ||
      !listEquals(old.mine, mine) ||
      !listEquals(old.open, open) ||
      !listEquals(old.things, things);
}

void _box(Canvas canvas, double x, double y, double w, double h, double r, Color color) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = color);

void _dot(Canvas canvas, double x, double y, double r, Color color) =>
    canvas.drawCircle(Offset(x, y), r, Paint()..color = color);

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeWidth = width
  ..color = color;

/// Draws a thing about 44 wide around the origin.
void drawThing(Canvas canvas, Thing thing, {Color cream = const Color(0xFFF6EEDF)}) {
  const shadow = Color(0x591A0A05);
  switch (thing) {
    case Thing.cup || Thing.tea:
      final china = thing == Thing.tea ? const Color(0xFFCFEBE8) : cream;
      canvas.drawOval(Rect.fromCenter(center: const Offset(4, 6), width: 42, height: 40), Paint()..color = shadow);
      _dot(canvas, 0, 0, 19, china);
      canvas.drawCircle(Offset.zero, 15, _stroke(const Color(0x1F1A0A05), 1));
      _box(canvas, 9, -3.5, 13, 7, 3.5, china);
      _dot(canvas, 0, 0, 12, china);
      canvas.drawCircle(Offset.zero, 12, _stroke(const Color(0x381A0A05), 1));
      _dot(canvas, 0, 0, 9.5, Color(thing == Thing.tea ? 0xFFB8752F : 0xFF3B2016));
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 7), 3.6, 1.1, false, _stroke(const Color(0xBFFFE2BD), 1.8));
    case Thing.cookies:
      canvas.drawOval(Rect.fromCenter(center: const Offset(4, 6), width: 48, height: 46), Paint()..color = shadow);
      _dot(canvas, 0, 0, 22, const Color(0xFF2F7476));
      _dot(canvas, 0, 0, 17, const Color(0xFF3A8586));
      _dot(canvas, -4, -3, 9, const Color(0xFFD99A58));
      _dot(canvas, 6, 5, 8.5, const Color(0xFFE5AC6B));
      for (final (x, y) in const [(-7, -5), (-2, -1), (-3, -7), (4, 3), (9, 6), (5, 9)]) {
        _dot(canvas, x.toDouble(), y.toDouble(), 1.4, const Color(0xFF5B2F1B));
      }
    case Thing.cards:
      _box(canvas, -13, -17, 32, 42, 5, shadow);
      canvas.save();
      canvas.rotate(14 * pi / 180);
      _box(canvas, -16, -21, 32, 42, 5, AppColors.others);
      canvas.restore();
      _box(canvas, -16, -21, 32, 42, 5, AppColors.paper);
      // Six short strokes: six seats around a table.
      final seat = _stroke(const Color(0xFF0B4F55), 3.5)..strokeCap = StrokeCap.butt;
      for (var i = 0; i < 6; i++) {
        canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: 6.5), i * pi / 3, 0.65, false, seat);
      }
    case Thing.games:
      _box(canvas, -20, -20, 40, 40, 7, AppColors.paper);
      for (var i = 0; i < 16; i++) {
        final (x, y) = (i % 4, i ~/ 4);
        if ((x + y).isOdd) _box(canvas, -15 + x * 7.5, -15 + y * 7.5, 7.5, 7.5, 0, const Color(0xFF2F7476));
      }
      _dot(canvas, 4, -4, 5, AppColors.mine);
      _dot(canvas, -11, 11, 5, AppColors.ink);
    case Thing.food:
      _dot(canvas, 0, 0, 21, const Color(0xFFF6EEDF));
      _dot(canvas, 0, 0, 15.5, const Color(0xFFD98B4A));
      for (final (x, y) in const [(-10.0, -3.0), (-11.0, 4.0)]) {
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..relativeCubicTo(5, -6, 8, 5, 13, -1)
            ..relativeCubicTo(3, -2, 6, 2, 8, 0),
          _stroke(const Color(0xFFFFE3B8), 2.5));
      }
      _dot(canvas, 4, -8, 3, const Color(0xFF5E9A5A));
      _dot(canvas, -5, 9, 2.5, const Color(0xFF5E9A5A));
    case Thing.walk:
      _dot(canvas, 0, 0, 21, const Color(0xFF5E9A6A));
      canvas.drawPath(
        Path()
          ..moveTo(-9, 19)
          ..cubicTo(-13, 6, 9, 5, 3, -6)
          ..cubicTo(-1, -13, 6, -17, 8, -19.5),
        _stroke(const Color(0xFFF6EEDF), 7)..strokeCap = StrokeCap.butt);
      _dot(canvas, -10, -7, 5.5, const Color(0xFF3F7650));
      _dot(canvas, 12, 7, 5, const Color(0xFF3F7650));
    case Thing.ball:
      _dot(canvas, 0, 0, 21, const Color(0xFFF6EEDF));
      canvas.drawPath(
        Path()..addPolygon(const [Offset(0, -8), Offset(8, -2), Offset(5, 7.5), Offset(-5, 7.5), Offset(-8, -2)], true),
        Paint()..color = AppColors.ink);
      final seam = _stroke(AppColors.ink, 2.5)..strokeCap = StrokeCap.butt;
      for (final (a, b) in const [
        (Offset(0, -8), Offset(0, -21)), (Offset(8, -2), Offset(20, -6)), (Offset(5, 7.5), Offset(12, 17.5)),
        (Offset(-5, 7.5), Offset(-12, 17.5)), (Offset(-8, -2), Offset(-20, -6)),
      ]) {
        canvas.drawLine(a, b, seam);
      }
  }
}

/// One thing on its own, as a picture beside or above words.
class Drawing extends StatelessWidget {
  const Drawing(this.thing, {super.key, this.size = 50, this.turn = 30});

  final Thing thing;
  final double size;
  final double turn;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(size: Size.square(size), painter: _ThingPainter(thing, turn)),
      );
}

class _ThingPainter extends CustomPainter {
  const _ThingPainter(this.thing, this.turn);

  final Thing thing;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 52);
    // Only cups have a handle that looks better turned.
    if (thing == Thing.cup || thing == Thing.tea) canvas.rotate(turn * pi / 180);
    drawThing(canvas, thing);
  }

  @override
  bool shouldRepaint(_ThingPainter old) => old.thing != thing || old.turn != turn;
}

/// Small chairs in rows, filled as people join a city's waitlist.
class ChairGrid extends StatelessWidget {
  const ChairGrid({super.key, required this.taken, required this.total});

  final int taken;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final day = Theme.of(context).brightness == Brightness.light;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = (box.maxWidth + 7) / 12;
          return CustomPaint(
            size: Size(box.maxWidth, (cell - 7) * 26 / 24 * (total / 12).ceil() + 9 * ((total / 12).ceil() - 1)),
            painter: _ChairGridPainter(
              taken: taken,
              total: total,
              seat: Color(day ? 0xFF5FAFAE : 0xFF2C7073),
              back: Color(day ? 0xFF0B4F55 : 0xFF86D3D0),
              empty: c.divider,
            ),
          );
        },
      ),
    );
  }
}

class _ChairGridPainter extends CustomPainter {
  const _ChairGridPainter({
    required this.taken, required this.total, required this.seat, required this.back, required this.empty});

  final int taken;
  final int total;
  final Color seat, back, empty;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = (size.width + 7) / 12;
    final unit = (cell - 7) / 24;
    for (var i = 0; i < total; i++) {
      canvas.save();
      canvas.translate((i % 12) * cell, (i ~/ 12) * (26 * unit + 9));
      canvas.scale(unit);
      _box(canvas, 2, 7, 20, 18, 7, i < taken ? seat : empty);
      _box(canvas, 1, 1, 22, 7, 3.5, i < taken ? back : empty);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ChairGridPainter old) =>
      old.taken != taken || old.total != total || old.seat != seat || old.empty != empty;
}
