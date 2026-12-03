import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Corner of the image where the stamp plate is placed.
enum WatermarkPosition { topLeft, topRight, bottomLeft, bottomRight }

/// Visual configuration of the stamp.
///
/// Every flag controls whether the corresponding line is drawn, so a disabled
/// (or empty) field simply never appears on the image.
@immutable
class WatermarkStyle {
  const WatermarkStyle({
    this.position = WatermarkPosition.bottomLeft,
    this.fontSize = 16,
    this.textColor = const Color(0xFFFFFFFF),
    this.badgeColor = const Color(0xFF0B1220),
    this.badgeOpacity = 0.42,
    this.margin = 22,
    this.horizontalPadding = 16,
    this.verticalPadding = 12,
    this.lineSpacing = 5,
    this.radius = 16,
    this.showDateTime = true,
    this.showDevice = true,
    this.showCustomText = true,
  });

  final WatermarkPosition position;
  final double fontSize;
  final Color textColor;
  final Color badgeColor;
  final double badgeOpacity;
  final double margin;
  final double horizontalPadding;
  final double verticalPadding;
  final double lineSpacing;
  final double radius;
  final bool showDateTime;
  final bool showDevice;
  final bool showCustomText;

  WatermarkStyle copyWith({
    WatermarkPosition? position,
    double? fontSize,
    Color? textColor,
    Color? badgeColor,
    double? badgeOpacity,
    double? margin,
    double? horizontalPadding,
    double? verticalPadding,
    double? lineSpacing,
    double? radius,
    bool? showDateTime,
    bool? showDevice,
    bool? showCustomText,
  }) {
    return WatermarkStyle(
      position: position ?? this.position,
      fontSize: fontSize ?? this.fontSize,
      textColor: textColor ?? this.textColor,
      badgeColor: badgeColor ?? this.badgeColor,
      badgeOpacity: badgeOpacity ?? this.badgeOpacity,
      margin: margin ?? this.margin,
      horizontalPadding: horizontalPadding ?? this.horizontalPadding,
      verticalPadding: verticalPadding ?? this.verticalPadding,
      lineSpacing: lineSpacing ?? this.lineSpacing,
      radius: radius ?? this.radius,
      showDateTime: showDateTime ?? this.showDateTime,
      showDevice: showDevice ?? this.showDevice,
      showCustomText: showCustomText ?? this.showCustomText,
    );
  }
}

/// Resolved text values that make up the stamp.
///
/// Any blank value is skipped while rendering, so an empty custom text never
/// produces an empty line.
@immutable
class WatermarkData {
  const WatermarkData({
    this.dateTime = '',
    this.device = '',
    this.customText = '',
  });

  final String dateTime;
  final String device;
  final String customText;
}

/// Bakes a text plate ("stamp") directly into the pixels of an image.
///
/// The result is a real PNG byte array — the stamp is part of the file, not a
/// UI overlay. Uses only `dart:ui`, so it works on every Flutter target
/// (mobile, desktop, web) without `dart:io`.
class WatermarkService {
  const WatermarkService();

  Future<Uint8List> render({
    required Uint8List source,
    required WatermarkData data,
    WatermarkStyle style = const WatermarkStyle(),
  }) async {
    final ui.Codec codec = await ui.instantiateImageCodec(source);
    final ui.FrameInfo frame = await codec.getNextFrame();
    final ui.Image image = frame.image;

    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImage(image, Offset.zero, Paint());

      final painters = _layoutLines(data, style);
      if (painters.isNotEmpty) {
        _paintPlate(
          canvas,
          Size(image.width.toDouble(), image.height.toDouble()),
          painters,
          style,
        );
      }

      final ui.Picture picture = recorder.endRecording();
      final ui.Image output =
          await picture.toImage(image.width, image.height);
      picture.dispose();

      try {
        final ByteData? bytes =
            await output.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) {
          throw StateError('Не удалось закодировать изображение');
        }
        return bytes.buffer.asUint8List();
      } finally {
        output.dispose();
      }
    } finally {
      image.dispose();
      codec.dispose();
    }
  }

  /// Builds measured [TextPainter]s for every non-empty, enabled line.
  List<TextPainter> _layoutLines(WatermarkData data, WatermarkStyle style) {
    final lines = <String>[
      if (style.showDateTime) data.dateTime,
      if (style.showDevice) data.device,
      if (style.showCustomText) data.customText,
    ].map((line) => line.trim()).where((line) => line.isNotEmpty).toList();

    return [
      for (final line in lines)
        TextPainter(
          text: TextSpan(
            text: line,
            style: TextStyle(
              color: style.textColor,
              fontSize: style.fontSize,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
  }

  void _paintPlate(
    Canvas canvas,
    Size imageSize,
    List<TextPainter> painters,
    WatermarkStyle style,
  ) {
    final double maxLineWidth =
        painters.map((p) => p.width).reduce(math.max);
    final double textHeight = painters.fold<double>(
          0,
          (sum, p) => sum + p.height,
        ) +
        style.lineSpacing * (painters.length - 1);

    final double plateWidth = maxLineWidth + style.horizontalPadding * 2;
    final double plateHeight = textHeight + style.verticalPadding * 2;
    final Offset origin = _plateOrigin(
      imageSize,
      Size(plateWidth, plateHeight),
      style,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(origin.dx, origin.dy, plateWidth, plateHeight),
        Radius.circular(style.radius),
      ),
      Paint()..color = style.badgeColor.withValues(alpha: style.badgeOpacity),
    );

    var y = origin.dy + style.verticalPadding;
    for (final painter in painters) {
      painter.paint(canvas, Offset(origin.dx + style.horizontalPadding, y));
      y += painter.height + style.lineSpacing;
    }
  }

  Offset _plateOrigin(Size image, Size plate, WatermarkStyle style) {
    final double m = style.margin;
    return switch (style.position) {
      WatermarkPosition.topLeft => Offset(m, m),
      WatermarkPosition.topRight =>
        Offset(image.width - plate.width - m, m),
      WatermarkPosition.bottomLeft =>
        Offset(m, image.height - plate.height - m),
      WatermarkPosition.bottomRight =>
        Offset(image.width - plate.width - m, image.height - plate.height - m),
    };
  }
}
