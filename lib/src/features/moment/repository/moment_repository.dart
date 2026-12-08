import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/core/service/appwrite_storage_service.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';

/// Хранилище постов: файл — в Appwrite, метаданные — в Firebase Firestore.
///
/// Имена коллекций (`overall`, `moments`) и поле времени (`uploaded_time`)
/// чувствительны к регистру и должны совпадать с консолью Firestore.
abstract interface class MomentRepository {
  /// Загружает байты фото в Appwrite Storage и отдаёт публичный URL.
  Future<StoredFile> uploadPhoto({
    required Uint8List bytes,
    required String filename,
    String? contentType,
  });

  /// Удаляет загруженный файл, если публикация метаданных не удалась.
  Future<void> deleteUploadedFile(String fileId);

  /// Публикует пост:
  /// - `public` — в `overall` и `users/{uid}/moments` с ОДНИМ postId;
  /// - `private` — только в `users/{uid}/moments`.
  /// Возвращает id созданного документа.
  Future<String> createMomentPost({
    required String uid,
    required String authorName,
    required String fileUrl,
    required String description,
    MomentVisibility visibility = MomentVisibility.public,
  });

  /// Лента в стиле Reels: только публичные посты из `overall` (свежие сверху).
  Stream<List<MomentPost>> reelsFeedStream({int limit = 50});

  /// Лента для вкладки `Following`: посты (`public` и `private`) пользователей
  /// из `followers` и `following` текущего [uid], отсортированные по времени.
  Stream<List<MomentPost>> followingFeedStream(String uid, {int limit = 50});

  /// Личные моменты пользователя из `users/{uid}/moments` (свежие сверху).
  /// Если [includePrivate] == false, скрывает приватные моменты.
  Stream<List<MomentPost>> userMomentsStream(
    String uid, {
    bool includePrivate = false,
    int limit = 50,
  });

  /// Удаляет пост с одним и тем же id из `overall` и `users/{uid}/moments`,
  /// а также сам файл из Appwrite (если передан [fileUrl]).
  Future<void> deleteMomentPost({
    required String uid,
    required String postId,
    String? fileUrl,
  });
}

class MomentRepositoryImpl implements MomentRepository {
  MomentRepositoryImpl({
    FirebaseFirestore? firestore,
    AppwriteStorageService? storageService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storageService ?? AppwriteStorageService();

  static const String _overall = 'overall';
  static const String _users = 'users';
  static const String _moments = 'moments';
  static const String _followers = 'followers';
  static const String _following = 'following';
  static const String _timeField = 'uploaded_time';

  final FirebaseFirestore _firestore;
  final AppwriteStorageService _storage;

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
    required String fileUrl,
    required String description,
    MomentVisibility visibility = MomentVisibility.public,
  }) async {
    final momentRef = _firestore
        .collection(_users)
        .doc(uid)
        .collection(_moments)
        .doc();
    final String postId = momentRef.id;

    final post = MomentPost(
      id: postId,
      fileUrl: fileUrl,
      description: description,
      userId: uid,
      authorName: authorName,
      visibility: visibility,
    );

    final WriteBatch batch = _firestore.batch();
    batch.set(momentRef, post.toUserMap());

    if (visibility == MomentVisibility.public) {
      final overallRef = _firestore.collection(_overall).doc(postId);
      batch.set(overallRef, post.toMap());
    }

    await batch.commit();

    return postId;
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

    final userRef = _firestore.collection(_users).doc(uid);
    final followingStream = userRef.collection(_following).snapshots();
    final followersStream = userRef.collection(_followers).snapshots();

    late final StreamController<List<MomentPost>> controller;
    StreamSubscription<QuerySnapshot>? followingSub;
    StreamSubscription<QuerySnapshot>? followersSub;
    final Map<String, StreamSubscription<List<MomentPost>>> postSubs = {};
    final Map<String, List<MomentPost>> postsByAuthor = {};

    Set<String>? followingUids;
    Set<String>? followerUids;

    void emitCombined() {
      if (controller.isClosed) return;
      final merged = <MomentPost>[
        for (final list in postsByAuthor.values) ...list,
      ]..sort((a, b) {
          final aTime = a.uploadedTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.uploadedTime ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bTime.compareTo(aTime);
        });
      controller.add(merged.take(limit).toList());
    }

    void syncAuthorSubscriptions() {
      if (followingUids == null || followerUids == null) return;
      final allowedUids = <String>{...followingUids!, ...followerUids!}
        ..remove(uid);

      final removed =
          postSubs.keys.where((id) => !allowedUids.contains(id)).toList();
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
        postSubs[targetUid] = userMomentsStream(
          targetUid,
          includePrivate: true,
          limit: 20,
        ).listen(
          (posts) {
            postsByAuthor[targetUid] = posts;
            emitCombined();
          },
          onError: (_) {},
        );
      }
    }

    controller = StreamController<List<MomentPost>>(
      onListen: () {
        followingSub = followingStream.listen(
          (snap) {
            followingUids = snap.docs.map((d) => d.id).toSet();
            syncAuthorSubscriptions();
          },
          onError: controller.addError,
        );
        followersSub = followersStream.listen(
          (snap) {
            followerUids = snap.docs.map((d) => d.id).toSet();
            syncAuthorSubscriptions();
          },
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await followingSub?.cancel();
        await followersSub?.cancel();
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
  Stream<List<MomentPost>> userMomentsStream(
    String uid, {
    bool includePrivate = false,
    int limit = 50,
  }) {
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
  }) async {
    final WriteBatch batch = _firestore.batch();
    batch.delete(_firestore.collection(_overall).doc(postId));
    batch.delete(
      _firestore.collection(_users).doc(uid).collection(_moments).doc(postId),
    );
    await batch.commit();

    if (fileUrl != null && fileUrl.isNotEmpty) {
      final fileId = _storage.fileIdFromUrl(fileUrl);
      if (fileId != null) {
        try {
          await _storage.delete(fileId);
        } catch (_) {
          // Файл мог быть удалён ранее — метаданные уже синхронизированы.
        }
      }
    }
  }

  List<MomentPost> _mapSnapshot(
    QuerySnapshot snapshot, {
    String? fallbackUserId,
  }) {
    return snapshot.docs.map((doc) {
      final raw = doc.data();
      final map =
          raw is Map<String, dynamic> ? raw : const <String, dynamic>{};

      return MomentPost.fromMap(
        id: doc.id,
        map: map,
        fallbackUserId: fallbackUserId,
      );
    }).toList();
  }
}