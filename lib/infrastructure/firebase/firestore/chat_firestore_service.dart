import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/models/chat/chat_message.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';
import 'package:gutgood/core/utils/logger_service.dart';

abstract class ChatFirestoreService {
  Future<String?> saveMessage(ChatMessage message);
  Stream<List<ChatMessage>> getMessagesStream({int limit = 50});
  Future<List<ChatMessage>> getMessages({int? limit, DateTime? since});
  Future<List<ChatMessage>> getMessagesMentioningFoods(
    List<String> foodNames, {
    int limit = 100,
  });
  Future<ChatMessage?> getMessageById(String localId);
  Future<List<ChatMessage>> getOlderMessages({
    required int limit,
    required DateTime before,
    required String beforeId,
  });
  Future<void> updateMessageFeedback(String messageId, String feedback);

  /// Direct URL patch for restart-recovered uploads whose message isn't in
  /// memory. Doc id == localId, so no query is needed.
  Future<void> patchMessageImageUrls({required String localId, required List<String> imageUrls});

  /// Registry-hash twin of [patchMessageImageUrls] — same parallel array
  /// the message model persists, so unlink-on-delete needs no URL parsing.
  Future<void> patchMessageImageHashes({required String localId, required List<String> imageHashes});

  Future<void> deleteMessage(String messageId);
}

class ChatFirestoreServiceImpl implements ChatFirestoreService {
  ChatFirestoreServiceImpl({required FirebaseAuth auth, required FirebaseFirestore db}) : _auth = auth, _db = db;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  String? get _uid => _auth.currentUser?.uid;
  DocumentReference? get _userDoc {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('user_profiles').doc(uid);
  }

  @override
  Future<String?> saveMessage(ChatMessage message) async {
    try {
      final doc = _userDoc;
      if (doc == null) return null;

      // 🟢 IDEMPOTENCY: Use localId as the Firestore document ID.
      // This ensures that if a message is retried (e.g. after a network
      // timeout where the server actually saved it), we don't create a
      // duplicate document.
      final docRef = doc.collection('chat_history').doc(message.localId);

      final cloudSafeData = message.toMap()..remove('id');
      final data = {...cloudSafeData, 'firestoreId': docRef.id, 'source': message.source ?? 'chat'};

      // Use set with merge: true to allow partial updates (e.g. feedback)
      // while preserving the original document if it already exists.
      await docRef.set(data, SetOptions(merge: true));
      return docRef.id;
    } catch (e) {
      AppLogger.firestore('Error saving message', error: e);
      return null;
    }
  }

  @override
  Stream<List<ChatMessage>> getMessagesStream({int limit = 50}) {
    final doc = _userDoc;
    if (doc == null) return const Stream.empty();
    return doc
        .collection('chat_history')
        .orderBy('createdAt', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .limit(limit)
        .snapshots()
        .handleError((e) {
          AppLogger.firestore('Chat stream error', error: e);
          throw e;
        })
        .map((snapshot) => snapshot.docs.map((doc) => ChatMessage.fromMap({...doc.data(), 'firestoreId': doc.id})).toList());
  }

  @override
  Future<List<ChatMessage>> getMessages({int? limit, DateTime? since}) async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      var query = doc.collection('chat_history').orderBy('createdAt', descending: true);

      if (since != null) {
        query = query.where('createdAt', isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since));
      }

      if (limit != null) {
        query = query.limit(limit);
      }

      final snapshot = await query.get();
      return snapshot.docs.map((doc) => ChatMessage.fromMap({...doc.data(), 'firestoreId': doc.id})).toList();
    } catch (e) {
      AppLogger.firestore('Error getting messages', error: e);
      return [];
    }
  }

  @override
  Future<List<ChatMessage>> getMessagesMentioningFoods(
    List<String> foodNames, {
    int limit = 100,
  }) async {
    final names = foodNames.map((name) => name.trim()).where((name) => name.isNotEmpty).toSet().take(30).toList();
    if (names.isEmpty || limit <= 0) return const [];

    try {
      final doc = _userDoc;
      if (doc == null) return const [];
      final snapshot = await doc
          .collection('chat_history')
          .where('foodMentions', arrayContainsAny: names)
          .limit(limit)
          .get();
      return snapshot.docs.map((message) => ChatMessage.fromMap({...message.data(), 'firestoreId': message.id})).toList();
    } catch (error) {
      AppLogger.firestore('Error finding chat messages by food mention', error: error);
      return const [];
    }
  }

  @override
  Future<ChatMessage?> getMessageById(String localId) async {
    final normalizedId = localId.trim();
    if (normalizedId.isEmpty) return null;

    try {
      final doc = _userDoc;
      if (doc == null) return null;
      final snapshot = await doc.collection('chat_history').doc(normalizedId).get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null) return null;
      return ChatMessage.fromMap({...data, 'firestoreId': snapshot.id});
    } catch (e) {
      AppLogger.firestore('Error getting chat message by ID', error: e);
      return null;
    }
  }

  @override
  Future<List<ChatMessage>> getOlderMessages({
    required int limit,
    required DateTime before,
    required String beforeId,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) throw StateError('No authenticated user for chat pagination');

      final query = doc
          .collection('chat_history')
          .orderBy('createdAt', descending: true)
          .orderBy(FieldPath.documentId, descending: true)
          .startAfter([DateTimeUtils.toTimestamp(before), beforeId])
          .limit(limit);

      final snapshot = await query.get();
      return snapshot.docs.map((doc) => ChatMessage.fromMap({...doc.data(), 'firestoreId': doc.id})).toList();
    } catch (e) {
      AppLogger.firestore('Error getting older messages', error: e);
      rethrow;
    }
  }

  @override
  Future<void> deleteMessage(String messageId) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      await doc.collection('chat_history').doc(messageId).delete();
    } catch (e) {
      AppLogger.firestore('Error deleting message', error: e);
    }
  }

  @override
  Future<void> updateMessageFeedback(String messageId, String feedback) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      await doc.collection('chat_history').doc(messageId).update({'feedback': feedback});
    } catch (e) {
      AppLogger.firestore('Error updating message feedback', error: e);
    }
  }

  @override
  Future<void> patchMessageImageUrls({required String localId, required List<String> imageUrls}) async {
    try {
      final doc = _userDoc;
      if (doc == null || imageUrls.isEmpty) return;
      // update(), not set(merge): if the message was deleted while the
      // upload was pending, this throws instead of resurrecting a stub.
      await doc.collection('chat_history').doc(localId).update({'imageUrls': imageUrls, 'imageUrl': imageUrls.first});
    } catch (e) {
      AppLogger.firestore('Error patching message image URLs', error: e);
    }
  }

  @override
  Future<void> patchMessageImageHashes({required String localId, required List<String> imageHashes}) async {
    try {
      final doc = _userDoc;
      if (doc == null || imageHashes.isEmpty) return;
      await doc.collection('chat_history').doc(localId).update({'imageHashes': imageHashes});
    } catch (e) {
      AppLogger.firestore('Error patching message image hashes', error: e);
    }
  }
}
