part of 'settings_bloc.dart';

sealed class SettingsEvent {
  const SettingsEvent();
}

final class SettingsStarted extends SettingsEvent {
  const SettingsStarted({this.user});
  final User? user;
}

final class SettingsCleared extends SettingsEvent {
  const SettingsCleared();
}

final class SettingsPushToggled extends SettingsEvent {
  const SettingsPushToggled(this.enabled);
  final bool enabled;
}

final class SettingsAutoSaveToggled extends SettingsEvent {
  const SettingsAutoSaveToggled(this.enabled);
  final bool enabled;
}

final class SettingsPrivateAccountToggled extends SettingsEvent {
  const SettingsPrivateAccountToggled(this.enabled);
  final bool enabled;
}

final class SettingsGlassDockToggled extends SettingsEvent {
  const SettingsGlassDockToggled(this.enabled);
  final bool enabled;
}

final class SettingsThemeModeChanged extends SettingsEvent {
  const SettingsThemeModeChanged(this.mode);
  final AppThemeMode mode;
}

final class SettingsVideoQualityChanged extends SettingsEvent {
  const SettingsVideoQualityChanged(this.quality);
  final VideoQuality quality;
}

final class SettingsLogoStyleChanged extends SettingsEvent {
  const SettingsLogoStyleChanged(this.style);
  final ZLogoStyle style;
}

final class SettingsAppDesignChanged extends SettingsEvent {
  const SettingsAppDesignChanged(this.skin);
  final AppSkin skin;
}

final class SettingsNavLabelModeChanged extends SettingsEvent {
  const SettingsNavLabelModeChanged(this.mode);
  final NavLabelMode mode;
}

final class SettingsLanguageChanged extends SettingsEvent {
  const SettingsLanguageChanged(this.language);
  final AppLanguage language;
}

final class SettingsUserUnblocked extends SettingsEvent {
  const SettingsUserUnblocked(this.userId);
  final String userId;
}

final class _SettingsStreamUpdated extends SettingsEvent {
  const _SettingsStreamUpdated(this.data);
  final SettingsData data;
}

final class _SettingsStreamFailed extends SettingsEvent {
  const _SettingsStreamFailed(this.message);
  final String message;
}

final class _SettingsLocalIconLoaded extends SettingsEvent {
  const _SettingsLocalIconLoaded(this.style);
  final ZLogoStyle style;
}