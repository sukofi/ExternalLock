import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

const bool kUseFirebase = true;

// DemoUser は Firebase の User と同じプロパティを持つラッパー
// screens 側のコードを変えずに済むよう型エイリアスとして使う
typedef DemoUser = User;

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

class AuthService {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Future<User?> signInWithGoogle() async {
    final provider = GoogleAuthProvider();
    provider.addScope('email');
    provider.addScope('profile');

    UserCredential result;
    if (kIsWeb) {
      // Web: ポップアップ方式
      result = await _auth.signInWithPopup(provider);
    } else {
      // モバイル: リダイレクト方式
      result = await _auth.signInWithProvider(provider);
    }

    await _upsertUserProfile(result.user!);
    return result.user;
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> _upsertUserProfile(User user) async {
    final ref = _firestore.collection('users').doc(user.uid);
    final doc = await ref.get();
    if (!doc.exists) {
      await ref.set({
        'email': user.email,
        'displayName': user.displayName,
        'photoUrl': user.photoURL,
        'createdAt': FieldValue.serverTimestamp(),
        'activeSessionId': null,
        'fcmToken': null,
      });
    } else {
      await ref.update({
        'email': user.email,
        'displayName': user.displayName,
        'photoUrl': user.photoURL,
      });
    }
  }
}
