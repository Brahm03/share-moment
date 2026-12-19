import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureType;

import 'package:flutter/widgets.dart';

/// Отступы под линии сгиба (hinge) и разрывы экрана на складных и
/// двухэкранных устройствах (Surface Duo, Galaxy Z Fold и подобных).
///
/// Обычный [SafeArea] о таких разрывах не знает: интерфейс, растянутый на всю
/// ширину, попадает прямо под петлю — часть контента не видно, а элементы под
/// петлёй невозможно нажать. Этот хелпер читает [MediaQueryData.displayFeatures]
/// и возвращает отступы, которые оставляют интерфейс целиком в большей части
/// экрана.
///
/// На обычных устройствах без разрывов метод возвращает [EdgeInsets.zero],
/// поэтому применять его можно безусловно.
class ZDisplayInsets {
  const ZDisplayInsets._();

  /// Отступы, которые нужно применить к корню приложения (одним [Padding]),
  /// чтобы ни один экран не заходил под линию сгиба.
  static EdgeInsets hingeOf(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final List<DisplayFeature> features = media.displayFeatures;
    if (features.isEmpty) return EdgeInsets.zero;

    final Size size = media.size;
    double left = 0;
    double top = 0;
    double right = 0;
    double bottom = 0;

    for (final DisplayFeature feature in features) {
      // Делим экран только по настоящему разрыву — `hinge` (например Surface
      // Duo), где две панели разделены физическим зазором. Тип `fold` — это
      // складка гибкого экрана без зазора (Galaxy Z Fold): экран непрерывен,
      // контент спокойно проходит через неё, поэтому такую линию не считаем
      // за разрыв. Вырез камеры уже учтён в MediaQuery.padding.
      if (feature.type != DisplayFeatureType.hinge) continue;

      final Rect bounds = feature.bounds;
      if (bounds.width <= 0 && bounds.height <= 0) continue;

      if (bounds.height >= bounds.width) {
        // Вертикальный разрыв: делим экран на левую и правую половины и
        // оставляем интерфейс в большей из них.
        final double leftPart = bounds.left;
        final double rightPart = size.width - bounds.right;
        if (leftPart >= rightPart) {
          right = math.max(right, size.width - bounds.left);
        } else {
          left = math.max(left, bounds.right);
        }
      } else {
        // Горизонтальный разрыв: делим экран на верхнюю и нижнюю половины.
        final double topPart = bounds.top;
        final double bottomPart = size.height - bounds.bottom;
        if (topPart >= bottomPart) {
          bottom = math.max(bottom, size.height - bounds.top);
        } else {
          top = math.max(top, bounds.bottom);
        }
      }
    }

    return EdgeInsets.fromLTRB(left, top, right, bottom);
  }
}
