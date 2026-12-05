import 'package:cloud_firestore/cloud_firestore.dart';

enum VideoQuality {
  hd720('720p 30fps'),
  fhd30('1080p 30fps'),
  fhd60('1080p 60fps'),
  uhd4k('4K 60fps');

  const VideoQuality(this.label);
  final String label;

  static VideoQuality fromName(String? value) {
    for (final q in VideoQuality.values) {
      if (q.name == value) return q;
    }
    return VideoQuality.fhd60;
  }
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

  factory BlockedUser.fromMap(Map<String, dynamic> map) {
    return BlockedUser(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      handle: (map['handle'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'handle': handle,
    };
  }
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

  factory SettingsData.fromMap(Map<String, dynamic> map) {
    final rawBlocked = map['blockedUsers'] as List? ?? const [];
    final blocked = <BlockedUser>[];
    for (final item in rawBlocked) {
      if (item is Map<String, dynamic>) {
        blocked.add(BlockedUser.fromMap(item));
      }
    }

    return SettingsData(
      pushNotifications: (map['pushNotifications'] as bool?) ?? true,
      autoSaveToCameraRoll: (map['autoSaveToCameraRoll'] as bool?) ?? false,
      privateAccount: (map['privateAccount'] as bool?) ?? false,
      videoQuality: VideoQuality.fromName(map['videoQuality'] as String?),
      blockedUsers: blocked,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'pushNotifications': pushNotifications,
      'autoSaveToCameraRoll': autoSaveToCameraRoll,
      'privateAccount': privateAccount,
      'videoQuality': videoQuality.name,
      'blockedUsers': blockedUsers.map((u) => u.toMap()).toList(),
    };
  }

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
  Stream<SettingsData> watchSettings(String uid);
  Future<void> saveSettings(String uid, SettingsData settings);
}

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Stream<SettingsData> watchSettings(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final raw = doc.data();
      if (raw == null) return const SettingsData();

      final settingsMap = raw['settings'];
      if (settingsMap is Map<String, dynamic>) {
        return SettingsData.fromMap(settingsMap);
      }
      return const SettingsData();
    });
  }

  @override
  Future<void> saveSettings(String uid, SettingsData settings) async {
    await _firestore.collection('users').doc(uid).set(
      {
        'settings': settings.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}