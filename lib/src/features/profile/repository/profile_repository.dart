import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';

class ProfileMomentItem {
  const ProfileMomentItem({
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.icon,
    required this.post,
    this.id = '',
    this.imageUrl,
  });

  final String title;
  final String subtitle;
  final int tone;
  final IconData icon;
  final MomentPost post;

  /// Id документа в Firestore (нужен для удаления из обеих коллекций).
  final String id;

  /// Публичный URL фото из Appwrite (null — заглушка без картинки).
  final String? imageUrl;
}

/// Преобразует посты из `users/{uid}/moments` в элементы сетки профиля.
List<ProfileMomentItem> profileMomentsFromPosts(List<MomentPost> posts) {
  return [
    for (var i = 0; i < posts.length; i++)
      ProfileMomentItem(
        id: posts[i].id,
        title: posts[i].description.trim().isEmpty
            ? 'Moment'
            : posts[i].description.trim(),
        subtitle: posts[i].uploadedTime == null
            ? ''
            : DateFormat('dd.MM.yyyy HH:mm').format(posts[i].uploadedTime!),
        tone: i % 5,
        icon: Icons.landscape_outlined,
        post: posts[i],
        imageUrl: posts[i].fileUrl.isEmpty ? null : posts[i].fileUrl,
      ),
  ];
}

class ProfileEventItem {
  const ProfileEventItem({
    required this.who,
    required this.verb,
    required this.what,
    required this.when,
    required this.tone,
  });

  final String who;
  final String verb;
  final String what;
  final String when;
  final int tone;
}

class ProfileData {
  const ProfileData({
    this.uid = '',
    this.displayName = '',
    this.email,
    this.photoUrl,
    this.bannerUrl,
    this.bannerColor,
    this.handle = '@setlog',
    this.bio = 'Setlog Creator',
    this.uploads = 0,
    this.followers = '0',
    this.following = '0',
    this.totalViews = '0',
    this.engagementRate = '0%',
    this.providers = const [],
    this.moments = const [],
    this.activities = const [],
    this.events = const [],
    this.statusMusic,
  });

  final String uid;
  final String displayName;
  final String? email;
  final String? photoUrl;
  final String? bannerUrl;
  final String? bannerColor;
  final String handle;
  final String bio;
  final int uploads;
  final String followers;
  final String following;
  final String totalViews;
  final String engagementRate;
  final List<String> providers;
  final List<ProfileMomentItem> moments;
  final List<String> activities;
  final List<ProfileEventItem> events;

  /// Трек-статус профиля (виден другим пользователям), может отсутствовать.
  final MomentMusic? statusMusic;

  ProfileData copyWith({
    String? uid,
    String? displayName,
    String? email,
    String? photoUrl,
    String? bannerUrl,
    String? bannerColor,
    String? handle,
    String? bio,
    int? uploads,
    String? followers,
    String? following,
    String? totalViews,
    String? engagementRate,
    List<String>? providers,
    List<ProfileMomentItem>? moments,
    List<String>? activities,
    List<ProfileEventItem>? events,
    MomentMusic? statusMusic,
  }) {
    return ProfileData(
      uid: uid ?? this.uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      bannerColor: bannerColor ?? this.bannerColor,
      handle: handle ?? this.handle,
      bio: bio ?? this.bio,
      uploads: uploads ?? this.uploads,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      totalViews: totalViews ?? this.totalViews,
      engagementRate: engagementRate ?? this.engagementRate,
      providers: providers ?? this.providers,
      moments: moments ?? this.moments,
      activities: activities ?? this.activities,
      events: events ?? this.events,
      statusMusic: statusMusic ?? this.statusMusic,
    );
  }

  factory ProfileData.fromUserModel(
    UserModel user, {
    String? connectedSummary,
  }) {
    return ProfileData(
      uid: user.uid,
      displayName: user.displayName,
      email: user.email.isEmpty ? null : user.email,
      photoUrl: user.photoUrl,
      bannerUrl: user.bannerUrl,
      bannerColor: user.bannerColor,
      handle: user.handle,
      bio: user.bio,
      uploads: user.momentsCount,
      followers: _formatCount(user.followersCount),
      following: _formatCount(user.followingCount),
      totalViews: _formatCount(user.totalViews),
      engagementRate: user.momentsCount == 0 ? '0%' : '8.4%',
      providers: user.providers,
      statusMusic: user.statusMusic,
      activities: [
        if (connectedSummary != null && connectedSummary.isNotEmpty)
          'Signed in with $connectedSummary',
      ],
    );
  }

  static String _formatCount(int count) {
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '$count';
  }
}

abstract interface class ProfileRepository {
  Future<void> syncUserToFirestore(User user);
  Stream<ProfileData> watchProfile(User user);
  Future<void> updateProfile({
    required String displayName,
    required String bio,
  });

  /// Сохраняет новый публичный URL аватара в Firestore (`users/{uid}`).
  Future<void> updatePhotoUrl(String photoUrl);

  /// Сохраняет новый публичный URL обложки (баннера) в Firestore
  /// (`users/{uid}`).
  Future<void> updateBannerUrl(String bannerUrl);

  /// Сохраняет цвет обложки (`#RRGGBB`) и сбрасывает фото обложки.
  Future<void> updateBannerColor(String bannerColor);

  /// Полностью сбрасывает обложку (фото и цвет) к фирменному виду.
  Future<void> clearBanner();

  /// Сохраняет трек-статус профиля. `null` — убрать музыку из статуса.
  Future<void> updateStatusMusic(MomentMusic? music);
}

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl({
    required UserFirestoreService firestoreService,
    FirebaseAuth? firebaseAuth,
  }) : _firestoreService = firestoreService,
       _auth = firebaseAuth ?? FirebaseAuth.instance;

  final UserFirestoreService _firestoreService;
  final FirebaseAuth _auth;

  @override
  Future<void> syncUserToFirestore(User user) {
    return _firestoreService.ensureUserExists(user);
  }

  @override
  Stream<ProfileData> watchProfile(User user) {
    return _firestoreService.watchUser(user.uid).map((userModel) {
      if (userModel == null) {
        return ProfileData(
          uid: user.uid,
          displayName: user.displayNameOrFallback,
          email: user.email,
          photoUrl: user.photoURL,
          handle: user.handle,
        );
      }
      return ProfileData.fromUserModel(
        userModel,
        connectedSummary: user.connectedSummary,
      );
    });
  }

  @override
  Future<void> updateProfile({
    required String displayName,
    required String bio,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final trimmedName = displayName.trim();
    if (trimmedName.isNotEmpty) {
      await user.updateDisplayName(trimmedName);
    }

    await _firestoreService.updateProfile(
      uid: user.uid,
      displayName: displayName,
      bio: bio,
    );
  }

  @override
  Future<void> updatePhotoUrl(String photoUrl) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestoreService.updatePhotoUrl(uid: user.uid, photoUrl: photoUrl);
  }

  @override
  Future<void> updateBannerUrl(String bannerUrl) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestoreService.updateBannerUrl(
      uid: user.uid,
      bannerUrl: bannerUrl,
    );
  }

  @override
  Future<void> updateBannerColor(String bannerColor) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestoreService.updateBannerColor(
      uid: user.uid,
      bannerColor: bannerColor,
    );
  }

  @override
  Future<void> clearBanner() async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestoreService.clearBanner(uid: user.uid);
  }

  @override
  Future<void> updateStatusMusic(MomentMusic? music) async {
    final user = _auth.currentUser;
    if (user == null) return;

    await _firestoreService.updateStatusMusic(
      uid: user.uid,
      music: music?.toJson(),
    );
  }
}
