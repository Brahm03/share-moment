import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/features/notification/repository/notification_repository.dart';

enum FollowListType { followers, following }

class FollowChangeEvent {
  const FollowChangeEvent({
    required this.targetUid,
    required this.isFollowing,
  });

  final String targetUid;
  final bool isFollowing;
}

class FollowListPage {
  const FollowListPage({
    required this.users,
    required this.followingUids,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<UserModel> users;
  final Set<String> followingUids;
  final DocumentSnapshot? lastDocument;
  final bool hasMore;
}

abstract interface class FollowRepository {
  Stream<FollowChangeEvent> get changes;

  Stream<bool> watchIsFollowing({
    required String currentUid,
    required String targetUid,
  });

  Future<bool> canViewPrivateMoments({
    required String currentUid,
    required String targetUid,
  });

  Stream<bool> watchCanViewPrivateMoments({
    required String currentUid,
    required String targetUid,
  });

  Future<bool> toggleFollow({
    required String currentUid,
    required String targetUid,
  });

  Future<FollowListPage> fetchFollowList({
    required String targetUid,
    required FollowListType type,
    required String? currentUid,
    DocumentSnapshot? startAfter,
    int limit = 20,
  });

  void dispose();
}

class FollowRepositoryImpl implements FollowRepository {
  FollowRepositoryImpl({
    FirebaseFirestore? firestore,
    NotificationRepository? notificationRepository,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _notifications = notificationRepository ?? NotificationRepository();

  static const String _users = 'users';
  static const String _followers = 'followers';
  static const String _following = 'following';

  final FirebaseFirestore _firestore;
  final NotificationRepository _notifications;
  final StreamController<FollowChangeEvent> _changesController =
      StreamController<FollowChangeEvent>.broadcast();

  @override
  Stream<FollowChangeEvent> get changes => _changesController.stream;

  @override
  Stream<bool> watchIsFollowing({
    required String currentUid,
    required String targetUid,
  }) {
    if (currentUid.isEmpty || targetUid.isEmpty || currentUid == targetUid) {
      return Stream<bool>.value(false);
    }

    return _firestore
        .collection(_users)
        .doc(currentUid)
        .collection(_following)
        .doc(targetUid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  @override
  Future<bool> canViewPrivateMoments({
    required String currentUid,
    required String targetUid,
  }) async {
    if (currentUid.isEmpty || targetUid.isEmpty) return false;
    if (currentUid == targetUid) return true;

    final userRef = _firestore.collection(_users).doc(currentUid);
    final results = await Future.wait([
      userRef.collection(_following).doc(targetUid).get(),
      userRef.collection(_followers).doc(targetUid).get(),
    ]);

    return results[0].exists || results[1].exists;
  }

  @override
  Stream<bool> watchCanViewPrivateMoments({
    required String currentUid,
    required String targetUid,
  }) {
    if (currentUid.isEmpty || targetUid.isEmpty) {
      return Stream<bool>.value(false);
    }
    if (currentUid == targetUid) {
      return Stream<bool>.value(true);
    }

    final userRef = _firestore.collection(_users).doc(currentUid);
    final followingStream =
        userRef.collection(_following).doc(targetUid).snapshots();
    final followerStream =
        userRef.collection(_followers).doc(targetUid).snapshots();

    late final StreamController<bool> controller;
    StreamSubscription<DocumentSnapshot>? followingSub;
    StreamSubscription<DocumentSnapshot>? followerSub;

    bool? isFollowing;
    bool? isFollower;

    void emitIfReady() {
      if (isFollowing != null && isFollower != null && !controller.isClosed) {
        controller.add(isFollowing! || isFollower!);
      }
    }

    controller = StreamController<bool>(
      onListen: () {
        followingSub = followingStream.listen(
          (doc) {
            isFollowing = doc.exists;
            emitIfReady();
          },
          onError: controller.addError,
        );
        followerSub = followerStream.listen(
          (doc) {
            isFollower = doc.exists;
            emitIfReady();
          },
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await followingSub?.cancel();
        await followerSub?.cancel();
      },
    );

    return controller.stream.distinct();
  }

  @override
  Future<bool> toggleFollow({
    required String currentUid,
    required String targetUid,
  }) async {
    if (currentUid.isEmpty || targetUid.isEmpty || currentUid == targetUid) {
      return false;
    }

    final currentUserRef = _firestore.collection(_users).doc(currentUid);
    final targetUserRef = _firestore.collection(_users).doc(targetUid);
    final followingRef = currentUserRef.collection(_following).doc(targetUid);
    final followerRef = targetUserRef.collection(_followers).doc(currentUid);

    final nowFollowing = await _firestore.runTransaction<bool>((tx) async {
      final followingSnap = await tx.get(followingRef);
      final followerSnap = await tx.get(followerRef);
      final currentUserSnap = await tx.get(currentUserRef);
      final targetUserSnap = await tx.get(targetUserRef);

      if (!targetUserSnap.exists) {
        throw StateError('User not found');
      }

      final wasFollowing = followingSnap.exists;
      final currentFollowingCount =
          (currentUserSnap.data()?['followingCount'] as num?)?.toInt() ?? 0;
      final targetFollowersCount =
          (targetUserSnap.data()?['followersCount'] as num?)?.toInt() ?? 0;

      if (wasFollowing) {
        tx.delete(followingRef);
        if (followerSnap.exists) {
          tx.delete(followerRef);
        }
        if (currentUserSnap.exists && currentFollowingCount > 0) {
          tx.update(currentUserRef, {
            'followingCount': currentFollowingCount - 1,
          });
        }
        if (followerSnap.exists && targetFollowersCount > 0) {
          tx.update(targetUserRef, {
            'followersCount': targetFollowersCount - 1,
          });
        }
        return false;
      } else {
        final now = FieldValue.serverTimestamp();
        tx.set(followingRef, {'uid': targetUid, 'createdAt': now});
        if (!followerSnap.exists) {
          tx.set(followerRef, {'uid': currentUid, 'createdAt': now});
        }
        if (currentUserSnap.exists) {
          tx.update(currentUserRef, {
            'followingCount': currentFollowingCount + 1,
          });
        }
        if (!followerSnap.exists) {
          tx.update(targetUserRef, {
            'followersCount': targetFollowersCount + 1,
          });
        }
        return true;
      }
    });

    if (nowFollowing) {
      unawaited(
        _notifications
            .sendNotification(
              targetUid: targetUid,
              actorUid: currentUid,
              type: NotificationType.follow,
            )
            .catchError((_) {}),
      );
    }

    if (!_changesController.isClosed) {
      _changesController.add(
        FollowChangeEvent(targetUid: targetUid, isFollowing: nowFollowing),
      );
    }

    return nowFollowing;
  }

  @override
  Future<FollowListPage> fetchFollowList({
    required String targetUid,
    required FollowListType type,
    required String? currentUid,
    DocumentSnapshot? startAfter,
    int limit = 20,
  }) async {
    final subcollection =
        type == FollowListType.followers ? _followers : _following;

    Query query = _firestore
        .collection(_users)
        .doc(targetUid)
        .collection(subcollection)
        .orderBy('createdAt', descending: true)
        .limit(limit);

    if (startAfter != null) {
      query = query.startAfterDocument(startAfter);
    }

    final relationSnap = await query.get();
    final relationDocs = relationSnap.docs;

    if (relationDocs.isEmpty) {
      return const FollowListPage(
        users: [],
        followingUids: {},
        lastDocument: null,
        hasMore: false,
      );
    }

    final List<String> orderedUids =
        relationDocs.map((doc) => doc.id).toList();
    final Map<String, UserModel> usersById = {};

    for (final chunk in _chunks(orderedUids, 10)) {
      final snap = await _firestore
          .collection(_users)
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        usersById[doc.id] = UserModel.fromFirestore(doc);
      }
    }

    final Set<String> followingUids = {};
    if (currentUid != null && currentUid.isNotEmpty) {
      if (type == FollowListType.following && targetUid == currentUid) {
        followingUids.addAll(orderedUids);
      } else {
        final List<String> checkUids =
            orderedUids.where((id) => id != currentUid).toList();
        for (final chunk in _chunks(checkUids, 10)) {
          final snap = await _firestore
              .collection(_users)
              .doc(currentUid)
              .collection(_following)
              .where(FieldPath.documentId, whereIn: chunk)
              .get();
          for (final doc in snap.docs) {
            followingUids.add(doc.id);
          }
        }
      }
    }

    final List<UserModel> orderedUsers = [
      for (final uid in orderedUids)
        if (usersById.containsKey(uid)) usersById[uid]!,
    ];

    return FollowListPage(
      users: orderedUsers,
      followingUids: followingUids,
      lastDocument: relationDocs.last,
      hasMore: relationDocs.length == limit,
    );
  }

  List<List<String>> _chunks(List<String> items, int size) {
    final List<List<String>> result = [];
    for (var i = 0; i < items.length; i += size) {
      final end = i + size > items.length ? items.length : i + size;
      result.add(items.sublist(i, end));
    }
    return result;
  }

  @override
  void dispose() {
    _changesController.close();
  }
}