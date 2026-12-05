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

  /// Личные моменты пользователя из `users/{uid}/moments` (свежие сверху).
  Stream<List<MomentPost>> userMomentsStream(String uid, {int limit});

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
    final DocumentReference<Map<String, dynamic>> overallRef =
        _firestore.collection(_overall).doc();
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
  Stream<List<MomentPost>> userMomentsStream(String uid, {int limit = 50}) {
    return _firestore
        .collection(_users)
        .doc(uid)
        .collection(_moments)
        .orderBy(_timeField, descending: true)
        .limit(limit)
        .snapshots()
        .map(_mapSnapshot);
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

  List<MomentPost> _mapSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    return snapshot.docs
        .map((doc) => MomentPost.fromMap(id: doc.id, map: doc.data()))
        .toList();
  }
}
