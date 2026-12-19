import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/core/consts/theme/zest.dart';
import 'package:share_moment/src/core/localization/app_language.dart';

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

/// Выбор оформления приложения: как в системе, всегда светлое или всегда
/// тёмное. Соответствие с [ThemeMode] задаётся на уровне UI (`main.dart`).
enum AppThemeMode {
  system('System'),
  light('Light'),
  dark('Dark');

  const AppThemeMode(this.label);
  final String label;

  static AppThemeMode fromName(String? value) {
    for (final m in AppThemeMode.values) {
      if (m.name == value) return m;
    }
    return AppThemeMode.system;
  }
}

/// Режим подписей нижней навигации: с текстом под иконкой или только иконки.
enum NavLabelMode {
  labelAndIcon('Labels'),
  iconOnly('Icons');

  const NavLabelMode(this.label);
  final String label;

  static NavLabelMode fromName(String? value) {
    for (final m in NavLabelMode.values) {
      if (m.name == value) return m;
    }
    return NavLabelMode.labelAndIcon;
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
    this.glassDock = false,
    this.themeMode = AppThemeMode.system,
    this.videoQuality = VideoQuality.fhd60,
    this.blockedUsers = const [],
    this.logoStyle = ZLogoStyle.defaultStyle,
    // Для всех новых пользователей темой по умолчанию является Lumen.
    // Сохраняется в настройках пользователя и применяется в последующих сессиях.
    this.appDesign = AppSkin.vk,
    this.navLabelMode = NavLabelMode.labelAndIcon,
    this.language = AppLanguage.en,
  });

  final bool pushNotifications;
  final bool autoSaveToCameraRoll;
  final bool privateAccount;

  /// Стиль нижней навигации: `false` — фирменный Zest-док, `true` — стеклянный
  /// (liquid glass).
  final bool glassDock;

  /// Оформление приложения: системное, светлое или тёмное.
  final AppThemeMode themeMode;
  final VideoQuality videoQuality;
  final List<BlockedUser> blockedUsers;

  /// Выбранный пользователем стиль фирменного логотипа.
  final ZLogoStyle logoStyle;

  /// Выбранное оформление (скин) приложения целиком.
  final AppSkin appDesign;

  /// Режим подписей нижней навигации: «иконка + текст» или «только иконки».
  final NavLabelMode navLabelMode;
  final AppLanguage language;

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
      glassDock: (map['glassDock'] as bool?) ?? false,
      themeMode: AppThemeMode.fromName(map['themeMode'] as String?),
      videoQuality: VideoQuality.fromName(map['videoQuality'] as String?),
      blockedUsers: blocked,
      appDesign: AppSkin.fromName(map['appDesign'] as String?),
      navLabelMode: NavLabelMode.fromName(map['navLabelMode'] as String?),
      language: AppLanguage.fromCode(map['language'] as String?),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'pushNotifications': pushNotifications,
      'autoSaveToCameraRoll': autoSaveToCameraRoll,
      'privateAccount': privateAccount,
      'glassDock': glassDock,
      'themeMode': themeMode.name,
      'videoQuality': videoQuality.name,
      'blockedUsers': blockedUsers.map((u) => u.toMap()).toList(),
      'appDesign': appDesign.name,
      'navLabelMode': navLabelMode.name,
      'language': language.code,
    };
  }

  SettingsData copyWith({
    bool? pushNotifications,
    bool? autoSaveToCameraRoll,
    bool? privateAccount,
    bool? glassDock,
    AppThemeMode? themeMode,
    VideoQuality? videoQuality,
    List<BlockedUser>? blockedUsers,
    ZLogoStyle? logoStyle,
    AppSkin? appDesign,
    NavLabelMode? navLabelMode,
    AppLanguage? language,
  }) {
    return SettingsData(
      pushNotifications: pushNotifications ?? this.pushNotifications,
      autoSaveToCameraRoll: autoSaveToCameraRoll ?? this.autoSaveToCameraRoll,
      privateAccount: privateAccount ?? this.privateAccount,
      glassDock: glassDock ?? this.glassDock,
      themeMode: themeMode ?? this.themeMode,
      videoQuality: videoQuality ?? this.videoQuality,
      blockedUsers: blockedUsers ?? this.blockedUsers,
      logoStyle: logoStyle ?? this.logoStyle,
      appDesign: appDesign ?? this.appDesign,
      navLabelMode: navLabelMode ?? this.navLabelMode,
      language: language ?? this.language,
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