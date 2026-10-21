import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/models/user/food_image.dart';
import 'package:gutgood/core/utils/logger_service.dart';

/// Registry for deduplicated food photos (audit §E).
///
/// Owns `user_profiles/{uid}/food_images/{sha256_16}`: registration and link
/// tracking (which chat/scan/meal/symptom docs reference a photo). All methods
/// are failure-tolerant (log-and-continue): the registry must never break a user turn.
abstract class FoodImageService {
  /// Creates the doc on first upload, refreshes URL/meta on re-upload.
  /// Never touches links/linkCount/createdAt on existing docs.
  Future<void> registerImage({required String hash, required String storagePath, required String downloadUrl, int? bytes});

  /// Adds/removes a link transactionally (self-heals a missing doc on add).
  Future<void> addLink({required String hash, required String kind, required String id});
  Future<void> removeLink({required String hash, required String kind, required String id});
}

class FoodImageServiceImpl implements FoodImageService {
  FoodImageServiceImpl({required FirebaseAuth auth, required FirebaseFirestore db}) : _auth = auth, _db = db;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  String? get _uid => _auth.currentUser?.uid;

  CollectionReference<Map<String, dynamic>>? get _col {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('user_profiles').doc(uid).collection('food_images');
  }

  String _derivedPath(String uid, String hash) => 'users/$uid/food_images/$hash.jpg';

  @override
  Future<void> registerImage({required String hash, required String storagePath, required String downloadUrl, int? bytes}) async {
    final col = _col;
    if (col == null || hash.isEmpty) return;
    try {
      final ref = col.doc(hash);
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) {
          tx.set(ref, {
            'hash': hash,
            'storagePath': storagePath,
            'downloadUrl': downloadUrl,
            'bytes': ?bytes,
            'links': const FoodImageLinks().toMap(),
            'linkCount': 0,
            'foods': const [],
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          tx.update(ref, {'storagePath': storagePath, 'downloadUrl': downloadUrl, 'bytes': ?bytes, 'updatedAt': FieldValue.serverTimestamp()});
        }
      });
    } catch (e) {
      AppLogger.firestore('FoodImageService: register failed', error: e);
    }
  }

  @override
  Future<void> addLink({required String hash, required String kind, required String id}) async {
    await _modifyLinks(hash, kind, id, add: true);
  }

  @override
  Future<void> removeLink({required String hash, required String kind, required String id}) async {
    await _modifyLinks(hash, kind, id, add: false);
  }

  Future<void> _modifyLinks(String hash, String kind, String id, {required bool add}) async {
    final col = _col;
    final uid = _uid;
    if (col == null || uid == null || hash.isEmpty || id.isEmpty) return;
    try {
      final ref = col.doc(hash);
      await _db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) {
          if (!add) return;
          // Self-heal: a link for an unregistered photo (e.g. the storage
          // layer's best-effort register failed) creates a minimal doc
          // rather than dropping the link. Registration metadata is best-effort.
          final links = const FoodImageLinks().addLink(kind, id);
          tx.set(ref, {
            'hash': hash,
            'storagePath': _derivedPath(uid, hash),
            'links': links.toMap(),
            'linkCount': links.total,
            'foods': const [],
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          return;
        }
        final current = FoodImageLinks.fromMap((snap.data()!['links']) as Map<String, dynamic>?);
        final next = add ? current.addLink(kind, id) : current.removeLink(kind, id);
        if (next == current) return; // idempotent: no count drift on re-link/miss
        tx.update(ref, {
          'links': next.toMap(),
          'linkCount': next.total,
          if (next.isEmpty) 'lastUnlinkedAt': FieldValue.serverTimestamp() else 'lastUnlinkedAt': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      AppLogger.firestore('FoodImageService: link update failed', error: e);
    }
  }
}
