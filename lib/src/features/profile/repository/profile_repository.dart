import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/core/service/user_firestore_service.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';

class ProfileMomentItem {
  const ProfileMomentItem({
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final int tone;
  final IconData icon;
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
  });

  final String uid;
  final String displayName;
  final String? email;
  final String? photoUrl;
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

  factory ProfileData.fromUserModel(UserModel user, {String? connectedSummary}) {
    return ProfileData(
      uid: user.uid,
      displayName: user.displayName,
      email: user.email.isEmpty ? null : user.email,
      photoUrl: user.photoUrl,
      handle: user.handle,
      bio: user.bio,
      uploads: user.momentsCount,
      followers: _formatCount(user.followersCount),
      following: _formatCount(user.followingCount),
      totalViews: _formatCount(user.totalViews),
      engagementRate: user.totalViews == 0 ? '0%' : '8.4%',
      providers: user.providers,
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
}

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl({
    required UserFirestoreService firestoreService,
    FirebaseAuth? firebaseAuth,
  })  : _firestoreService = firestoreService,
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
}