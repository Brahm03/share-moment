import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_language.dart';
import 'package:share_moment/src/core/localization/language_storage.dart';
import 'package:share_moment/src/core/utils/native_bridge_service.dart';
import 'package:share_moment/src/features/settings/repository/setting_repository.dart';

part 'settings_event.dart';
part 'settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc({required SettingsRepository settingsRepository})
    : _repository = settingsRepository,
      super(const SettingsState()) {
    on<SettingsStarted>(_onStarted);
    unawaited(_loadCachedIcon());
    unawaited(_loadCachedLanguage());
    on<SettingsCleared>(_onCleared);
    on<SettingsPushToggled>(
      (e, emit) =>
          _update(emit, state.data.copyWith(pushNotifications: e.enabled)),
    );
    on<SettingsPrivateAccountToggled>(
      (e, emit) =>
          _update(emit, state.data.copyWith(privateAccount: e.enabled)),
    );
    on<SettingsGlassDockToggled>(
      (e, emit) => _update(emit, state.data.copyWith(glassDock: e.enabled)),
    );
    on<SettingsThemeModeChanged>(
      (e, emit) => _update(emit, state.data.copyWith(themeMode: e.mode)),
    );
    on<SettingsLogoStyleChanged>((e, emit) {
      _syncAppIcon(e.style);
      emit(
        state.copyWith(
          status: SettingsStatus.loaded,
          data: state.data.copyWith(logoStyle: e.style),
        ),
      );
    });
    on<_SettingsLocalIconLoaded>((e, emit) {
      _appliedIconKey = e.style.iconKey;
      emit(state.copyWith(data: state.data.copyWith(logoStyle: e.style)));
    });
    on<_SettingsLocalLanguageLoaded>((e, emit) {
      _hasLocalLanguage = true;
      emit(state.copyWith(data: state.data.copyWith(language: e.language)));
    });
    on<SettingsAppDesignChanged>(
      (e, emit) => _update(emit, state.data.copyWith(appDesign: e.skin)),
    );
    on<SettingsNavLabelModeChanged>(
      (e, emit) => _update(emit, state.data.copyWith(navLabelMode: e.mode)),
    );
    on<SettingsLanguageChanged>((e, emit) {
      _hasLocalLanguage = true;
      _languageChangedLocally = true;
      unawaited(LanguageStorage.save(e.language));
      return _update(emit, state.data.copyWith(language: e.language));
    });
    on<SettingsUserUnblocked>(_onUnblock);
    on<_SettingsStreamUpdated>(_onStreamUpdated);
    on<_SettingsStreamFailed>(_onStreamFailed);
  }

  final SettingsRepository _repository;
  StreamSubscription<SettingsData>? _settingsSub;
  String? _activeUid;

  /// Последний ключ иконки, отправленный в нативную часть, — чтобы не дёргать
  /// платформу повторно на каждый апдейт настроек.
  String? _appliedIconKey;
  bool _hasLocalLanguage = false;
  bool _languageChangedLocally = false;

  Future<void> _onStarted(
    SettingsStarted event,
    Emitter<SettingsState> emit,
  ) async {
    final user = event.user ?? FirebaseAuth.instance.currentUser;
    if (user == null) {
      await _reset(emit);
      return;
    }

    _activeUid = user.uid;
    emit(state.copyWith(status: SettingsStatus.loading));

    await _settingsSub?.cancel();
    _settingsSub = _repository
        .watchSettings(user.uid)
        .listen(
          (data) => add(_SettingsStreamUpdated(data)),
          onError: (e) =>
              add(_SettingsStreamFailed('Failed to load settings: $e')),
        );
  }

  Future<void> _onCleared(
    SettingsCleared event,
    Emitter<SettingsState> emit,
  ) async {
    await _reset(emit);
  }

  Future<void> _loadCachedIcon() async {
    final key = await NativeBridgeService.getAppIcon();
    if (key != null && !isClosed) {
      add(_SettingsLocalIconLoaded(ZLogoStyle.fromIconKey(key)));
    }
  }

  Future<void> _loadCachedLanguage() async {
    final lang = await LanguageStorage.load();
    if (lang != null && !isClosed && !_languageChangedLocally) {
      add(_SettingsLocalLanguageLoaded(lang));
    }
  }

  Future<void> _reset(Emitter<SettingsState> emit) async {
    await _settingsSub?.cancel();
    _settingsSub = null;
    _activeUid = null;
    emit(
      SettingsState(
        data: SettingsData(
          logoStyle: state.data.logoStyle,
          language: state.data.language,
        ),
      ),
    );
  }

  void _onStreamUpdated(
    _SettingsStreamUpdated event,
    Emitter<SettingsState> emit,
  ) {
    // Стиль иконки хранится только локально в кеше устройства, не в Firebase.
    // Язык храним локально и синхронизируем с Firestore: если пользователь
    // выбрал язык до входа, не затираем его дефолтом из облака.
    final resolvedLanguage = _languageChangedLocally
        ? state.data.language
        : (_hasLocalLanguage && event.data.language == AppLanguage.en
            ? state.data.language
            : event.data.language);
    if (resolvedLanguage != state.data.language) {
      unawaited(LanguageStorage.save(resolvedLanguage));
    }
    emit(
      state.copyWith(
        status: SettingsStatus.loaded,
        data: event.data.copyWith(
          logoStyle: state.data.logoStyle,
          language: resolvedLanguage,
        ),
      ),
    );
    if (_languageChangedLocally &&
        event.data.language != state.data.language &&
        _activeUid != null) {
      _languageChangedLocally = false;
      unawaited(
        _repository.saveSettings(
          _activeUid!,
          event.data.copyWith(language: state.data.language),
        ),
      );
    }
  }

  void _onStreamFailed(
    _SettingsStreamFailed event,
    Emitter<SettingsState> emit,
  ) {
    emit(
      state.copyWith(
        status: SettingsStatus.failure,
        errorMessage: event.message,
      ),
    );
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

  Future<void> _update(Emitter<SettingsState> emit, SettingsData next) async {
    final uid = _activeUid ?? FirebaseAuth.instance.currentUser?.uid;
    emit(state.copyWith(status: SettingsStatus.loaded, data: next));
    if (uid == null) return;

    try {
      await _repository.saveSettings(uid, next);
    } catch (e) {
      emit(
        state.copyWith(
          status: SettingsStatus.failure,
          errorMessage: 'Failed to save settings: $e',
        ),
      );
    }
  }

  /// Держит иконку приложения на рабочем столе в соответствии с выбранным
  /// стилем логотипа. Повторные вызовы для того же стиля пропускаются.
  void _syncAppIcon(ZLogoStyle style) {
    if (_appliedIconKey == style.iconKey) return;
    _appliedIconKey = style.iconKey;
    unawaited(NativeBridgeService.setAppIcon(style.iconKey));
  }

  @override
  Future<void> close() async {
    await _settingsSub?.cancel();
    return super.close();
  }
}
