import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/features/history/domain/repositories/history_repository.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:mocktail/mocktail.dart';

class MockHistoryRepository extends Mock implements HistoryRepository {}

class MockAppStateService extends Mock implements AppStateService {}

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

Stream<User?> _emptyAuthStateChanges(Invocation _) => const Stream<User?>.empty();

void main() {
  test('Score window includes a recent confirmed meal linked to an older scan', () async {
    final repository = MockHistoryRepository();
    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    final through = DateTime(2026, 11, 2, 12);
    final from = through.subtract(const Duration(days: 27));
    final sourceScan = ScanResult(
      productName: 'Oatmeal',
      brand: '',
      score: 82,
      impactType: ImpactType.positive,
      impact: '',
      scanId: 'older-scan',
      createdAt: through.subtract(const Duration(days: 60)),
    );
    final meal = MealLog(
      items: const ['Oatmeal'],
      scanId: 'older-scan',
      consumptionConfirmed: true,
      createdAt: through,
    );

    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer(_emptyAuthStateChanges);
    when(() => repository.getScanHistory(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getScanHistory(since: from, before: through.add(const Duration(microseconds: 1)), throwOnError: true)).thenAnswer((_) async => []);
    when(() => repository.getScanById('older-scan')).thenAnswer((_) async => sourceScan);
    when(() => repository.getLabelScans(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getMenuScans(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getRecentMealLogs(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getRecentMealLogs(since: from, before: through.add(const Duration(microseconds: 1)), throwOnError: true)).thenAnswer((_) async => [meal]);
    when(() => repository.getRecentSymptomLogs(limit: any(named: 'limit'), throwOnError: any(named: 'throwOnError'))).thenAnswer((_) async => []);

    final notifier = HistoryNotifier(repository: repository, appStateService: appState, auth: auth);
    final scans = await notifier.loadConfirmedFoodScansForPeriod(from: from, through: through);

    expect(scans, hasLength(1));
    expect(scans.single.scanId, 'older-scan');
    expect(scans.single.createdAt, meal.eventTime);
    expect(scans.single.consumed, isTrue);
    notifier.dispose();
  });

  test('Meals filter shows scan-linked meal logs without duplicating them in All', () async {
    final repository = MockHistoryRepository();
    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    final now = DateTime(2026, 10, 8, 12);
    final scan = ScanResult(
      productName: 'Chicken Bowl',
      brand: '',
      score: 80,
      impactType: ImpactType.positive,
      impact: '',
      scanId: 'scan-1',
      createdAt: now,
    );
    final meals = [
      MealLog(items: const ['Chicken Bowl'], scanId: 'scan-1', createdAt: now),
      MealLog(items: const ['Homemade Soup'], createdAt: now.subtract(const Duration(hours: 1))),
    ];

    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer(_emptyAuthStateChanges);
    when(() => repository.getScanHistory(limit: any(named: 'limit'))).thenAnswer((_) async => [scan]);
    when(() => repository.getLabelScans(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getMenuScans(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getRecentMealLogs(limit: any(named: 'limit'))).thenAnswer((_) async => meals);
    when(() => repository.getRecentSymptomLogs(limit: any(named: 'limit'), throwOnError: any(named: 'throwOnError'))).thenAnswer((_) async => []);

    final notifier = HistoryNotifier(repository: repository, appStateService: appState, auth: auth);
    await notifier.refreshAll();

    notifier.setFilter(HistoryFilter.meals);
    expect(notifier.filteredEntries, hasLength(2));
    expect(notifier.filteredEntries.every((entry) => entry.type == JournalEntryType.meal), isTrue);

    notifier.setFilter(HistoryFilter.all);
    expect(notifier.filteredEntries, hasLength(2));
    expect(notifier.filteredEntries.where((entry) => entry.type == JournalEntryType.meal), hasLength(1));

    notifier.dispose();
  });

  test('Body filter distinguishes a failed read from an empty history and can retry', () async {
    final repository = MockHistoryRepository();
    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    var failRead = true;
    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer(_emptyAuthStateChanges);
    when(() => repository.getRecentSymptomLogs(limit: any(named: 'limit'), throwOnError: any(named: 'throwOnError'))).thenAnswer((invocation) async {
      expect(invocation.namedArguments[#throwOnError], isTrue);
      if (failRead) throw StateError('temporary Firestore failure');
      return [SymptomLog(symptom: 'Headache', createdAt: DateTime(2026, 10, 23))];
    });
    when(() => repository.getScanHistory(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getLabelScans(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getMenuScans(limit: any(named: 'limit'))).thenAnswer((_) async => []);
    when(() => repository.getRecentMealLogs(limit: any(named: 'limit'))).thenAnswer((_) async => []);

    final notifier = HistoryNotifier(repository: repository, appStateService: appState, auth: auth)..setFilter(HistoryFilter.body);
    await notifier.refreshSymptoms();
    expect(notifier.symptomsLoadFailed, isTrue);
    expect(notifier.filteredEntries, isEmpty);

    failRead = false;
    await notifier.refreshSymptoms();
    expect(notifier.symptomsLoadFailed, isFalse);
    expect(notifier.filteredEntries.single.symptom?.symptom, 'Headache');
    notifier.dispose();
  });
}
