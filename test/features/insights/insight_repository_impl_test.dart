import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/insights/gut_experiment.dart';
import 'package:gutgood/features/insights/data/repositories/insight_repository_impl.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/insight_firestore_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _HistoryFirestoreService extends Mock implements HistoryFirestoreService {}

class _InsightFirestoreService extends Mock implements InsightFirestoreService {}

void main() {
  test('does not return another user\'s locally cached experiment', () async {
    final oldExperiment = GutExperiment(
      id: 'user-a-experiment',
      actionId: 'action',
      title: 'Old account experiment',
      hypothesis: 'Old account hypothesis',
      startDate: DateTime(2026, 10, 1),
      endDate: DateTime(2026, 10, 8),
    );
    SharedPreferences.setMockInitialValues({'active_gut_experiment_cache_user-a': jsonEncode(oldExperiment.toMap())});
    final prefs = await SharedPreferences.getInstance();
    final firestore = _InsightFirestoreService();
    when(() => firestore.activeUserId).thenReturn('user-b');
    when(firestore.getActiveExperiment).thenAnswer((_) async => null);

    final repository = InsightRepositoryImpl(
      historyFirestoreService: _HistoryFirestoreService(),
      insightFirestoreService: firestore,
      prefs: prefs,
    );

    expect(await repository.getActiveExperiment(), isNull);
  });
}
