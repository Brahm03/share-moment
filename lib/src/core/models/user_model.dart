import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';

class UserModel {
  const UserModel({
    required this.uid,
    required this.displayName,
    required this.handle,
    required this.email,
    this.photoUrl,
    this.bannerUrl,
    this.bannerColor,
    this.bio = 'Setlog Creator',
    this.followersCount = 0,
    this.followingCount = 0,
    this.momentsCount = 0,
    this.totalViews = 0,
    this.providers = const [],
    this.createdAt,
    this.updatedAt,
    this.statusMusic,
  });

  final String uid;
  final String displayName;
  final String handle;
  final String email;
  final String? photoUrl;
  final String? bannerUrl;
  final String? bannerColor;
  final String bio;
  final int followersCount;
  final int followingCount;
  final int momentsCount;
  final int totalViews;
  final List<String> providers;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Трек-статус профиля: короткая музыка, видимая другим пользователям.
  final MomentMusic? statusMusic;

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};

    return UserModel(
      uid: (data['uid'] as String?) ?? doc.id,
      displayName: (data['displayName'] as String?) ?? 'Setlog User',
      handle: (data['handle'] as String?) ?? '@setlog',
      email: (data['email'] as String?) ?? '',
      photoUrl: data['photoUrl'] as String?,
      bannerUrl: data['bannerUrl'] as String?,
      bannerColor: data['bannerColor'] as String?,
      bio: (data['bio'] as String?) ?? 'Setlog Creator',
      followersCount: (data['followersCount'] as num?)?.toInt() ?? 0,
      followingCount: (data['followingCount'] as num?)?.toInt() ?? 0,
      momentsCount: (data['momentsCount'] as num?)?.toInt() ?? 0,
      totalViews: (data['totalViews'] as num?)?.toInt() ?? 0,
      providers: List<String>.from(data['providers'] as List? ?? const []),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      statusMusic: (data['statusMusic'] is Map<String, dynamic>)
          ? MomentMusic.fromJson(
              Map<String, dynamic>.from(data['statusMusic'] as Map),
            )
          : null,
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'handle': handle,
      'email': email,
      'photoUrl': photoUrl,
      'bannerUrl': bannerUrl,
      'bannerColor': bannerColor,
      'bio': bio,
      'followersCount': followersCount,
      'followingCount': followingCount,
      'momentsCount': momentsCount,
      'totalViews': totalViews,
      'providers': providers,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'statusMusic': statusMusic?.toJson(),
      'settings': {
        'pushNotifications': true,
        'autoSaveToCameraRoll': false,
        'privateAccount': false,
        'videoQuality': 'fhd60',
        'blockedUsers': [],
      },
    };
  }
}
