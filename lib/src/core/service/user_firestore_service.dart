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

  static const int _suggestionPoolSize = 120;
  static const String _uidAlphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  Future<List<UserModel>> randomSuggestedUsers({
    required Set<String> excludeUids,
    int limit = 3,
  }) async {
    try {
      final pool = await (_suggestionPoolFuture ??= _loadSuggestionPool());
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
}
