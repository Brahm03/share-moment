import 'package:flutter/material.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';

enum ZIconGlyph {
  add,
  addPhoto,
  arrowBack,
  arrowForward,
  bookmark,
  camera,
  chat,
  check,
  close,
  edit,
  explore,
  favorite,
  feed,
  gallery,
  lock,
  more,
  music,
  notifications,
  pause,
  person,
  play,
  public,
  search,
  send,
  share,
}

class ZAppIcon extends StatelessWidget {
  const ZAppIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
    this.strokeScale = 1.0,
  });

  final ZIconGlyph glyph;
  final double size;
  final Color? color;

  /// Залитый вариант глифа — для активных состояний навигации и акцентных
  /// мест. Там, где у глифа нет заливки, рисуется обычный контур.
  final bool filled;

  /// Множитель толщины штриха: `< 1` — линия тоньше (аккуратный «+» и другие
  /// мелкие глифы), `> 1` — жирнее. По умолчанию 1 — штатная толщина скина.
  final double strokeScale;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? Z.ink;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ZAppIconPainter(
          glyph: glyph,
          color: iconColor,
          vkStyle: Z.isVk,
          dark: Z.isDark,
          filled: filled,
          strokeScale: strokeScale,
        ),
      ),
    );
  }
}

class _ZAppIconPainter extends CustomPainter {
  const _ZAppIconPainter({
    required this.glyph,
    required this.color,
    required this.vkStyle,
    required this.dark,
    required this.filled,
    required this.strokeScale,
  });

  final ZIconGlyph glyph;
  final Color color;
  final bool vkStyle;
  final bool dark;
  final bool filled;
  final double strokeScale;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = (vkStyle ? 1.55 : 1.9) * size.width / 24 * strokeScale;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    void line(Offset a, Offset b) => canvas.drawLine(a, b, paint);

    double x(double v) => v * size.width / 24;
    double y(double v) => v * size.height / 24;

    switch (glyph) {
      case ZIconGlyph.add:
        line(Offset(x(12), y(5)), Offset(x(12), y(19)));
        line(Offset(x(5), y(12)), Offset(x(19), y(12)));
      case ZIconGlyph.close:
        line(Offset(x(6), y(6)), Offset(x(18), y(18)));
        line(Offset(x(18), y(6)), Offset(x(6), y(18)));
      case ZIconGlyph.check:
        final p = Path()
          ..moveTo(x(5), y(12.5))
          ..lineTo(x(10), y(17.5))
          ..lineTo(x(19), y(7.5));
        canvas.drawPath(p, paint);
      case ZIconGlyph.arrowBack:
        line(Offset(x(19), y(12)), Offset(x(5), y(12)));
        line(Offset(x(11), y(6)), Offset(x(5), y(12)));
        line(Offset(x(11), y(18)), Offset(x(5), y(12)));
      case ZIconGlyph.arrowForward:
        line(Offset(x(5), y(12)), Offset(x(19), y(12)));
        line(Offset(x(13), y(6)), Offset(x(19), y(12)));
        line(Offset(x(13), y(18)), Offset(x(19), y(12)));
      case ZIconGlyph.search:
        canvas.drawCircle(Offset(x(10.5), y(10.5)), x(5.5), paint);
        line(Offset(x(14.5), y(14.5)), Offset(x(19.5), y(19.5)));
      case ZIconGlyph.person:
        if (filled) {
          // Залитая фигура: голова + плечи.
          canvas.drawCircle(Offset(x(12), y(8)), x(4.2), fill);
          final body = Path()
            ..addRRect(
              RRect.fromRectAndCorners(
                Rect.fromLTWH(x(4.5), y(14.2), x(15), y(6.8)),
                topLeft: Radius.circular(x(5.2)),
                topRight: Radius.circular(x(5.2)),
              ),
            );
          canvas.drawPath(body, fill);
        } else {
          canvas.drawCircle(Offset(x(12), y(8)), x(3.7), paint);
          final body = RRect.fromRectAndRadius(
            Rect.fromLTWH(x(5), y(14), x(14), y(6)),
            Radius.circular(vkStyle ? x(3) : x(2)),
          );
          canvas.drawRRect(body, paint);
        }
      case ZIconGlyph.feed:
        if (filled) {
          // Залитая лента: четыре скруглённые плитки 2×2.
          final gap = x(1.8);
          final side = (x(16) - gap) / 2;
          final radius = Radius.circular(vkStyle ? x(3.2) : x(2.6));
          final left = x(4);
          final top = y(4);
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(left, top, side, side), radius),
            fill,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(left + side + gap, top, side, side),
              radius,
            ),
            fill,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(left, top + side + gap, side, side),
              radius,
            ),
            fill,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(left + side + gap, top + side + gap, side, side),
              radius,
            ),
            fill,
          );
        } else {
          final r = RRect.fromRectAndRadius(
            Rect.fromLTWH(x(4), y(4), x(16), y(16)),
            Radius.circular(vkStyle ? x(5) : x(3)),
          );
          canvas.drawRRect(r, paint);
          line(Offset(x(4), y(11)), Offset(x(20), y(11)));
          line(Offset(x(11), y(11)), Offset(x(11), y(20)));
        }
      case ZIconGlyph.explore:
        final needle = Path()
          ..moveTo(x(15.5), y(8.5))
          ..lineTo(x(13), y(13))
          ..lineTo(x(8.5), y(15.5))
          ..lineTo(x(11), y(11))
          ..close();
        if (filled) {
          // Залитый компас: диск с «вырезанной» стрелкой-иглой.
          final disc = Path()
            ..addOval(
              Rect.fromCircle(center: Offset(x(12), y(12)), radius: x(8)),
            );
          canvas.drawPath(
            Path.combine(PathOperation.difference, disc, needle),
            fill,
          );
        } else {
          canvas.drawCircle(Offset(x(12), y(12)), x(8), paint);
          canvas.drawPath(needle, fill);
        }
      case ZIconGlyph.chat:
        if (filled) {
          // Залитое облако сообщения с хвостиком.
          final bubble = Path()
            ..addRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(x(4), y(5), x(16), y(13)),
                Radius.circular(vkStyle ? x(5) : x(3.6)),
              ),
            );
          final tail = Path()
            ..moveTo(x(8), y(16))
            ..lineTo(x(10), y(21.5))
            ..lineTo(x(12.5), y(16))
            ..close();
          canvas.drawPath(bubble, fill);
          canvas.drawPath(tail, fill);
        } else {
          final bubble = RRect.fromRectAndRadius(
            Rect.fromLTWH(x(4), y(5), x(16), y(13)),
            Radius.circular(vkStyle ? x(5) : x(3)),
          );
          canvas.drawRRect(bubble, paint);
          final tail = Path()
            ..moveTo(x(8), y(18))
            ..lineTo(x(10), y(22))
            ..lineTo(x(12), y(18));
          canvas.drawPath(tail, paint);
        }
      case ZIconGlyph.favorite:
        final p = Path()
          ..moveTo(x(12), y(20))
          ..cubicTo(x(8.5), y(17), x(4), y(14), x(4), y(9.5))
          ..cubicTo(x(4), y(6), x(6.5), y(4), x(9.5), y(4))
          ..cubicTo(x(11), y(4), x(12), y(5), x(12), y(6.5))
          ..cubicTo(x(12), y(5), x(13), y(4), x(14.5), y(4))
          ..cubicTo(x(17.5), y(4), x(20), y(6), x(20), y(9.5))
          ..cubicTo(x(20), y(14), x(15.5), y(17), x(12), y(20))
          ..close();
        canvas.drawPath(p, fill);
      case ZIconGlyph.bookmark:
        final p = Path()
          ..moveTo(x(6), y(4))
          ..lineTo(x(18), y(4))
          ..lineTo(x(18), y(20))
          ..lineTo(x(12), y(16.5))
          ..lineTo(x(6), y(20))
          ..close();
        canvas.drawPath(p, filled ? fill : paint);
      case ZIconGlyph.share:
        canvas.drawCircle(Offset(x(18), y(6)), x(2.5), paint);
        canvas.drawCircle(Offset(x(6), y(12)), x(2.5), paint);
        canvas.drawCircle(Offset(x(18), y(18)), x(2.5), paint);
        line(Offset(x(8.2), y(10.8)), Offset(x(15.8), y(7.2)));
        line(Offset(x(8.2), y(13.2)), Offset(x(15.8), y(16.8)));
      case ZIconGlyph.more:
        canvas.drawCircle(Offset(x(5), y(12)), x(1.2), fill);
        canvas.drawCircle(Offset(x(12), y(12)), x(1.2), fill);
        canvas.drawCircle(Offset(x(19), y(12)), x(1.2), fill);
      case ZIconGlyph.notifications:
        final bell = Path()
          ..moveTo(x(7), y(17))
          ..quadraticBezierTo(x(8), y(15), x(8), y(11))
          ..cubicTo(x(8), y(7), x(9.5), y(5), x(12), y(5))
          ..cubicTo(x(14.5), y(5), x(16), y(7), x(16), y(11))
          ..quadraticBezierTo(x(16), y(15), x(17), y(17))
          ..close();
        if (filled) {
          // Залитый колокол с круглым «язычком».
          canvas.drawPath(bell, fill);
          canvas.drawCircle(Offset(x(12), y(20)), x(1.8), fill);
        } else {
          canvas.drawPath(bell, paint);
          line(Offset(x(10), y(19)), Offset(x(14), y(19)));
        }
      case ZIconGlyph.camera:
        final body = RRect.fromRectAndRadius(
          Rect.fromLTWH(x(4), y(7), x(16), y(12)),
          Radius.circular(vkStyle ? x(4) : x(2)),
        );
        canvas.drawRRect(body, paint);
        canvas.drawCircle(Offset(x(12), y(13)), x(3.2), paint);
      case ZIconGlyph.gallery:
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x(4), y(5), x(16), y(14)),
          Radius.circular(vkStyle ? x(4) : x(2)),
        );
        canvas.drawRRect(r, paint);
        canvas.drawCircle(Offset(x(8.5), y(9.5)), x(1.5), fill);
        final mountain = Path()
          ..moveTo(x(5), y(17))
          ..lineTo(x(10), y(12))
          ..lineTo(x(13.5), y(15.5))
          ..lineTo(x(16), y(13.5))
          ..lineTo(x(19), y(17));
        canvas.drawPath(mountain, paint);
      case ZIconGlyph.addPhoto:
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(x(3), y(5), x(14), y(12)),
          Radius.circular(vkStyle ? x(3) : x(2)),
        );
        canvas.drawRRect(r, paint);
        canvas.drawCircle(
          Offset(x(16.5), y(17)),
          x(4),
          Paint()
            ..color = color
            ..style = PaintingStyle.fill,
        );
        line(Offset(x(16.5), y(15)), Offset(x(16.5), y(19)));
        line(Offset(x(14.5), y(17)), Offset(x(18.5), y(17)));
      case ZIconGlyph.edit:
        final p = Path()
          ..moveTo(x(5), y(19))
          ..lineTo(x(7), y(14))
          ..lineTo(x(16.5), y(4.5))
          ..quadraticBezierTo(x(18), y(3), x(19.5), y(4.5))
          ..quadraticBezierTo(x(21), y(6), x(19.5), y(7.5))
          ..lineTo(x(10), y(17))
          ..close();
        canvas.drawPath(p, paint);
      case ZIconGlyph.music:
        if (filled) {
          // Залитые восьмые: толстые «перья», перемычка и головки нот.
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x(8.4), y(6.0), x(1.9), y(11.2)),
              Radius.circular(x(0.95)),
            ),
            fill,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x(17.4), y(4.0), x(1.9), y(11.2)),
              Radius.circular(x(0.95)),
            ),
            fill,
          );
          final beam = Path()
            ..moveTo(x(8.4), y(6.0))
            ..lineTo(x(19.3), y(4.0))
            ..lineTo(x(19.3), y(7.4))
            ..lineTo(x(8.4), y(9.4))
            ..close();
          canvas.drawPath(beam, fill);
          canvas.drawOval(Rect.fromLTWH(x(4.8), y(15.2), x(7), y(5)), fill);
          canvas.drawOval(Rect.fromLTWH(x(13.8), y(13.2), x(7), y(5)), fill);
        } else {
          line(Offset(x(9), y(17)), Offset(x(9), y(7)));
          line(Offset(x(9), y(7)), Offset(x(18), y(5)));
          line(Offset(x(18), y(5)), Offset(x(18), y(15)));
          canvas.drawOval(Rect.fromLTWH(x(5), y(15), x(7), y(5)), fill);
          canvas.drawOval(Rect.fromLTWH(x(14), y(13), x(7), y(5)), fill);
        }
      case ZIconGlyph.play:
        final p = Path()
          ..moveTo(x(8), y(5))
          ..lineTo(x(19), y(12))
          ..lineTo(x(8), y(19))
          ..close();
        canvas.drawPath(p, fill);
      case ZIconGlyph.pause:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x(7), y(5), x(3.5), y(14)),
            Radius.circular(x(1)),
          ),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x(13.5), y(5), x(3.5), y(14)),
            Radius.circular(x(1)),
          ),
          fill,
        );
      case ZIconGlyph.send:
        final p = Path()
          ..moveTo(x(3), y(11))
          ..lineTo(x(21), y(4))
          ..lineTo(x(14), y(20))
          ..lineTo(x(11), y(13))
          ..close();
        canvas.drawPath(p, paint);
      case ZIconGlyph.lock:
        final body = RRect.fromRectAndRadius(
          Rect.fromLTWH(x(5), y(11), x(14), y(9)),
          Radius.circular(vkStyle ? x(4) : x(2)),
        );
        canvas.drawRRect(body, paint);
        final arc = Path()
          ..moveTo(x(8), y(11))
          ..lineTo(x(8), y(8))
          ..cubicTo(x(8), y(4), x(10), y(3), x(12), y(3))
          ..cubicTo(x(14), y(3), x(16), y(4), x(16), y(8))
          ..lineTo(x(16), y(11));
        canvas.drawPath(arc, paint);
      case ZIconGlyph.public:
        canvas.drawCircle(Offset(x(12), y(12)), x(8), paint);
        canvas.drawOval(Rect.fromLTWH(x(8), y(4), x(8), y(16)), paint);
        line(Offset(x(4), y(12)), Offset(x(20), y(12)));
    }
  }

  @override
  bool shouldRepaint(covariant _ZAppIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph ||
      oldDelegate.color != color ||
      oldDelegate.vkStyle != vkStyle ||
      oldDelegate.dark != dark ||
      oldDelegate.filled != filled ||
      oldDelegate.strokeScale != strokeScale;
}
