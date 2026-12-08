import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_moment/src/core/service/appwrite_storage_service.dart';
import 'package:share_moment/src/features/moment/model/moment_comment.dart';
import 'package:share_moment/src/features/moment/model/moment_post.dart';

class MomentFeedCursor {
  const MomentFeedCursor(this.document);

  final QueryDocumentSnapshot<Map<String, dynamic>> document;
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

  /// Публикует пост сразу в оба места (`overall` + `users/{uid}/moments`)
  /// с ОДНИМ postId. Возвращает id созданного документа.
  Future<String> createMomentPost({
    required String uid,
    required String authorName,
    required String fileUrl,
    required String description,
  });

  /// Лента в стиле Reels: все посты из `overall` (свежие сверху).
  Stream<List<MomentPost>> reelsFeedStream({int limit});

  /// Загружает одну страницу постов с курсором для следующей страницы.
  Future<MomentFeedPage> reelsFeedPage({MomentFeedCursor? cursor, int limit});

  /// Личные моменты пользователя из `users/{uid}/moments` (свежие сверху).
  Stream<List<MomentPost>> userMomentsStream(String uid, {int limit});

  /// Удаляет пост с одним и тем же id из `overall` и `users/{uid}/moments`,
  /// а также сам файл из Appwrite (если передан [fileUrl]).
  Future<void> deleteMomentPost({
    required String uid,
    required String postId,
    String? fileUrl,
  });

  /// Реальное время: лайкнул ли текущий пользователь пост
  /// (`overall/{postId}/likes/{uid}`).
  Stream<bool> isPostLiked({required String postId, required String uid});

  /// Счётчик лайков поста в реальном времени.
  Stream<int> likesCountStream(String postId);

  /// Переключает лайк транзакционно, изменяя `likesCount` только при смене
  /// состояния документа `overall/{postId}/likes/{uid}`.
  Future<void> toggleLike({required String postId, required String uid});

  /// Устанавливает лайк в заданное состояние; повторные вызовы безопасны.
  Future<void> setPostLiked({
    required String postId,
    required String uid,
    required bool liked,
  });

  /// Список комментариев поста в реальном времени (старые сверху).
  Stream<List<MomentComment>> commentsStream(String postId, {int limit});

  /// Добавляет комментарий от лица [uid] и увеличивает `commentsCount`.
  ///
  /// Отправка разрешена, если заполнено хотя бы одно из полей: [text], [gifUrl]
  /// или [imageUrl]. Для ответа в ветке передаётся [parentId].
  ///
  /// Возвращает созданный комментарий (с реальным id документа) — это позволяет
  /// показать его в интерфейсе сразу, не дожидаясь ответа потока Firestore.
  Future<MomentComment> addComment({
    required String postId,
    required String uid,
    required String text,
    String? parentId,
    String? gifUrl,
    String? imageUrl,
  });

  /// Удаляет комментарий вместе со всей веткой ответов. Разрешено только его
  /// автору ([uid]) и уменьшает `commentsCount` на число удалённых документов.
  Future<void> deleteComment({
    required String postId,
    required String commentId,
    required String uid,
  });

  /// Увеличивает `sharesCount` после успешного системного шаринга.
  Future<void> registerShare(String postId);
}

class MomentRepositoryImpl implements MomentRepository {
  MomentRepositoryImpl({
    FirebaseFirestore? firestore,
    AppwriteStorageService? storageService,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _storage = storageService ?? AppwriteStorageService();

  static const String _overall = 'overall';
  static const String _users = 'users';
  static const String _moments = 'moments';
  static const String _likes = 'likes';
  static const String _comments = 'comments';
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
  }) async {
    final DocumentReference<Map<String, dynamic>> overallRef = _firestore
        .collection(_overall)
        .doc();
    final String postId = overallRef.id;

    final momentRef = _firestore
        .collection(_users)
        .doc(uid)
        .collection(_moments)
        .doc(postId);

    // Один и тот же postId (и одинаковый `uploaded_time`) в обеих коллекциях.
    final post = MomentPost(
      id: postId,
      fileUrl: fileUrl,
      description: description,
      userId: uid,
      authorName: authorName,
    );

    final WriteBatch batch = _firestore.batch();
    batch.set(overallRef, post.toMap());
    batch.set(momentRef, post.toUserMap());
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
        .map(_mapSnapshot);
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
  Stream<List<MomentPost>> userMomentsStream(String uid, {int limit = 50}) {
    return _firestore
        .collection(_users)
        .doc(uid)
        .collection(_moments)
        .orderBy(_timeField, descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final post = MomentPost.fromMap(id: doc.id, map: doc.data());
            return MomentPost(
              id: post.id,
              fileUrl: post.fileUrl,
              description: post.description,
              userId: uid,
              authorName: post.authorName,
              uploadedTime: post.uploadedTime,
              likesCount: post.likesCount,
              commentsCount: post.commentsCount,
              sharesCount: post.sharesCount,
            );
          }).toList(),
        );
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

  @override
  Stream<bool> isPostLiked({required String postId, required String uid}) {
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

    await _firestore.runTransaction((transaction) async {
      final likeSnapshot = await transaction.get(likeRef);
      final postSnapshot = await transaction.get(postRef);
      if (!postSnapshot.exists) {
        throw StateError('Публикация больше недоступна.');
      }

      final isLiked = likeSnapshot.exists;
      final nextLiked = desiredState ?? !isLiked;
      if (isLiked == nextLiked) return;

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
    });
  }

  @override
  Stream<List<MomentComment>> commentsStream(String postId, {int limit = 100}) {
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

    // Локальная копия с реальным id — чтобы показать комментарий мгновенно.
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

    // Собираем всё поддерево ответов, чтобы не оставлять «осиротевшие» ветки.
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
    await _firestore.collection(_overall).doc(postId).update({
      'sharesCount': FieldValue.increment(1),
    });
  }

  /// Имя и аватар автора из его документа `users/{uid}` (для комментария).
  Future<({String name, String photo})> _commentAuthor(String uid) async {
    final doc = await _firestore.collection(_users).doc(uid).get();
    final data = doc.data() ?? const <String, dynamic>{};
    final name = (data['displayName'] as String?)?.trim() ?? '';
    final photo = (data['photoUrl'] as String?)?.trim() ?? '';
    return (name: name.isEmpty ? 'Setlog User' : name, photo: photo);
  }

  List<MomentPost> _mapSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs
        .map((doc) => MomentPost.fromMap(id: doc.id, map: doc.data()))
        .toList();
  }
}
