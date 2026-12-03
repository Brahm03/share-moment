enum VideoQuality {
  hd720('720p 30fps'),
  fhd30('1080p 30fps'),
  fhd60('1080p 60fps'),
  uhd4k('4K 60fps');

  const VideoQuality(this.label);
  final String label;
}

class BlockedUser {
  const BlockedUser({
    required this.id,
    required this.name,
    required this.handle,
  });

  final String id;
  final String name;
  final String handle;
}

class SettingsData {
  const SettingsData({
    this.pushNotifications = true,
    this.autoSaveToCameraRoll = false,
    this.privateAccount = false,
    this.videoQuality = VideoQuality.fhd60,
    this.blockedUsers = const [],
  });

  final bool pushNotifications;
  final bool autoSaveToCameraRoll;
  final bool privateAccount;
  final VideoQuality videoQuality;
  final List<BlockedUser> blockedUsers;

  SettingsData copyWith({
    bool? pushNotifications,
    bool? autoSaveToCameraRoll,
    bool? privateAccount,
    VideoQuality? videoQuality,
    List<BlockedUser>? blockedUsers,
  }) {
    return SettingsData(
      pushNotifications: pushNotifications ?? this.pushNotifications,
      autoSaveToCameraRoll: autoSaveToCameraRoll ?? this.autoSaveToCameraRoll,
      privateAccount: privateAccount ?? this.privateAccount,
      videoQuality: videoQuality ?? this.videoQuality,
      blockedUsers: blockedUsers ?? this.blockedUsers,
    );
  }
}

abstract interface class SettingsRepository {
  Future<SettingsData> loadSettings();
  Future<void> saveSettings(SettingsData settings);
}

class SettingsRepositoryImpl implements SettingsRepository {
  // Keyinroq SharedPreferences / Firestore bilan almashtiriladi
  SettingsData _cache = const SettingsData(
    blockedUsers: [
      BlockedUser(id: '1', name: 'Spam Bot', handle: '@spambot99'),
      BlockedUser(id: '2', name: 'Alex Fake', handle: '@alex_fake'),
    ],
  );

  @override
  Future<SettingsData> loadSettings() async => _cache;

  @override
  Future<void> saveSettings(SettingsData settings) async {
    _cache = settings;
  }
}