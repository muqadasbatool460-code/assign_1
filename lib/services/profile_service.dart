import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_profile.dart';

abstract class ProfileRepository {
  Future<UserProfile> loadProfile();
  Future<void> saveProfile(UserProfile profile);
}

/// Bound to one authenticated account; never accepts an arbitrary target UID
/// from the form. Server reads and transactions require connectivity.
class ProfileService implements ProfileRepository {
  ProfileService({required String userId, FirebaseAuth? auth,
    FirebaseFirestore? firestore})
      : _uid = userId, _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final String _uid;
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  User _checkSession() {
    final user = _auth.currentUser;
    if (user == null || user.uid != _uid) {
      throw StateError('Your session has changed. Sign in again.');
    }
    return user;
  }

  DocumentReference<Map<String, dynamic>> get _user =>
      _firestore.collection('users').doc(_uid);

  @override
  Future<UserProfile> loadProfile() async {
    _checkSession();
    final doc = await _user.get(const GetOptions(source: Source.server));
    _checkSession();
    return UserProfile.fromMap(doc.data() ?? <String, dynamic>{});
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    _checkSession();
    if (!profile.isValid) throw const FormatException('Invalid profile.');
    // Recover a missing signup document without replacing existing metadata.
    // Transactions retry if another client creates the document concurrently.
    await _firestore.runTransaction<void>((transaction) async {
      _checkSession();
      final existing = await transaction.get(_user);
      final user = _checkSession();
      final data = profile.toMap();
      if (!existing.exists) {
        data['email'] = user.email;
        data['createdAt'] = FieldValue.serverTimestamp();
        transaction.set(_user, data);
      } else {
        // Update the exact top-level map, not a recursive merge. Replacing a
        // device pin with a manual pin must remove obsolete accuracyMeters.
        // Legacy/invalid/stale pins are explicitly removed only on Save.
        if (profile.deliveryLocation == null &&
            existing.data()?.containsKey('deliveryLocation') == true) {
          data['deliveryLocation'] = FieldValue.delete();
        }
        transaction.update(_user, data);
      }
    });
    _checkSession();
  }
}
