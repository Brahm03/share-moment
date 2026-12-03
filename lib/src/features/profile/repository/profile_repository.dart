import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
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
    this.displayName = '',
    this.email,
    this.photoUrl,
    this.handle = '@setlog',
    this.bio = 'Setlog Creator',
    this.uploads = 45,
    this.followers = '1,420',
    this.following = '310',
    this.totalViews = '24.8K',
    this.engagementRate = '8.4%',
    this.moments = const [],
    this.activities = const [],
    this.events = const [],
  });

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
  final List<ProfileMomentItem> moments;
  final List<String> activities;
  final List<ProfileEventItem> events;

  ProfileData copyWith({
    String? displayName,
    String? email,
    String? photoUrl,
    String? handle,
    String? bio,
    int? uploads,
    String? followers,
    String? following,
    String? totalViews,
    String? engagementRate,
    List<ProfileMomentItem>? moments,
    List<String>? activities,
    List<ProfileEventItem>? events,
  }) {
    return ProfileData(
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      handle: handle ?? this.handle,
      bio: bio ?? this.bio,
      uploads: uploads ?? this.uploads,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      totalViews: totalViews ?? this.totalViews,
      engagementRate: engagementRate ?? this.engagementRate,
      moments: moments ?? this.moments,
      activities: activities ?? this.activities,
      events: events ?? this.events,
    );
  }
}

abstract interface class ProfileRepository {
  Future<ProfileData> loadProfile();
  Future<ProfileData> updateProfile({
    required String displayName,
    required String bio,
  });
}

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl({FirebaseAuth? firebaseAuth})
      : _auth = firebaseAuth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  String _bio = 'Setlog Creator';

  static const _defaultMoments = <ProfileMomentItem>[
    ProfileMomentItem(
      title: 'Golden Gate Sunrise',
      subtitle: 'Shot on iPhone 15 Pro',
      tone: 0,
      icon: Icons.landscape_outlined,
    ),
    ProfileMomentItem(
      title: 'Downtown Coffee Shop',
      subtitle: 'Brisk morning editing session',
      tone: 1,
      icon: Icons.landscape_outlined,
    ),
    ProfileMomentItem(
      title: 'Studio Lighting Setup',
      subtitle: 'Behind the scenes rig check',
      tone: 2,
      icon: Icons.landscape_outlined,
    ),
    ProfileMomentItem(
      title: 'Autumn Alley Walk',
      subtitle: 'Afternoon stroll in the park',
      tone: 3,
      icon: Icons.landscape_outlined,
    ),
    ProfileMomentItem(
      title: 'Night Skyline Timelapse',
      subtitle: 'Long exposure testing',
      tone: 4,
      icon: Icons.landscape_outlined,
    ),
    ProfileMomentItem(
      title: 'Weekend Desk Setup',
      subtitle: 'Minimalist gear arrangement',
      tone: 1,
      icon: Icons.delete_outline,
    ),
  ];

  @override
  Future<ProfileData> loadProfile() async {
    final user = _auth.currentUser;
    final name = user.displayNameOrFallback;

    return ProfileData(
      displayName: name,
      email: user?.email,
      photoUrl: user?.photoURL,
      handle: user.handle,
      bio: _bio,
      moments: _defaultMoments,
      activities: [
        'Published new video Golden Gate Sunrise',
        'Updated profile bio and social links',
        'Signed in with ${user.connectedSummary}',
      ],
      events: [
        ProfileEventItem(
          who: 'Sarah Jenkins',
          verb: 'started following',
          what: name,
          when: '12m ago',
          tone: 0,
        ),
        const ProfileEventItem(
          who: 'Marcus Vance',
          verb: 'liked your video',
          what: 'Golden Gate Sunrise',
          when: '1h ago',
          tone: 1,
        ),
        const ProfileEventItem(
          who: 'Elena Rostova',
          verb: 'commented on',
          what: 'Downtown Coffee Shop',
          when: '3h ago',
          tone: 2,
        ),
      ],
    );
  }

  @override
  Future<ProfileData> updateProfile({
    required String displayName,
    required String bio,
  }) async {
    final user = _auth.currentUser;
    final trimmedName = displayName.trim();
    final trimmedBio = bio.trim();

    if (user != null && trimmedName.isNotEmpty) {
      await user.updateDisplayName(trimmedName);
      await user.reload();
    }
    if (trimmedBio.isNotEmpty) {
      _bio = trimmedBio;
    }

    return loadProfile();
  }
}