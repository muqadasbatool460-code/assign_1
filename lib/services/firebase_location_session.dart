import 'package:firebase_auth/firebase_auth.dart';
import 'device_location_platform.dart';

/// Capture the original authenticated account for a single location route.
/// The native location service does not need to know an account's identity.
class FirebaseLocationSession implements LocationSession {
  FirebaseLocationSession._(this._auth, this._uid);

  factory FirebaseLocationSession.capture() {
    final auth = FirebaseAuth.instance;
    return FirebaseLocationSession._(auth, auth.currentUser?.uid);
  }

  final FirebaseAuth _auth;
  final String? _uid;

  @override
  bool get isCurrent => _uid != null && _auth.currentUser?.uid == _uid;

  @override
  Stream<bool> get changes =>
      _auth.authStateChanges().map((user) => _uid != null && user?.uid == _uid);
}
