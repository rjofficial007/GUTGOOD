import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/models/insights/food_swap.dart';
import 'package:gutgood/core/utils/logger_service.dart';

abstract class SwapRecommendationFirestoreService {
  Future<List<SwapAlternative>?> getCachedSwaps({
    required String sourceFoodName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
  });

  Future<void> saveSwaps({
    required String sourceFoodName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
    required List<SwapAlternative> alternatives,
  });

  Future<SwapDetailEnrichment?> getCachedSwapDetails({
    required String sourceFoodName,
    required String alternativeName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
  });

  Future<bool> saveSwapDetails({
    required String sourceFoodName,
    required String alternativeName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
    required SwapDetailEnrichment details,
  });
}

class SwapRecommendationFirestoreServiceImpl
    implements SwapRecommendationFirestoreService {
  SwapRecommendationFirestoreServiceImpl({
    required FirebaseAuth auth,
    required FirebaseFirestore db,
  }) : _auth = auth,
       _db = db;

  static const int _maxDetailEnrichmentsPerSource = 20;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>>? get _collection {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      return null;
    }
    return _db
        .collection('user_profiles')
        .doc(uid)
        .collection('swap_recommendations');
  }

  String _sourceKey(String sourceFoodName) => sha256
      .convert(utf8.encode(_normalize(sourceFoodName)))
      .toString()
      .substring(0, 32);

  String _contextHash(Map<String, Object?> requestContext, int promptVersion) =>
      sha256
          .convert(
            utf8.encode(
              '$promptVersion|${jsonEncode(_canonicalize(requestContext))}',
            ),
          )
          .toString();

  String _detailKey(
    String sourceFoodName,
    String alternativeName,
    Map<String, Object?> requestContext,
    int promptVersion,
  ) {
    final contextHash = _contextHash(requestContext, promptVersion);
    final hash = sha256
        .convert(
          utf8.encode(
            '${_normalize(sourceFoodName)}|${_normalize(alternativeName)}|$contextHash',
          ),
        )
        .toString()
        .substring(0, 32);
    // Use a safe nested-map key for this alternative's detail entry on the
    // source-food swap document.
    return 'detail_$hash';
  }

  Map<String, dynamic> _boundedDetailEnrichments(
    Object? rawEnrichments, {
    String? key,
    Map<String, dynamic>? record,
  }) {
    final enrichments = rawEnrichments is Map
        ? Map<String, dynamic>.from(rawEnrichments)
        : <String, dynamic>{};
    if (key != null && record != null) enrichments[key] = record;
    if (enrichments.length <= _maxDetailEnrichmentsPerSource) {
      return enrichments;
    }

    int timestampOf(MapEntry<String, dynamic> entry) {
      final value = entry.value;
      if (value is Map && value['cachedAtMillis'] is num) {
        return (value['cachedAtMillis'] as num).toInt();
      }
      return 0;
    }

    final oldestFirst = enrichments.entries.toList()
      ..sort((a, b) => timestampOf(a).compareTo(timestampOf(b)));
    while (oldestFirst.length > _maxDetailEnrichmentsPerSource) {
      enrichments.remove(oldestFirst.removeAt(0).key);
    }
    return enrichments;
  }

  @override
  Future<SwapDetailEnrichment?> getCachedSwapDetails({
    required String sourceFoodName,
    required String alternativeName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
  }) async {
    final collection = _collection;
    if (collection == null || _normalize(alternativeName).isEmpty) return null;
    try {
      final snapshot = await collection
          .doc(_sourceKey(sourceFoodName))
          .get();
      final data = snapshot.data();
      final detailsByAlternative = data?['detailEnrichments'];
      final detailKey = _detailKey(
        sourceFoodName,
        alternativeName,
        requestContext,
        promptVersion,
      );
      final cachedRecord = detailsByAlternative is Map
          ? detailsByAlternative[detailKey]
          : null;
      final record = cachedRecord is Map
          ? Map<String, dynamic>.from(cachedRecord)
          : null;
      if (!snapshot.exists ||
          record == null ||
          record['promptVersion'] != promptVersion ||
          record['contextHash'] !=
              _contextHash(requestContext, promptVersion) ||
          record['details'] is! Map) {
        return null;
      }
      final details = SwapDetailEnrichment.fromMap(
        Map<String, dynamic>.from(record['details'] as Map),
      );
      return details.hasIngredients && details.hasGutGoodTip ? details : null;
    } catch (error) {
      AppLogger.firestore('Swap detail cache read failed', error: error);
      return null;
    }
  }

  @override
  Future<bool> saveSwapDetails({
    required String sourceFoodName,
    required String alternativeName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
    required SwapDetailEnrichment details,
  }) async {
    final collection = _collection;
    if (collection == null ||
        _normalize(alternativeName).isEmpty ||
        !details.hasIngredients ||
        !details.hasBenefits ||
        !details.hasGutGoodTip) {
      return false;
    }
    try {
      final sourceDocument = collection.doc(_sourceKey(sourceFoodName));
      final detailKey = _detailKey(
        sourceFoodName,
        alternativeName,
        requestContext,
        promptVersion,
      );
      final detailRecord = {
        'contextHash': _contextHash(requestContext, promptVersion),
        'promptVersion': promptVersion,
        'cachedAtMillis': DateTime.now().millisecondsSinceEpoch,
        'details': details.toMap(),
      };
      final contextHash = _contextHash(requestContext, promptVersion);
      await _db.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(sourceDocument);
        final existing = snapshot.data() ?? <String, dynamic>{};
        final rawEnrichments = existing['detailEnrichments'];
        final enrichments = _boundedDetailEnrichments(
          rawEnrichments,
          key: detailKey,
          record: detailRecord,
        );

        final existingSourceName = existing['sourceFoodName'];
        final existingContextHash = existing['contextHash'];
        final existingPromptVersion = existing['promptVersion'];
        transaction.set(sourceDocument, {
          ...existing,
          'sourceFoodName': existingSourceName is String &&
                  existingSourceName.trim().isNotEmpty
              ? existingSourceName
              : sourceFoodName.trim(),
          'contextHash': existingContextHash is String
              ? existingContextHash
              : contextHash,
          'promptVersion': existingPromptVersion is num
              ? existingPromptVersion
              : promptVersion,
          'alternatives': existing['alternatives'] is List
              ? existing['alternatives']
              : <Map<String, dynamic>>[],
          'detailEnrichments': enrichments,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
      return true;
    } catch (error) {
      AppLogger.firestore('Swap detail cache write failed', error: error);
      return false;
    }
  }

  @override
  Future<List<SwapAlternative>?> getCachedSwaps({
    required String sourceFoodName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
  }) async {
    final source = _normalize(sourceFoodName);
    final collection = _collection;
    if (collection == null || source.isEmpty) {
      return null;
    }
    try {
      final snapshot = await collection.doc(_sourceKey(source)).get();
      final data = snapshot.data();
      if (!snapshot.exists ||
          data == null ||
          data['contextHash'] != _contextHash(requestContext, promptVersion)) {
        return null;
      }
      final rawAlternatives = data['alternatives'];
      if (rawAlternatives is! List) {
        return null;
      }

      final seen = <String>{};
      final alternatives = <SwapAlternative>[];
      for (final raw in rawAlternatives.whereType<Map>()) {
        final alternative = SwapAlternative.fromMap(
          Map<String, dynamic>.from(raw),
        );
        final name = _normalize(alternative.name);
        if (name.isEmpty ||
            name == source ||
            alternative.reason?.trim().isNotEmpty != true ||
            !seen.add(name)) {
          continue;
        }
        alternatives.add(alternative);
        if (alternatives.length == 4) {
          break;
        }
      }
      return alternatives.isEmpty ? null : alternatives;
    } catch (error) {
      AppLogger.firestore(
        'Swap recommendation cache read failed',
        error: error,
      );
      return null;
    }
  }

  @override
  Future<void> saveSwaps({
    required String sourceFoodName,
    required Map<String, Object?> requestContext,
    required int promptVersion,
    required List<SwapAlternative> alternatives,
  }) async {
    final source = sourceFoodName.trim();
    final collection = _collection;
    if (collection == null ||
        _normalize(source).isEmpty ||
        alternatives.isEmpty) {
      return;
    }
    try {
      final sourceDocument = collection.doc(_sourceKey(source));
      final saved = await _db.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(sourceDocument);
        final existing = snapshot.data() ?? <String, dynamic>{};
        final existingDetails = existing['detailEnrichments'];
        if (existingDetails != null && existingDetails is! Map) {
          return false;
        }
        final enrichments = _boundedDetailEnrichments(existingDetails);

        transaction.set(sourceDocument, {
          ...existing,
          'sourceFoodName': source,
          'contextHash': _contextHash(requestContext, promptVersion),
          'promptVersion': promptVersion,
          'alternatives': alternatives
              .take(4)
              .map((alternative) => alternative.toCardMap())
              .toList(),
          if (enrichments.isNotEmpty) 'detailEnrichments': enrichments,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      });
      if (!saved) {
        AppLogger.firestore(
          'Swap detail cache had an unexpected format; preserving it by skipping swap-cache replacement.',
        );
      }
    } catch (error) {
      // Recommendations stay usable if this optional cache write fails.
      AppLogger.firestore(
        'Swap recommendation cache write failed',
        error: error,
      );
    }
  }

  Object? _canonicalize(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {for (final key in keys) key: _canonicalize(value[key])};
    }
    if (value is Iterable) {
      return value.map(_canonicalize).toList();
    }
    return value;
  }

  String _normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
