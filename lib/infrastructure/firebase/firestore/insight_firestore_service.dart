import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/insights/ai_insight.dart';
import 'package:gutgood/core/models/insights/body_pattern.dart';
import 'package:gutgood/core/models/insights/insight_ai_interpretation.dart';
import 'package:gutgood/core/models/insights/pattern_detail_explanation.dart';
import 'package:gutgood/core/models/user/health_alert.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';
import 'package:gutgood/core/utils/insight_evidence_fingerprint.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/pattern_detail_evidence.dart';

abstract class InsightFirestoreService {
  String? get activeUserId;
  Future<String?> saveInsights(AIInsight insight, {bool useServerTimestamp = true});
  Future<bool> saveAiInterpretation({required String uid, required String insightId, required DateTime expectedPeriodTo, required InsightAiInterpretation interpretation});
  Future<bool> savePatternDetailExplanation({
    required String uid,
    required String insightId,
    required DateTime expectedPeriodTo,
    required BodyPattern pattern,
    required PatternDetailExplanation explanation,
  });
  Stream<AIInsight?> getLatestInsightsStream();
  Future<List<AIInsight>> getInsightsHistory();
  Future<void> savePatternData(List<BodyPattern> patterns);
  Future<List<BodyPattern>> getLatestPatterns();
  Stream<List<BodyPattern>> getPatternDataStream();
  Future<void> saveHealthAlert(HealthAlert alert);
  Future<void> markAlertsAsRead(List<String> alertIds);
  Stream<List<HealthAlert>> getHealthAlertsStream({int limit = 20});
}

class InsightFirestoreServiceImpl implements InsightFirestoreService {
  InsightFirestoreServiceImpl({required FirebaseAuth auth, required FirebaseFirestore db}) : _auth = auth, _db = db;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  String? get _uid => _auth.currentUser?.uid;
  @override
  String? get activeUserId => _uid;
  DocumentReference? get _userDoc {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('user_profiles').doc(uid);
  }

  @override
  Future<String?> saveInsights(AIInsight insight, {bool useServerTimestamp = true}) async {
    try {
      final doc = _userDoc;
      if (doc == null || (insight.uid != null && insight.uid != _uid)) {
        return null;
      }
      final collection = doc.collection('insights');
      final requestedId = insight.firestoreId?.trim();
      final docRef = requestedId != null && requestedId.isNotEmpty ? collection.doc(requestedId) : collection.doc();
      final data = {
        ...insight.toMap(),
        'detectedPatterns': insight.detectedPatterns.map((pattern) => pattern.toFirestoreMap()).toList(),
        'firestoreId': docRef.id,
        'updatedAt': useServerTimestamp ? FieldValue.serverTimestamp() : Timestamp.fromDate(insight.updatedAt),
      };
      if (insight.origin == AIInsight.originRuleBased) {
        final suppliedInterpretation = insight.aiInterpretation;
        if (suppliedInterpretation == null ||
            !suppliedInterpretation.wasGeneratedOn(DateTime.now()) ||
            suppliedInterpretation.promptVersion != AiVersions.insightInterpretationPromptVersion ||
            suppliedInterpretation.evidenceFingerprint != InsightEvidenceFingerprint.forInsight(insight)) {
          data.remove('aiInterpretation');
        }
        // Keep today's user-requested explanation when background insight
        // refreshes rewrite the stable latest-insight document.
        final existingSnapshot = await docRef.get();
        final existingInterpretation = existingSnapshot.data()?['aiInterpretation'];
        if (existingInterpretation is Map<String, dynamic>) {
          final savedInterpretation = InsightAiInterpretation.fromMap(existingInterpretation);
          if (savedInterpretation.wasGeneratedOn(DateTime.now()) &&
              savedInterpretation.promptVersion == AiVersions.insightInterpretationPromptVersion &&
              savedInterpretation.evidenceFingerprint == InsightEvidenceFingerprint.forInsight(insight) &&
              (suppliedInterpretation == null || savedInterpretation.personalizationFingerprint == suppliedInterpretation.personalizationFingerprint)) {
            data['aiInterpretation'] = savedInterpretation.toMap();
          }
        }
        final preservedExplanations = <String, dynamic>{};
        final existingExplanations = existingSnapshot.data()?['patternDetailExplanations'];
        if (existingExplanations is Map) {
          for (final entry in existingExplanations.entries) {
            final key = entry.key.toString();
            if (entry.value is Map) preservedExplanations[key] = entry.value;
          }
        }
        final incomingExplanations = data['patternDetailExplanations'];
        if (incomingExplanations is Map) {
          for (final entry in incomingExplanations.entries) {
            final key = entry.key.toString();
            if (entry.value is Map) preservedExplanations[key] = entry.value;
          }
        }
        if (preservedExplanations.isNotEmpty) {
          data['patternDetailExplanations'] = preservedExplanations;
        } else {
          data.remove('patternDetailExplanations');
        }
        final batch = _db.batch()
          ..set(docRef, data)
          ..set(doc.collection('pattern_data').doc('latest'), {
            'patterns': insight.detectedPatterns.map((pattern) => pattern.toFirestoreMap()).toList(),
            'periodTo': data['period'] is Map ? (data['period'] as Map)['to'] : null,
            'updatedAt': data['updatedAt'],
          });
        await batch.commit();
      } else {
        await docRef.set(data);
      }
      return docRef.id;
    } catch (e) {
      AppLogger.firestore('Error saving insights', error: e);
      rethrow;
    }
  }

  @override
  Future<bool> saveAiInterpretation({required String uid, required String insightId, required DateTime expectedPeriodTo, required InsightAiInterpretation interpretation}) async {
    final userDoc = _userDoc;
    if (userDoc == null || _uid != uid || insightId != 'rule_based_latest') {
      return false;
    }

    final insightDoc = userDoc.collection('insights').doc(insightId);
    try {
      return await _db.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(insightDoc);
        if (!snapshot.exists) return false;

        final data = snapshot.data();
        if (data == null || data['origin'] != AIInsight.originRuleBased) {
          return false;
        }
        final rawPeriod = data['period'];
        final savedPeriodTo = rawPeriod is Map<String, dynamic> ? DateTimeUtils.tryParse(rawPeriod['to']) : null;
        if (savedPeriodTo == null || !savedPeriodTo.isAtSameMomentAs(expectedPeriodTo)) {
          return false;
        }
        if (interpretation.evidenceFingerprint == null || interpretation.evidenceFingerprint != InsightEvidenceFingerprint.forInsight(AIInsight.fromMap(data))) {
          return false;
        }
        final existingInterpretation = data['aiInterpretation'];
        // Transactionally reject a second same-day save from another device.
        if (existingInterpretation is Map<String, dynamic>) {
          final saved = InsightAiInterpretation.fromMap(existingInterpretation);
          if (saved.wasGeneratedOn(DateTime.now()) &&
              saved.evidenceFingerprint == interpretation.evidenceFingerprint &&
              saved.personalizationFingerprint == interpretation.personalizationFingerprint &&
              saved.promptVersion == interpretation.promptVersion) {
            return false;
          }
        }

        // Merge only the optional AI prose: the deterministic snapshot and its
        // updatedAt ordering remain untouched.
        transaction.set(insightDoc, {'aiInterpretation': interpretation.toMap()}, SetOptions(merge: true));
        return true;
      });
    } catch (e) {
      AppLogger.firestore('Error saving AI Insight interpretation', error: e);
      return false;
    }
  }

  @override
  @override
  Future<bool> savePatternDetailExplanation({
    required String uid,
    required String insightId,
    required DateTime expectedPeriodTo,
    required BodyPattern pattern,
    required PatternDetailExplanation explanation,
  }) async {
    final userDoc = _userDoc;
    final isFoodPattern = explanation.patternKey == 'food_patterns' || pattern.type == 'food_patterns';
    final patternKey = isFoodPattern ? 'food_patterns' : PatternDetailEvidence.cacheKeyFor(pattern);

    if (userDoc == null) {
      AppLogger.insights('savePatternDetailExplanation failed: userDoc is null (_uid=$_uid)');
      return false;
    }
    if (_uid != uid) {
      AppLogger.insights('savePatternDetailExplanation failed: _uid ($_uid) != uid ($uid)');
      return false;
    }
    if (insightId != 'rule_based_latest') {
      AppLogger.insights('savePatternDetailExplanation failed: insightId ($insightId) != rule_based_latest');
      return false;
    }
    if (explanation.patternKey != patternKey) {
      AppLogger.insights('savePatternDetailExplanation failed: explanation.patternKey (${explanation.patternKey}) != patternKey ($patternKey)');
      return false;
    }
    if (!isFoodPattern && explanation.evidenceFingerprint != PatternDetailEvidence.fingerprintFor(pattern)) {
      AppLogger.insights('savePatternDetailExplanation failed: fingerprint mismatch (${explanation.evidenceFingerprint} != ${PatternDetailEvidence.fingerprintFor(pattern)})');
      return false;
    }

    final insightDoc = userDoc.collection('insights').doc(insightId);
    try {
      return await _db.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(insightDoc);
        if (!snapshot.exists) {
          AppLogger.insights('savePatternDetailExplanation transaction failed: insightDoc does not exist in Firestore (${insightDoc.path})');
          return false;
        }

        final data = snapshot.data();
        if (data == null) {
          AppLogger.insights('savePatternDetailExplanation transaction failed: snapshot data is null');
          return false;
        }
        if (data['origin'] != AIInsight.originRuleBased) {
          AppLogger.insights('savePatternDetailExplanation transaction failed: data[origin] (${data['origin']}) != ${AIInsight.originRuleBased}');
          return false;
        }
        final rawPeriod = data['period'];
        final savedPeriodTo = rawPeriod is Map<String, dynamic> ? DateTimeUtils.tryParse(rawPeriod['to']) : null;
        if (savedPeriodTo == null || savedPeriodTo.difference(expectedPeriodTo).inHours.abs() > 24) {
          AppLogger.insights('savePatternDetailExplanation transaction failed: savedPeriodTo ($savedPeriodTo) vs expected ($expectedPeriodTo)');
          return false;
        }

        if (!isFoodPattern) {
          final rawPatterns = data['detectedPatterns'];
          if (rawPatterns is! List) {
            AppLogger.insights('savePatternDetailExplanation transaction failed: rawPatterns is not List (${rawPatterns.runtimeType})');
            return false;
          }
        }

        final rawCache = data['patternDetailExplanations'];
        final cached = rawCache is Map ? rawCache[patternKey] : null;
        if (cached is Map) {
          final existing = PatternDetailExplanation.fromMap(Map<String, dynamic>.from(cached));
          if (existing.patternKey == patternKey &&
              existing.evidenceFingerprint == explanation.evidenceFingerprint &&
              existing.personalizationFingerprint == explanation.personalizationFingerprint &&
              existing.promptVersion == explanation.promptVersion) {
            return true;
          }
        }

        transaction.update(insightDoc, {'patternDetailExplanations.$patternKey': explanation.toMap()});
        AppLogger.insights('savePatternDetailExplanation SUCCESS: patternDetailExplanations.$patternKey updated in Firestore.');
        return true;
      });
    } catch (e, st) {
      AppLogger.firestore('Error saving AI pattern detail explanation', error: e, stackTrace: st);
      return false;
    }
  }

  @override
  Stream<AIInsight?> getLatestInsightsStream() {
    final doc = _userDoc;
    if (doc == null) return Stream.value(null);
    return doc
        .collection('insights')
        .orderBy('updatedAt', descending: true)
        .limit(1)
        .snapshots()
        .handleError((e) {
          if (e.toString().contains('permission-denied')) {
            AppLogger.firestore('Insights stream closed (permission-denied)');
          } else {
            throw e;
          }
        })
        .map((snapshot) {
          if (snapshot.docs.isEmpty) return null;
          return AIInsight.fromMap({...snapshot.docs.first.data(), 'id': snapshot.docs.first.id, 'uid': _uid});
        });
  }

  @override
  Future<List<AIInsight>> getInsightsHistory() async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];
      final snapshot = await doc.collection('insights').orderBy('updatedAt', descending: true).get();
      final results = snapshot.docs.map((doc) => AIInsight.fromMap({...doc.data(), 'id': doc.id, 'uid': _uid})).toList();
      // AppLogger.data('INSIGHTS_HISTORY_RAW', results.map((r) => r.toMap()).toList());
      return results;
    } catch (e) {
      AppLogger.firestore('Error getting insights history', error: e);
      rethrow;
    }
  }

  @override
  Future<void> savePatternData(List<BodyPattern> patterns) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      await doc.collection('pattern_data').doc('latest').set({'patterns': patterns.map((p) => p.toFirestoreMap()).toList(), 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      AppLogger.firestore('Error saving pattern data', error: e);
      rethrow;
    }
  }

  @override
  Future<List<BodyPattern>> getLatestPatterns() async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];
      final snapshot = await doc.collection('pattern_data').doc('latest').get();
      if (!snapshot.exists) return [];
      final data = snapshot.data();
      if (data == null || data['patterns'] == null) return [];
      return (data['patterns'] as List).map((p) => BodyPattern.fromMap(p as Map<String, dynamic>)).toList();
    } catch (e) {
      AppLogger.firestore('Error getting latest patterns', error: e);
      rethrow;
    }
  }

  @override
  Stream<List<BodyPattern>> getPatternDataStream() {
    final doc = _userDoc;
    if (doc == null) return Stream.value([]);
    return doc
        .collection('pattern_data')
        .doc('latest')
        .snapshots()
        .handleError((e) {
          if (e.toString().contains('permission-denied')) {
            AppLogger.firestore('Patterns stream closed (permission-denied)');
          } else {
            throw e;
          }
        })
        .map((doc) {
          if (!doc.exists) return [];
          final data = doc.data();
          if (data == null || data['patterns'] == null) return [];
          final patterns = (data['patterns'] as List).map((p) => BodyPattern.fromMap(p as Map<String, dynamic>)).toList();
          return patterns;
        });
  }

  @override
  Future<void> saveHealthAlert(HealthAlert alert) async {
    try {
      final doc = _userDoc;
      if (doc == null) {
        throw StateError('Cannot save a health alert without an authenticated Firebase user.');
      }
      await doc.collection('health_alerts').add(alert.toMap());
    } catch (e) {
      AppLogger.firestore('Error saving health alert', error: e);
      rethrow;
    }
  }

  @override
  Future<void> markAlertsAsRead(List<String> alertIds) async {
    try {
      final doc = _userDoc;
      if (doc == null || alertIds.isEmpty) return;

      final batch = _db.batch();
      final collection = doc.collection('health_alerts');

      for (final id in alertIds) {
        batch.update(collection.doc(id), {'isRead': true});
      }

      await batch.commit();
    } catch (e) {
      AppLogger.firestore('Error marking alerts as read', error: e);
    }
  }

  @override
  Stream<List<HealthAlert>> getHealthAlertsStream({int limit = 20}) {
    final doc = _userDoc;
    if (doc == null) return Stream.value([]);
    return doc
        .collection('health_alerts')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .handleError((e) {
          if (e.toString().contains('permission-denied')) {
            AppLogger.firestore('Alerts stream closed (permission-denied)');
          } else {
            throw e;
          }
        })
        .map((snapshot) => snapshot.docs.map((doc) => HealthAlert.fromMap(doc.data(), id: doc.id)).toList());
  }
}
