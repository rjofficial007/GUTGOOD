import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/models/insights/gut_score_record.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';
import 'package:gutgood/core/utils/logger_service.dart';

abstract class GutScoreFirestoreService {
  Future<void> saveGutScore(GutScoreRecord record);
  Future<GutScoreRecord?> getLatestGutScore();
  Stream<GutScoreRecord?> watchLatestGutScore();
  Future<List<GutScoreRecord>> getWeeklyScores({int limit = 12});
}

class GutScoreFirestoreServiceImpl implements GutScoreFirestoreService {
  GutScoreFirestoreServiceImpl({required FirebaseAuth auth, required FirebaseFirestore db}) : _auth = auth, _db = db;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  String? get _uid => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>>? get _userDoc {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('user_profiles').doc(uid);
  }

  @override
  Future<void> saveGutScore(GutScoreRecord record) async {
    try {
      final userDoc = _userDoc;
      if (userDoc == null) return;
      if (record.uid != _uid) {
        throw StateError('Gut score belongs to a different user');
      }

      final docId = record.id.isNotEmpty ? record.id : 'score_${record.createdAt.millisecondsSinceEpoch}';
      final scoreRef = userDoc.collection('gut_scores').doc(docId);

      // Migrate existing weekly snapshots into one all-time daily-score
      // aggregate the first time this account saves under the new model.
      // Future saves replace only this week's contribution, so week/month
      // boundaries never reset the headline score.
      var migratedScoreTotal = 0;
      var migratedScoredDayCount = 0;
      final profileBeforeSave = await userDoc.get();
      final profileBeforeData = profileBeforeSave.data() ?? const <String, dynamic>{};
      final hasProfileAggregate =
          profileBeforeData['gutScoreAllTimeTotal'] is num &&
          profileBeforeData['gutScoreAllTimeScoredDayCount'] is num;
      if (!hasProfileAggregate) {
        final weeklySnapshots = await userDoc
            .collection('gut_scores')
            .where('type', isEqualTo: 'weekly')
            .get();
        for (final snapshot in weeklySnapshots.docs) {
          final weeklyRecord = GutScoreRecord.fromMap(
            snapshot.data(),
            docId: snapshot.id,
          );
          final weeklyScores = weeklyRecord.scoredScores;
          migratedScoreTotal += weeklyScores.fold<int>(
            0,
            (runningTotal, score) => runningTotal + score,
          );
          migratedScoredDayCount += weeklyScores.length;
        }
      }

      // Publish the record and its profile mirror together. An earlier
      // calculation finishing late must not replace a newer score.
      // ponytail: freshness uses device calculation timestamps; server-owned
      // input revisions are the upgrade path for clocks skewed across devices.
      final saved = await _db.runTransaction<bool>((transaction) async {
        final profile = await transaction.get(userDoc);
        final lastCalculation = DateTimeUtils.tryParse(profile.data()?['lastScoreCalculationAt']);
        if (lastCalculation != null && record.createdAt.isBefore(lastCalculation)) {
          return false;
        }
        final existingWeekSnapshot = await transaction.get(scoreRef);
        final profileData = profile.data() ?? const <String, dynamic>{};
        final storedTotal = profileData['gutScoreAllTimeTotal'];
        final storedCount = profileData['gutScoreAllTimeScoredDayCount'];
        final hasStoredAggregate = storedTotal is num && storedCount is num;
        var allTimeTotal = hasStoredAggregate
            ? storedTotal.toInt()
            : migratedScoreTotal;
        var allTimeDayCount = hasStoredAggregate
            ? storedCount.toInt()
            : migratedScoredDayCount;

        if (existingWeekSnapshot.exists) {
          final existingWeek = GutScoreRecord.fromMap(
            existingWeekSnapshot.data() ?? const <String, dynamic>{},
            docId: existingWeekSnapshot.id,
          );
          final existingScores = existingWeek.scoredScores;
          allTimeTotal -= existingScores.fold<int>(
            0,
            (runningTotal, score) => runningTotal + score,
          );
          allTimeDayCount -= existingScores.length;
        }

        final currentWeekScores = record.scoredScores;
        allTimeTotal += currentWeekScores.fold<int>(
          0,
          (runningTotal, score) => runningTotal + score,
        );
        allTimeDayCount += currentWeekScores.length;
        allTimeTotal = allTimeTotal < 0 ? 0 : allTimeTotal;
        allTimeDayCount = allTimeDayCount < 0 ? 0 : allTimeDayCount;
        final recordWithAllTime = record.withAllTimeAggregate(
          scoreTotal: allTimeTotal,
          scoredDayCount: allTimeDayCount,
        );
        transaction
          ..set(scoreRef, recordWithAllTime.toMap())
          ..set(userDoc, {
            'gutScore': recordWithAllTime.allTimeScore,
            'hasGutScore': recordWithAllTime.hasAllTimeScore,
            'gutScoreAllTimeTotal': allTimeTotal,
            'gutScoreAllTimeScoredDayCount': allTimeDayCount,
            'lastScoreCalculationAt': DateTimeUtils.toTimestamp(record.createdAt),
            'lastScoreUpdate': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        return true;
      });

      if (saved) {
        AppLogger.firestore(
          'Saved GutGood score record with its all-time aggregate for gut_scores/$docId',
        );
      } else {
        AppLogger.firestore(
          'Ignored stale GutGood score record for gut_scores/$docId',
        );
      }
    } catch (e) {
      AppLogger.firestore('Error saving gut score record', error: e);
      rethrow;
    }
  }

  @override
  Future<GutScoreRecord?> getLatestGutScore() async {
    try {
      final userDoc = _userDoc;
      if (userDoc == null) return null;

      final snap = await userDoc.collection('gut_scores').orderBy('createdAt', descending: true).limit(1).get();

      if (snap.docs.isEmpty) return null;
      final doc = snap.docs.first;
      return GutScoreRecord.fromMap(doc.data(), docId: doc.id);
    } catch (e) {
      AppLogger.firestore('Error getting latest gut score', error: e);
      return null;
    }
  }

  @override
  Stream<GutScoreRecord?> watchLatestGutScore() {
    final userDoc = _userDoc;
    if (userDoc == null) return Stream.value(null);

    return userDoc.collection('gut_scores').orderBy('createdAt', descending: true).limit(1).snapshots().map((snap) {
      if (snap.docs.isEmpty) return null;
      final doc = snap.docs.first;
      return GutScoreRecord.fromMap(doc.data(), docId: doc.id);
    });
  }

  @override
  Future<List<GutScoreRecord>> getWeeklyScores({int limit = 12}) async {
    try {
      final userDoc = _userDoc;
      if (userDoc == null) return [];

      final snap = await userDoc.collection('gut_scores').where('type', isEqualTo: 'weekly').orderBy('createdAt', descending: true).limit(limit).get();

      return snap.docs.map((doc) => GutScoreRecord.fromMap(doc.data(), docId: doc.id)).toList();
    } catch (e) {
      AppLogger.firestore('Error getting weekly scores', error: e);
      return [];
    }
  }
}
