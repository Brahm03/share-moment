import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_moment/src/core/models/user_model.dart';
import 'package:share_moment/src/features/auth/presentation/extensions/auth_user_x.dart';

class UserFirestoreService {
  UserFirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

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