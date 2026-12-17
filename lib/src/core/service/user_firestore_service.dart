import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';

class UserFirestoreService {
  UserFirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  final Random _random = Random.secure();

  Future<List<UserModel>>? _suggestionPoolFuture;
  DateTime? _suggestionPoolLoadedAt;

  Future<List<UserModel>>? _directoryPoolFuture;
  DateTime? _directoryPoolLoadedAt;

  static const Duration _cacheTtl = Duration(minutes: 5);
  static const int _suggestionPoolSize = 120;
  static const int _directoryPoolSize = 300;
  static const String _uidAlphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  bool _isExpired(DateTime? loadedAt) {
    if (loadedAt == null) return true;
    return DateTime.now().difference(loadedAt) >= _cacheTtl;
  }

  /// Keshni majburiy tozalash (masalan, foydalanuvchi yangilanganda).
  void clearCache() {
    _suggestionPoolFuture = null;
    _suggestionPoolLoadedAt = null;
    _directoryPoolFuture = null;
    _directoryPoolLoadedAt = null;
  }

  Future<List<UserModel>> randomSuggestedUsers({
    required Set<String> excludeUids,
    int limit = 3,
  }) async {
    if (_suggestionPoolFuture == null || _isExpired(_suggestionPoolLoadedAt)) {
      _suggestionPoolLoadedAt = DateTime.now();
      _suggestionPoolFuture = _loadSuggestionPool();
    }

    try {
      final pool = await _suggestionPoolFuture!;
      final candidates =
          pool
              .where(
                (user) =>
                    user.uid.isNotEmpty && !excludeUids.contains(user.uid),
              )
              .toList()
            ..shuffle(_random);
      return candidates.take(limit).toList(growable: false);
    } catch (_) {
      _suggestionPoolFuture = null;
      _suggestionPoolLoadedAt = null;
      rethrow;
    }
  }

  Future<List<UserModel>> _loadSuggestionPool() async {
    final users = _firestore.collection('users');
    final pivot = List.generate(
      28,
      (_) => _uidAlphabet[_random.nextInt(_uidAlphabet.length)],
    ).join();
    final query = users
        .orderBy(FieldPath.documentId)
        .startAt([pivot])
        .limit(_suggestionPoolSize);
    final page = await query.get();
    final documents = [...page.docs];

    if (documents.length < _suggestionPoolSize) {
      final firstPage = await users
          .orderBy(FieldPath.documentId)
          .limit(_suggestionPoolSize - documents.length)
          .get();
      final existingIds = documents.map((doc) => doc.id).toSet();
      documents.addAll(
        firstPage.docs.where((doc) => !existingIds.contains(doc.id)),
      );
    }

    return documents
        .where((doc) {
          final settings = doc.data()['settings'];
          return settings is! Map || settings['privateAccount'] != true;
        })
        .map((doc) {
          final data = doc.data();
          return UserModel(
            uid: data['uid'] as String? ?? doc.id,
            displayName: data['displayName'] as String? ?? 'Setlog User',
            handle: data['handle'] as String? ?? '@setlog',
            email: '',
            photoUrl: data['photoUrl'] as String?,
            bio: data['bio'] as String? ?? 'Setlog Creator',
            followersCount: (data['followersCount'] as num?)?.toInt() ?? 0,
            momentsCount: (data['momentsCount'] as num?)?.toInt() ?? 0,
          );
        })
        .toList(growable: false);
  }

  /// Ищет пользователей по имени или нику (без учёта регистра).
  ///
  /// Firestore не поддерживает полнотекстовый поиск, поэтому подтягиваем
  /// ограниченный каталог и фильтруем его локально с коротким TTL-кэшем.
  Future<List<UserModel>> searchUsers(String query, {int limit = 25}) async {
    final raw = query.trim().toLowerCase();
    final term = raw.startsWith('@') ? raw.substring(1).trim() : raw;
    if (term.isEmpty) return const <UserModel>[];

    if (_directoryPoolFuture == null || _isExpired(_directoryPoolLoadedAt)) {
      _directoryPoolLoadedAt = DateTime.now();
      _directoryPoolFuture = _loadDirectoryPool();
    }

    final List<UserModel> pool;
    try {
      pool = await _directoryPoolFuture!;
    } catch (_) {
      _directoryPoolFuture = null;
      _directoryPoolLoadedAt = null;
      rethrow;
    }

    final scored = <({UserModel user, int score})>[];
    for (final user in pool) {
      if (user.uid.isEmpty) continue;
      final name = user.displayName.trim().toLowerCase();
      final handle = user.handle.trim().toLowerCase().replaceAll('@', '');
      final nameHit = name.contains(term);
      final handleHit = handle.contains(term);
      if (!nameHit && !handleHit) continue;
      final prefix = name.startsWith(term) || handle.startsWith(term);
      scored.add((user: user, score: prefix ? 0 : 1));
    }
    scored.sort((a, b) {
      if (a.score != b.score) return a.score.compareTo(b.score);
      return b.user.followersCount.compareTo(a.user.followersCount);
    });
    return scored
        .take(limit)
        .map((entry) => entry.user)
        .toList(growable: false);
  }

  Future<List<UserModel>> _loadDirectoryPool() async {
    final page = await _firestore
        .collection('users')
        .limit(_directoryPoolSize)
        .get();
    return page.docs
        .map((doc) {
          final data = doc.data();
          return UserModel(
            uid: data['uid'] as String? ?? doc.id,
            displayName: data['displayName'] as String? ?? 'Setlog User',
            handle: data['handle'] as String? ?? '@setlog',
            email: '',
            photoUrl: data['photoUrl'] as String?,
            bio: data['bio'] as String? ?? 'Setlog Creator',
            followersCount: (data['followersCount'] as num?)?.toInt() ?? 0,
            momentsCount: (data['momentsCount'] as num?)?.toInt() ?? 0,
          );
        })
        .toList(growable: false);
  }

  Future<void> ensureUserExists(User user) async {
    final docRef = _firestore.collection('users').doc(user.uid);
    final snapshot = await docRef.get();
    final providers = user.providerData
        .map((p) => p.providerId)
        .toSet()
        .toList();

    if (!snapshot.exists) {
      final newUser = UserModel(
        uid: user.uid,
        displayName: user.displayNameOrFallback,
        handle: user.handle,
        email: user.email ?? '',
        photoUrl: user.photoURL,
        providers: providers,
      );
      await docRef.set(newUser.toCreateMap());
      return;
    }

    final existing = snapshot.data() ?? const <String, dynamic>{};
    final updates = <String, dynamic>{
      'providers': providers,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if ((existing['email'] as String? ?? '').isEmpty && user.email != null) {
      updates['email'] = user.email;
    }
    if ((existing['photoUrl'] as String? ?? '').isEmpty &&
        user.photoURL != null) {
      updates['photoUrl'] = user.photoURL;
    }

    await docRef.update(updates);
  }

  Stream<UserModel?> watchUser(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    });
  }

  Future<void> updateProfile({
    required String uid,
    required String displayName,
    required String bio,
  }) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (displayName.trim().isNotEmpty) {
      updates['displayName'] = displayName.trim();
    }
    if (bio.trim().isNotEmpty) {
      updates['bio'] = bio.trim();
    }

    await _firestore.collection('users').doc(uid).update(updates);
  }

  /// Сохраняет публичный URL аватара пользователя в `users/{uid}`.
  Future<void> updatePhotoUrl({
    required String uid,
    required String photoUrl,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'photoUrl': photoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Сохраняет публичный URL обложки (баннера) профиля в `users/{uid}`.
  Future<void> updateBannerUrl({
    required String uid,
    required String bannerUrl,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'bannerUrl': bannerUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Сохраняет цвет обложки (`#RRGGBB`) в `users/{uid}` и сбрасывает фото
  /// обложки, чтобы выбранный цвет сразу стал виден в профиле и в виджете.
  Future<void> updateBannerColor({
    required String uid,
    required String bannerColor,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'bannerColor': bannerColor,
      'bannerUrl': null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Полностью сбрасывает обложку: и фото, и цвет. Виджет вернётся к
  /// фирменному цвету по умолчанию.
  Future<void> clearBanner({required String uid}) async {
    await _firestore.collection('users').doc(uid).update({
      'bannerUrl': null,
      'bannerColor': null,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Сохраняет трек-статус профиля (`music` — уже сериализованный трек или
  /// `null`, чтобы убрать музыку из статуса).
  Future<void> updateStatusMusic({
    required String uid,
    required Map<String, dynamic>? music,
  }) async {
    await _firestore.collection('users').doc(uid).update({
      'statusMusic': music,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
