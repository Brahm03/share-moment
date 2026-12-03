import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/service/device_info_service.dart';
import 'package:share_moment/src/core/service/watermark_service.dart';

part 'watermark_event.dart';
part 'watermark_state.dart';

/// State management for the "photo with a baked-in stamp" screen.
class WatermarkBloc extends Bloc<WatermarkEvent, WatermarkState> {
  WatermarkBloc({
    WatermarkService watermarkService = const WatermarkService(),
    DeviceInfoService deviceInfoService = const DeviceInfoService(),
  })  : _watermarkService = watermarkService,
        _deviceInfoService = deviceInfoService,
        super(const WatermarkState()) {
    on<WatermarkStarted>(_onStarted);
    on<WatermarkSourceSelected>(_onSourceSelected);
    on<WatermarkCustomTextChanged>(_onCustomTextChanged);
    on<WatermarkStyleChanged>(_onStyleChanged);
    on<WatermarkGenerationRequested>(_onGenerationRequested);
  }

  final WatermarkService _watermarkService;
  final DeviceInfoService _deviceInfoService;

  Future<void> _onStarted(
    WatermarkStarted event,
    Emitter<WatermarkState> emit,
  ) async {
    final device = await _deviceInfoService.deviceLabel();
    emit(state.copyWith(deviceText: device));
  }

  void _onSourceSelected(
    WatermarkSourceSelected event,
    Emitter<WatermarkState> emit,
  ) {
    emit(
      state.copyWith(
        source: event.bytes,
        // Дата/время фиксируются в момент съёмки, а не при генерации.
        dateTimeText: _formatNow(DateTime.now()),
        status: WatermarkStatus.idle,
        clearResult: true,
        clearError: true,
      ),
    );
  }

  void _onCustomTextChanged(
    WatermarkCustomTextChanged event,
    Emitter<WatermarkState> emit,
  ) {
    emit(
      state.copyWith(
        customText: event.text,
        clearResult: true,
        clearError: true,
      ),
    );
  }

  void _onStyleChanged(
    WatermarkStyleChanged event,
    Emitter<WatermarkState> emit,
  ) {
    emit(
      state.copyWith(
        style: event.style,
        clearResult: true,
        clearError: true,
      ),
    );
  }

  Future<void> _onGenerationRequested(
    WatermarkGenerationRequested event,
    Emitter<WatermarkState> emit,
  ) async {
    final source = state.source;
    if (source == null || state.isProcessing) return;

    emit(state.copyWith(status: WatermarkStatus.processing, clearError: true));
    try {
      final result = await _watermarkService.render(
        source: source,
        style: state.style,
        data: WatermarkData(
          dateTime: state.dateTimeText,
          device: state.deviceText,
          customText: state.customText,
        ),
      );
      emit(state.copyWith(status: WatermarkStatus.ready, result: result));
    } catch (e) {
      emit(
        state.copyWith(
          status: WatermarkStatus.failure,
          error: 'Не удалось нанести штамп: $e',
        ),
      );
    }
  }

  /// Локальные дата/время с учётом часового пояса устройства.
  String _formatNow(DateTime now) =>
      DateFormat('dd.MM.yyyy HH:mm').format(now.toLocal());
}
