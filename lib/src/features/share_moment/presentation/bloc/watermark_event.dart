part of 'watermark_bloc.dart';

sealed class WatermarkEvent {
  const WatermarkEvent();
}

/// Prepares the stamp: resolves device info.
final class WatermarkStarted extends WatermarkEvent {
  const WatermarkStarted();
}

/// A photo was captured or an image was picked.
final class WatermarkSourceSelected extends WatermarkEvent {
  const WatermarkSourceSelected(this.bytes);
  final Uint8List bytes;
}

/// The user typed/edited their own line of the stamp.
final class WatermarkCustomTextChanged extends WatermarkEvent {
  const WatermarkCustomTextChanged(this.text);
  final String text;
}

/// Style settings (position, font, opacity, enabled fields) changed.
final class WatermarkStyleChanged extends WatermarkEvent {
  const WatermarkStyleChanged(this.style);
  final WatermarkStyle style;
}

/// Bake the stamp into the current image.
final class WatermarkGenerationRequested extends WatermarkEvent {
  const WatermarkGenerationRequested();
}
