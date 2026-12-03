part of 'settings_bloc.dart';


sealed class SettingsEvent {
  const SettingsEvent();
}

final class SettingsStarted extends SettingsEvent {
  const SettingsStarted();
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

final class SettingsVideoQualityChanged extends SettingsEvent {
  const SettingsVideoQualityChanged(this.quality);
  final VideoQuality quality;
}

final class SettingsUserUnblocked extends SettingsEvent {
  const SettingsUserUnblocked(this.userId);
  final String userId;
}