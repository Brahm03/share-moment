part of 'watermark_bloc.dart';

enum WatermarkStatus { idle, processing, ready, failure }

@immutable
class WatermarkState {
  const WatermarkState({
    this.source,
    this.dateTimeText = '',
    this.deviceText = '',
    this.customText = '',
    this.style = const WatermarkStyle(),
    this.status = WatermarkStatus.idle,
    this.result,
    this.error,
  });

  /// Original picked image bytes.
  final Uint8List? source;

  /// Capture date/time, resolved once per photo.
  final String dateTimeText;

  /// Device model (+ OS), resolved once.
  final String deviceText;

  /// User-provided line.
  final String customText;

  final WatermarkStyle style;

  final WatermarkStatus status;

  /// Final PNG with the stamp baked in.
  final Uint8List? result;

  final String? error;

  bool get hasSource => source != null;
  bool get hasResult => result != null;
  bool get isProcessing => status == WatermarkStatus.processing;

  WatermarkState copyWith({
    Uint8List? source,
    String? dateTimeText,
    String? deviceText,
    String? customText,
    WatermarkStyle? style,
    WatermarkStatus? status,
    Uint8List? result,
    String? error,
    bool clearResult = false,
    bool clearError = false,
  }) {
    return WatermarkState(
      source: source ?? this.source,
      dateTimeText: dateTimeText ?? this.dateTimeText,
      deviceText: deviceText ?? this.deviceText,
      customText: customText ?? this.customText,
      style: style ?? this.style,
      status: status ?? this.status,
      result: clearResult ? null : (result ?? this.result),
      error: clearError ? null : (error ?? this.error),
    );
  }
}
