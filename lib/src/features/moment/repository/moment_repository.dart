import 'dart:async';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:share_moment/src/core/models/app_notification.dart';
import 'package:share_moment/src/core/service/imagekit_storage_service.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/model/moment_music.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';
import 'package:share_moment/src/features/notification/repository/notification_repository.dart';

typedef _JsonMap = Map<String, dynamic>;

class MomentFeedCursor {
  const MomentFeedCursor(this.document);
  final QueryDocumentSnapshot document;
}

class MomentFeedPage {
  const MomentFeedPage({
    required this.posts,
    required this.cursor,
    required this.hasMore,
  });

  final List<MomentPost> posts;
  final MomentFeedCursor? cursor;
  final bool hasMore;
}

enum PostLimitReason { dailyLimitReached, cooldown }

class PostLimitStatus {
  const PostLimitStatus({
    required this.usedToday,
    required this.dailyLimit,
    required this.remainingCooldown,
  });

  final int usedToday;
  final int dailyLimit;
  final Duration remainingCooldown;

  int get remainingToday => (dailyLimit - usedToday).clamp(0, dailyLimit);
  bool get isDailyLimitReached => usedToday >= dailyLimit;
  bool get isCooldownActive => remainingCooldown > Duration.zero;
  bool get canPost => !isDailyLimitReached && !isCooldownActive;

  int get remainingCooldownSeconds =>
      (remainingCooldown.inMilliseconds / 1000).ceil();
}

class PostLimitException implements Exception {
  const PostLimitException({
    required this.reason,
    required this.status,
    required this.message,
  });

  final PostLimitReason reason;
  final PostLimitStatus status;
  final String message;

  @override
  String toString() => message;
}

abstract interface class MomentRepository {
  Future<PostLimitStatus> checkPostLimit(String uid);

  Future<StoredFile> uploadPhoto({
    required Uint8List bytes,
    required String filename,
    String? contentType,
  });

  Future<void> deleteUploadedFile(String fileId);

  Future<String> createMomentPost({
    required String uid,
    required String authorName,
    required List<String> fileUrls,
    required List<String> fileIds,
    required String description,
    MomentVisibility visibility = MomentVisibility.public,
    MomentMusic? music,
    List<String> tags = const [],
  });

  Stream<List<MomentPost>> reelsFeedStream({int limit = 50});

  Stream<List<MomentPost>> followingFeedStream(String uid, {int limit = 50});

  Future<MomentFeedPage> reelsFeedPage({MomentFeedCursor? cursor, int limit});

  Stream<List<MomentPost>> userMomentsStream(
    String uid, {
    bool includePrivate = false,
    int limit = 50,
  });

  Future<void> deleteMomentPost({
    required String uid,
    required String postId,
    String? fileUrl,
    String? fileId,
    List<String> fileIds = const [],
  });

  Stream<bool> isPostLiked({required String postId, required String uid});

  Stream<int> likesCountStream(String postId);

  Future<void> toggleLike({required String postId, required String uid});

  Future<void> setPostLiked({
    required String postId,
    required String uid,
    required bool liked,
  });

  Stream<List<MomentComment>> commentsStream(String postId, {int limit});

  Stream<int> commentsCountStream(String postId);

  Future<MomentComment> addComment({
    required String postId,
    required String uid,
    required String text,
    String? parentId,
    String? gifUrl,
    String? imageUrl,
  });

  Future<void> deleteComment({
    required String postId,
    required String commentId,
    required String uid,
  });

  Stream<bool> isCommentLiked({
    required String postId,
    required String commentId,
    required String uid,
  });

  Stream<int> commentLikesCountStream({
    required String postId,
    required String commentId,
  });

  Future<void> toggleCommentLike({
    required String postId,
    required String commentId,
    required String uid,
  });

  Future<void> registerShare(String postId);

  Stream<int> viewsCountStream(String postId);

  Stream<int> authorTotalViewsStream(String authorUid);

  Future<void> registerView({
    required String postId,
    required String viewerUid,
    required String authorUid,
  });

  Future<void> updateMomentPost({
    required String uid,
    required String postId,
    required String authorName,
    required List<String> fileUrls,
    required List<String> fileIds,
    required String description,
    MomentVisibility visibility = MomentVisibility.public,
    MomentMusic? music,
    List<String> tags = const [],
  });

  Future<void> deletePhoto(String fileId);
}

class MomentRepositoryImpl implements MomentRepository {
  MomentRepositoryImpl({
    FirebaseFirestore? firestore,
    ImageKitStorageService? storageService,
    NotificationRepository? notificationRepository,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storageService ?? ImageKitStorageService(),
       _notifications = notificationRepository ?? NotificationRepository();

  static const String _overall = 'overall';
  static const String _users = 'users';
  static const String _moments = 'moments';
  static const String _following = 'following';
  static const String _likes = 'likes';
  static const String _comments = 'comments';
  static const String _timeField = 'uploaded_time';
  static const int _maxFollowingListeners = 30;

  static const int dailyPostLimit = 5;
  static const Duration postCooldown = Duration(seconds: 10);
  static const String _dailyPostCountField = 'dailyPostCount';
  static const String _lastPostAtField = 'lastPostAt';

  final FirebaseFirestore _firestore;
  final ImageKitStorageService _storage;
  final NotificationRepository _notifications;

  @override
  Future<PostLimitStatus> checkPostLimit(String uid) async {
    final userSnap = await _firestore.collection(_users).doc(uid).get();
    return _evaluateLimit(userSnap.data(), DateTime.now().toUtc());
  }

  @override
  Future<StoredFile> uploadPhoto({
    required Uint8List bytes,
    required String filename,
    String? contentType,
  }) {
    return _storage.upload(
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
  }

  @override
  Future<void> deleteUploadedFile(String fileId) {
    return _storage.delete(fileId);
  }

  @override
  Future<String> createMomentPost({
    required String uid,
    required String authorName,
    required List<String> fileUrls,
    required List<String> fileIds,
    required String description,
    MomentVisibility visibility = MomentVisibility.public,
    MomentMusic? music,
    List<String> tags = const [],
  }) async {
    final userRef = _firestore.collection(_users).doc(uid);
    final momentRef = userRef.collection(_moments).doc();
    final String postId = momentRef.id;

    // Обложка (первое фото) остаётся в `file_url` / `file_id` для старых
    // клиентов, уведомлений и пересылки в чат.
    final coverUrl = fileUrls.isEmpty ? '' : fileUrls.first;
    final coverId = fileIds.isEmpty ? '' : fileIds.first;

    final post = MomentPost(
      id: postId,
      fileUrl: coverUrl,
      fileId: coverId,
      fileUrls: fileUrls,
      fileIds: fileIds,
      description: description,
      userId: uid,
      authorName: authorName,
      visibility: visibility,
      music: music,
      tags: tags,
    );

    await _firestore.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final nowUtc = DateTime.now().toUtc();
      final status = _evaluateLimit(userSnap.data(), nowUtc);

      if (status.isDailyLimitReached) {
        throw PostLimitException(
          reason: PostLimitReason.dailyLimitReached,
          status: status,
          message:
              'Kunlik limit tugadi (${status.dailyLimit}/${status.dailyLimit}). '
              'Ertaga yana moment joylashingiz mumkin.',
        );
      }
      if (status.isCooldownActive) {
        throw PostLimitException(
          reason: PostLimitReason.cooldown,
          status: status,
          message:
              'Keyingi moment uchun ${status.remainingCooldownSeconds} soniya kuting.',
        );
      }

      final int nextDailyCount = status.usedToday + 1;

      transaction.set(momentRef, post.toUserMap());
      transaction.set(userRef, {
        'momentsCount': FieldValue.increment(1),
        _dailyPostCountField: nextDailyCount,
        _lastPostAtField: FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (visibility == MomentVisibility.public) {
        final overallRef = _firestore.collection(_overall).doc(postId);
        transaction.set(overallRef, post.toMap());
      }
    });

    return postId;
  }

  PostLimitStatus _evaluateLimit(
    Map<String, dynamic>? userData,
    DateTime nowUtc,
  ) {
    final rawLast = userData?[_lastPostAtField];
    final DateTime? lastPostAt = rawLast is Timestamp
        ? rawLast.toDate().toUtc()
        : null;
    final int rawCount =
        (userData?[_dailyPostCountField] as num?)?.toInt() ?? 0;

    final bool sameDay =
        lastPostAt != null && _isSameUtcDay(lastPostAt, nowUtc);
    final int usedToday = sameDay ? rawCount : 0;

    Duration remainingCooldown = Duration.zero;
    if (lastPostAt != null) {
      final elapsed = nowUtc.difference(lastPostAt);
      if (elapsed < postCooldown) {
        final remaining = postCooldown - elapsed;
        remainingCooldown = remaining > postCooldown ? postCooldown : remaining;
      }
    }

    return PostLimitStatus(
      usedToday: usedToday,
      dailyLimit: dailyPostLimit,
      remainingCooldown: remainingCooldown,
    );
  }

  bool _isSameUtcDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Stream<List<MomentPost>> reelsFeedStream({int limit = 50}) {
    return _firestore
        .collection(_overall)
        .orderBy(_timeField, descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => _mapSnapshot(snapshot));
  }

  @override
  Stream<List<MomentPost>> followingFeedStream(String uid, {int limit = 50}) {
    if (uid.isEmpty) return Stream<List<MomentPost>>.value(const []);

    final followingStream = _firestore
        .collection(_users)
        .doc(uid)
        .collection(_following)
        .limit(_maxFollowingListeners)
        .snapshots();

    late final StreamController<List<MomentPost>> controller;
    StreamSubscription<QuerySnapshot>? followingSub;
    final Map<String, StreamSubscription<List<MomentPost>>> postSubs = {};
    final Map<String, List<MomentPost>> postsByAuthor = {};

    void emitCombined() {
      if (controller.isClosed) return;
      final merged =
          <MomentPost>[for (final list in postsByAuthor.values) ...list]
            ..sort((a, b) {
              final aTime =
                  a.uploadedTime ?? DateTime.fromMillisecondsSinceEpoch(0);
              final bTime =
                  b.uploadedTime ?? DateTime.fromMillisecondsSinceEpoch(0);
              return bTime.compareTo(aTime);
            });
      controller.add(merged.take(limit).toList());
    }

    void syncAuthorSubscriptions(Set<String> followingUids) {
      final allowedUids = Set<String>.from(followingUids)..remove(uid);

      final removed = postSubs.keys
          .where((id) => !allowedUids.contains(id))
          .toList();
      for (final targetUid in removed) {
        postSubs.remove(targetUid)?.cancel();
        postsByAuthor.remove(targetUid);
      }

      if (allowedUids.isEmpty) {
        emitCombined();
        return;
      }

      for (final targetUid in allowedUids) {
        if (postSubs.containsKey(targetUid)) continue;
        postSubs[targetUid] =
            userMomentsStream(
              targetUid,
              includePrivate: true,
              limit: 20,
            ).listen((posts) {
              postsByAuthor[targetUid] = posts;
              emitCombined();
            }, onError: (_) {});
      }
    }

    controller = StreamController<List<MomentPost>>(
      onListen: () {
        followingSub = followingStream.listen((snap) {
          syncAuthorSubscriptions(snap.docs.map((d) => d.id).toSet());
        }, onError: controller.addError);
      },
      onCancel: () async {
        await followingSub?.cancel();
        for (final sub in postSubs.values) {
          await sub.cancel();
        }
        postSubs.clear();
        postsByAuthor.clear();
      },
    );

    return controller.stream;
  }

  @override
  Future<MomentFeedPage> reelsFeedPage({
    MomentFeedCursor? cursor,
    int limit = 10,
  }) async {
    var query = _firestore
        .collection(_overall)
        .orderBy(_timeField, descending: true)
        .orderBy(FieldPath.documentId, descending: true);
    if (cursor != null) query = query.startAfterDocument(cursor.document);

    final snapshot = await query.limit(limit + 1).get();
    final pageDocs = snapshot.docs.take(limit).toList(growable: false);
    return MomentFeedPage(
      posts: pageDocs
          .map((doc) => MomentPost.fromMap(id: doc.id, map: doc.data()))
          .toList(growable: false),
      cursor: pageDocs.isEmpty ? cursor : MomentFeedCursor(pageDocs.last),
      hasMore: snapshot.docs.length > limit,
    );
  }

  @override
  Stream<List<MomentPost>> userMomentsStream(
    String uid, {
    bool includePrivate = false,
    int limit = 50,
  }) {
    if (uid.isEmpty) return Stream<List<MomentPost>>.value(const []);
    return _firestore
        .collection(_users)
        .doc(uid)
        .collection(_moments)
        .orderBy(_timeField, descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
          final posts = _mapSnapshot(snapshot, fallbackUserId: uid);
          if (includePrivate) return posts;
          return posts.where((post) => post.isPublic).toList();
        });
  }

  @override
  Future<void> deleteMomentPost({
    required String uid,
    required String postId,
    String? fileUrl,
    String? fileId,
    List<String> fileIds = const [],
  }) async {
    final userRef = _firestore.collection(_users).doc(uid);
    final WriteBatch batch = _firestore.batch();
    batch.delete(_firestore.collection(_overall).doc(postId));
    batch.delete(userRef.collection(_moments).doc(postId));
    batch.set(userRef, {
      'momentsCount': FieldValue.increment(-1),
    }, SetOptions(merge: true));
    await batch.commit();

    // Удаляем ВСЕ файлы поста из ImageKit. Ошибка удаления одного файла не
    // должна блокировать удаление остальных.
    final idsToDelete = <String>{
      if (fileId != null && fileId.trim().isNotEmpty) fileId.trim(),
      ...fileIds.map((id) => id.trim()).where((id) => id.isNotEmpty),
    };
    for (final id in idsToDelete) {
      try {
        await _storage.delete(id);
      } catch (error) {
        debugPrint('deleteMomentPost: failed to delete file $id: $error');
      }
    }

    if (fileUrl != null && fileUrl.trim().isNotEmpty) {
      try {
        await CachedNetworkImage.evictFromCache(fileUrl.trim());
      } catch (error) {
        debugPrint('deleteMomentPost: failed to evict cache: $error');
      }
    }
  }

  @override
  Stream<bool> isPostLiked({required String postId, required String uid}) {
    if (postId.isEmpty || uid.isEmpty) return Stream<bool>.value(false);
    return _firestore
        .collection(_overall)
        .doc(postId)
        .collection(_likes)
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists);
  }

  @override
  Stream<int> likesCountStream(String postId) {
    if (postId.isEmpty) return Stream<int>.value(0);
    return _firestore
        .collection(_overall)
        .doc(postId)
        .snapshots()
        .map((doc) => (doc.data()?['likesCount'] as num?)?.toInt() ?? 0);
  }

  @override
  Future<void> toggleLike({required String postId, required String uid}) {
    return _setLikeState(postId: postId, uid: uid);
  }

  @override
  Future<void> setPostLiked({
    required String postId,
    required String uid,
    required bool liked,
  }) {
    return _setLikeState(postId: postId, uid: uid, desiredState: liked);
  }

  Future<void> _setLikeState({
    required String postId,
    required String uid,
    bool? desiredState,
  }) async {
    final postRef = _firestore.collection(_overall).doc(postId);
    final likeRef = postRef.collection(_likes).doc(uid);

    final notifyTarget = await _firestore
        .runTransaction<({String ownerUid, String? previewUrl})?>((
          transaction,
        ) async {
          final likeSnapshot = await transaction.get(likeRef);
          final postSnapshot = await transaction.get(postRef);
          if (!postSnapshot.exists) {
            throw StateError('Публикация больше недоступна.');
          }

          final isLiked = likeSnapshot.exists;
          final nextLiked = desiredState ?? !isLiked;
          if (isLiked == nextLiked) return null;

          if (nextLiked) {
            transaction.set(likeRef, {
              'uid': uid,
              'createdAt': FieldValue.serverTimestamp(),
            });
          } else {
            transaction.delete(likeRef);
          }
          transaction.update(postRef, {
            'likesCount': FieldValue.increment(nextLiked ? 1 : -1),
          });

          if (!nextLiked) return null;
          final data = postSnapshot.data();
          final ownerUid = (data?['user'] as String?) ?? '';
          if (ownerUid.isEmpty || ownerUid == uid) return null;
          return (ownerUid: ownerUid, previewUrl: data?['file_url'] as String?);
        });

    if (notifyTarget != null) {
      unawaited(
        _notifications
            .sendNotification(
              targetUid: notifyTarget.ownerUid,
              actorUid: uid,
              type: NotificationType.like,
              postId: postId,
              postPreviewUrl: notifyTarget.previewUrl,
            )
            .catchError((_) {}),
      );
    }
  }

  @override
  Stream<List<MomentComment>> commentsStream(String postId, {int limit = 100}) {
    if (postId.isEmpty) return Stream<List<MomentComment>>.value(const []);
    return _firestore
        .collection(_overall)
        .doc(postId)
        .collection(_comments)
        .orderBy('createdAt', descending: false)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => MomentComment.fromMap(id: doc.id, map: doc.data()))
              .toList(),
        );
  }

  /// Читает сохранённое поле `commentsCount` вместо загрузки всей подколлекции.
  @override
  Stream<int> commentsCountStream(String postId) {
    if (postId.isEmpty) return Stream<int>.value(0);
    return _firestore
        .collection(_overall)
        .doc(postId)
        .snapshots()
        .map((doc) => (doc.data()?['commentsCount'] as num?)?.toInt() ?? 0);
  }

  @override
  Future<MomentComment> addComment({
    required String postId,
    required String uid,
    required String text,
    String? parentId,
    String? gifUrl,
    String? imageUrl,
  }) async {
    final trimmed = text.trim();
    final gif = (gifUrl ?? '').trim();
    final image = (imageUrl ?? '').trim();
    if (trimmed.isEmpty && gif.isEmpty && image.isEmpty) {
      throw StateError('Пустой комментарий');
    }

    final postRef = _firestore.collection(_overall).doc(postId);
    final author = await _commentAuthor(uid);
    final commentRef = postRef.collection(_comments).doc();
    final cleanParent = (parentId != null && parentId.isNotEmpty)
        ? parentId
        : null;
    final createdAt = DateTime.now();

    final WriteBatch batch = _firestore.batch();
    batch.set(commentRef, {
      'text': trimmed,
      if (gif.isNotEmpty) 'gif_url': gif,
      if (image.isNotEmpty) 'image_url': image,
      if (cleanParent != null) 'parent_id': cleanParent,
      'user': uid,
      'user_name': author.name,
      if (author.photo.isNotEmpty) 'user_photo': author.photo,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(postRef, {'commentsCount': FieldValue.increment(1)});

    await batch.commit();

    final previewText = trimmed.isNotEmpty
        ? trimmed
        : (gif.isNotEmpty ? 'Sent a GIF' : 'Sent an image');
    unawaited(
      _notifyComment(postId: postId, actorUid: uid, commentText: previewText),
    );

    return MomentComment(
      id: commentRef.id,
      text: trimmed,
      userId: uid,
      userName: author.name,
      userPhoto: author.photo,
      parentId: cleanParent,
      gifUrl: gif.isNotEmpty ? gif : null,
      imageUrl: image.isNotEmpty ? image : null,
      createdAt: createdAt,
    );
  }

  Future<void> _notifyComment({
    required String postId,
    required String actorUid,
    required String commentText,
  }) async {
    try {
      final postDoc = await _firestore.collection(_overall).doc(postId).get();
      final data = postDoc.data();
      final postOwnerUid = (data?['user'] as String?) ?? '';
      if (postOwnerUid.isEmpty || postOwnerUid == actorUid) return;

      await _notifications.sendNotification(
        targetUid: postOwnerUid,
        actorUid: actorUid,
        type: NotificationType.comment,
        postId: postId,
        postPreviewUrl: data?['file_url'] as String?,
        commentText: commentText,
      );
    } catch (_) {}
  }

  @override
  Future<void> deleteComment({
    required String postId,
    required String commentId,
    required String uid,
  }) async {
    final postRef = _firestore.collection(_overall).doc(postId);
    final commentsRef = postRef.collection(_comments);

    final snapshot = await commentsRef.doc(commentId).get();
    if (!snapshot.exists) return;
    if ((snapshot.data()?['user'] as String?) != uid) {
      throw StateError('Можно удалять только свои комментарии.');
    }

    final toDelete = <String>[commentId];
    final queue = <String>[commentId];
    while (queue.isNotEmpty) {
      final parent = queue.removeLast();
      final children = await commentsRef
          .where('parent_id', isEqualTo: parent)
          .get();
      for (final doc in children.docs) {
        toDelete.add(doc.id);
        queue.add(doc.id);
      }
    }

    final WriteBatch batch = _firestore.batch();
    for (final id in toDelete) {
      batch.delete(commentsRef.doc(id));
    }
    batch.update(postRef, {
      'commentsCount': FieldValue.increment(-toDelete.length),
    });

    await batch.commit();
  }

  @override
  Future<void> registerShare(String postId) async {
    if (postId.isEmpty) return;
    try {
      await _firestore.collection(_overall).doc(postId).update({
        'sharesCount': FieldValue.increment(1),
      });
    } on FirebaseException catch (e) {
      if (e.code != 'not-found') rethrow;
    }
  }

  DocumentReference<_JsonMap> _commentRef(String postId, String commentId) {
    return _firestore
        .collection(_overall)
        .doc(postId)
        .collection(_comments)
        .doc(commentId);
  }

  @override
  Stream<bool> isCommentLiked({
    required String postId,
    required String commentId,
    required String uid,
  }) {
    if (postId.isEmpty || commentId.isEmpty || uid.isEmpty) {
      return Stream<bool>.value(false);
    }
    return _commentRef(
      postId,
      commentId,
    ).collection(_likes).doc(uid).snapshots().map((doc) => doc.exists);
  }

  @override
  Stream<int> commentLikesCountStream({
    required String postId,
    required String commentId,
  }) {
    if (postId.isEmpty || commentId.isEmpty) return Stream<int>.value(0);
    return _commentRef(postId, commentId).snapshots().map(
      (doc) => (doc.data()?['likesCount'] as num?)?.toInt() ?? 0,
    );
  }

  @override
  Future<void> toggleCommentLike({
    required String postId,
    required String commentId,
    required String uid,
  }) async {
    final commentRef = _commentRef(postId, commentId);
    final likeRef = commentRef.collection(_likes).doc(uid);

    await _firestore.runTransaction((transaction) async {
      final likeSnapshot = await transaction.get(likeRef);
      final commentSnapshot = await transaction.get(commentRef);
      if (!commentSnapshot.exists) {
        throw StateError('Комментарий больше недоступен.');
      }

      if (likeSnapshot.exists) {
        transaction.delete(likeRef);
        transaction.update(commentRef, {
          'likesCount': FieldValue.increment(-1),
        });
      } else {
        transaction.set(likeRef, {
          'uid': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.update(commentRef, {'likesCount': FieldValue.increment(1)});
      }
    });
  }

  @override
  Stream<int> viewsCountStream(String postId) {
    if (postId.isEmpty) return Stream<int>.value(0);
    return _firestore
        .collection(_overall)
        .doc(postId)
        .snapshots()
        .map((doc) => (doc.data()?['viewsCount'] as num?)?.toInt() ?? 0);
  }

  @override
  Stream<int> authorTotalViewsStream(String authorUid) {
    if (authorUid.isEmpty) return Stream<int>.value(0);
    return _firestore
        .collection(_overall)
        .where('user', isEqualTo: authorUid)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.fold<int>(
            0,
            (total, doc) =>
                total + ((doc.data()['viewsCount'] as num?)?.toInt() ?? 0),
          ),
        );
  }

  @override
  Future<void> registerView({
    required String postId,
    required String viewerUid,
    required String authorUid,
  }) async {
    if (postId.isEmpty) return;
    try {
      final docRef = _firestore.collection(_overall).doc(postId);

      if (viewerUid.isNotEmpty && viewerUid == authorUid) {
        await _firestore.runTransaction((transaction) async {
          final snapshot = await transaction.get(docRef);
          if (!snapshot.exists) return;
          if (snapshot.data()?['authorViewed'] == true) return;
          transaction.update(docRef, {
            'viewsCount': FieldValue.increment(1),
            'authorViewed': true,
          });
        });
        return;
      }

      await docRef.update({'viewsCount': FieldValue.increment(1)});
    } catch (error) {
      debugPrint('registerView failed: post=$postId, $error');
    }
  }

  @override
  Future<void> updateMomentPost({
    required String uid,
    required String postId,
    required String authorName,
    required List<String> fileUrls,
    required List<String> fileIds,
    required String description,
    MomentVisibility visibility = MomentVisibility.public,
    MomentMusic? music,
    List<String> tags = const [],
  }) async {
    final momentRef = _firestore
        .collection(_users)
        .doc(uid)
        .collection(_moments)
        .doc(postId);
    final overallRef = _firestore.collection(_overall).doc(postId);

    final momentSnapshot = await momentRef.get();
    final overallSnapshot = await overallRef.get();

    // Обложка — первое фото; остальные фото уходят в `file_urls` / `file_ids`.
    final coverUrl = fileUrls.isEmpty ? '' : fileUrls.first;
    final coverId = fileIds.isEmpty ? '' : fileIds.first;

    final content = <String, dynamic>{
      'file_url': coverUrl,
      'file_id': coverId,
      if (fileUrls.isEmpty)
        'file_urls': FieldValue.delete()
      else
        'file_urls': fileUrls,
      if (fileIds.isEmpty)
        'file_ids': FieldValue.delete()
      else
        'file_ids': fileIds,
      'description': description,
      'visibility': visibility.value,
      if (authorName.trim().isNotEmpty)
        'user_name': authorName.trim()
      else
        'user_name': FieldValue.delete(),
      if (tags.isEmpty) 'tags': FieldValue.delete() else 'tags': tags,
      if (music == null)
        'music': FieldValue.delete()
      else
        'music': music.toJson(),
    };

    final batch = _firestore.batch();
    batch.set(momentRef, content, SetOptions(merge: true));

    if (visibility == MomentVisibility.public) {
      if (overallSnapshot.exists) {
        batch.set(overallRef, content, SetOptions(merge: true));
      } else {
        final uploadedTime =
            momentSnapshot.data()?[_timeField] ?? FieldValue.serverTimestamp();
        batch.set(overallRef, {
          ...content,
          'user': uid,
          _timeField: uploadedTime,
          'likesCount': 0,
          'commentsCount': 0,
          'sharesCount': 0,
          'viewsCount': 0,
        });
      }
    } else if (overallSnapshot.exists) {
      batch.delete(overallRef);
    }

    await batch.commit();
  }

  @override
  Future<void> deletePhoto(String fileId) async {
    await _storage.delete(fileId);
  }

  Future<({String name, String photo})> _commentAuthor(String uid) async {
    final doc = await _firestore.collection(_users).doc(uid).get();
    final data = doc.data() ?? const <String, dynamic>{};
    final name = (data['displayName'] as String?)?.trim() ?? '';
    final photo = (data['photoUrl'] as String?)?.trim() ?? '';
    return (name: name.isEmpty ? 'Setlog User' : name, photo: photo);
  }

  List<MomentPost> _mapSnapshot(
    QuerySnapshot snapshot, {
    String? fallbackUserId,
  }) {
    return snapshot.docs.map((doc) {
      final raw = doc.data();
      final map = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};

      return MomentPost.fromMap(
        id: doc.id,
        map: map,
        fallbackUserId: fallbackUserId,
      );
    }).toList();
  }
}
