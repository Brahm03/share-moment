import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';

part 'settings_event.dart';
part 'settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc({required SettingsRepository settingsRepository})
      : _repository = settingsRepository,
        super(const SettingsState()) {
    on<SettingsStarted>(_onStarted);
    on<SettingsPushToggled>(
      (e, emit) => _update(emit, state.data.copyWith(pushNotifications: e.enabled)),
    );
    on<SettingsAutoSaveToggled>(
      (e, emit) => _update(emit, state.data.copyWith(autoSaveToCameraRoll: e.enabled)),
    );
    on<SettingsPrivateAccountToggled>(
      (e, emit) => _update(emit, state.data.copyWith(privateAccount: e.enabled)),
    );
    on<SettingsVideoQualityChanged>(
      (e, emit) => _update(emit, state.data.copyWith(videoQuality: e.quality)),
    );
    on<SettingsUserUnblocked>(_onUnblock);
  }

  final SettingsRepository _repository;

  Future<void> _onStarted(
    SettingsStarted event,
    Emitter<SettingsState> emit,
  ) async {
    emit(state.copyWith(status: SettingsStatus.loading));
    try {
      final data = await _repository.loadSettings();
      emit(state.copyWith(status: SettingsStatus.loaded, data: data));
    } catch (e) {
      emit(state.copyWith(
        status: SettingsStatus.failure,
        errorMessage: 'Sozlamalarni yuklashda xatolik: $e',
      ));
    }
  }

  Future<void> _onUnblock(
    SettingsUserUnblocked event,
    Emitter<SettingsState> emit,
  ) async {
    final updated = state.data.blockedUsers
        .where((u) => u.id != event.userId)
        .toList();
    await _update(emit, state.data.copyWith(blockedUsers: updated));
  }

  Future<void> _update(
    Emitter<SettingsState> emit,
    SettingsData next,
  ) async {
    emit(state.copyWith(status: SettingsStatus.loaded, data: next));
    try {
      await _repository.saveSettings(next);
    } catch (e) {
      emit(state.copyWith(
        status: SettingsStatus.failure,
        errorMessage: 'Saqlashda xatolik: $e',
      ));
    }
  }
}