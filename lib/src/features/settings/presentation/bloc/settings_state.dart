part of 'settings_bloc.dart';

enum SettingsStatus { initial, loading, loaded, failure }

final class SettingsState {
  const SettingsState({
    this.status = SettingsStatus.initial,
    this.data = const SettingsData(),
    this.errorMessage,
  });

  final SettingsStatus status;
  final SettingsData data;
  final String? errorMessage;

  SettingsState copyWith({
    SettingsStatus? status,
    SettingsData? data,
    String? errorMessage,
  }) {
    return SettingsState(
      status: status ?? this.status,
      data: data ?? this.data,
      errorMessage: errorMessage,
    );
  }
}