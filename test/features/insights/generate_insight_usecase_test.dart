import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/gut_score_calculator_service.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_usecase.dart';
import 'package:gutgood/features/insights/data/services/pattern_engine_service.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/features/insights/domain/services/rule_based_insight_builder.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/gut_score_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockInsightRepository extends Mock implements InsightRepository {}

class MockAuthFirestoreService extends Mock implements AuthFirestoreService {}

class MockPatternEngineService extends Mock implements PatternEngineService {}

class MockNotificationService extends Mock implements NotificationService {}

class MockGutScoreFirestoreService extends Mock implements GutScoreFirestoreService {}

ScanResult _scan(String id, int score, DateTime at) =>
    ScanResult(productName: 'Scanned oats', brand: 'Brand', scanId: id, score: score, impactType: ImpactType.positive, impact: 'Good', category: 'food', createdAt: at);

BodyPattern _pattern() => const BodyPattern(
  type: BodyPattern.typeBloating,
  trigger: 'Oats',
  reaction: 'Bloating',
  frequency: 3,
  confidence: BodyPattern.confidenceMedium,
  confidenceScore: 0,
  description: 'Bloating was logged after meals containing Oats.',
  updatedAt: '2026-09-09T00:00:00.000Z',
  totalSimilarMeals: 8,
  timeframeDays: 30,
  evidenceRatio: 0,
  positiveCount: 3,
  negativeCount: 0,
  impactDirection: 'negative',
  occurrences: [
    PatternOccurrence(date: '2026-09-01', mealName: 'Oats', reaction: 'Bloating', timeAfter: '2 h'),
    PatternOccurrence(date: '2026-09-05', mealName: 'Oats', reaction: 'Bloating', timeAfter: '1 h'),
    PatternOccurrence(date: '2026-09-09', mealName: 'Oats', reaction: 'Bloating', timeAfter: '2 h'),
  ],
);

void main() {
  late MockInsightRepository repository;
  late MockAuthFirestoreService auth;
  late MockPatternEngineService patternEngine;
  late MockNotificationService notifications;
  late MockGutScoreFirestoreService scoreStore;
  late DateTime now;
  late List<MealLog> meals;
  late List<SymptomLog> symptoms;
  late List<ScanResult> scans;

  setUpAll(() {
    registerFallbackValue(DateTime(2026, 1, 1));
    registerFallbackValue(const <String>[]);
    registerFallbackValue(const <BodyPattern>[]);
    registerFallbackValue(const <MealLog>[]);
    registerFallbackValue(const <SymptomLog>[]);
    registerFallbackValue(const <ScanResult>[]);
    registerFallbackValue(
      const NoticingDetailArgs(
        summary: InsightSummary(title: '', description: '', type: 'Pattern'),
      ),
    );
    registerFallbackValue(AIInsight(gutScore: 0, updatedAt: DateTime(2026, 1, 1)));
    registerFallbackValue(HealthAlert(id: '', title: '', message: '', type: '', createdAt: DateTime(2026, 1, 1)));
    registerFallbackValue(
      GutScoreRecord(
        id: '',
        uid: '',
        type: 'weekly',
        scansCount: 0,
        mealsCount: 0,
        symptomsCount: 0,
        periodFrom: DateTime(2026, 1, 1),
        periodTo: DateTime(2026, 1, 7),
        createdAt: DateTime(2026, 1, 1),
      ),
    );
  });

  setUp(() {
    now = DateTime.now();
    repository = MockInsightRepository();
    auth = MockAuthFirestoreService();
    patternEngine = MockPatternEngineService();
    notifications = MockNotificationService();
    scoreStore = MockGutScoreFirestoreService();

    final previousWeekAt = now.subtract(const Duration(days: 6));
    meals = [
      MealLog(items: const ['Oats'], scanId: 'scan-1', journalEntryId: 'scan-1_meal', createdAt: previousWeekAt),
      MealLog(items: const ['Rice'], createdAt: previousWeekAt.add(const Duration(hours: 1))),
      MealLog(items: const ['Egg'], createdAt: previousWeekAt.add(const Duration(days: 1))),
      MealLog(items: const ['Dal'], createdAt: now.subtract(const Duration(hours: 2))),
      MealLog(items: const ['Scanned oats'], scanId: 'current-scan', journalEntryId: 'current-scan_meal', createdAt: now),
    ];
    scans = [_scan('scan-1', 80, previousWeekAt), _scan('legacy-scan', 70, previousWeekAt), _scan('current-scan', 85, now)];
    symptoms = [SymptomLog(symptom: 'Bloating', severity: 3, createdAt: previousWeekAt.add(const Duration(hours: 2)))];

    final profile = UserProfile(uid: 'user', createdAt: now, updatedAt: now);
    when(() => auth.getUserMetadata()).thenAnswer((_) async => profile);
    when(() => repository.getLatestPatterns()).thenAnswer((_) async => const []);
    when(() => repository.getInsightHistory()).thenAnswer((_) async => const []);
    when(() => repository.getRecentMeals(any())).thenAnswer((_) async => meals);
    when(() => repository.getRecentSymptoms(any())).thenAnswer((_) async => symptoms);
    when(() => repository.getRecentScans(any())).thenAnswer((_) async => scans);
    when(() => repository.saveInsight(any())).thenAnswer((_) async {});
    when(() => repository.saveHealthAlert(any())).thenAnswer((_) async {});
    when(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    ).thenAnswer((_) async => const []);
    when(() => notifications.showInsightSummaryNotification()).thenAnswer((_) async {});
    when(
      () => notifications.showPatternAlert(
        body: any(named: 'body'),
        details: any(named: 'details'),
        notificationKey: any(named: 'notificationKey'),
      ),
    ).thenAnswer((_) async {});
    when(() => scoreStore.getLatestGutScore()).thenAnswer((_) async => null);
    when(() => scoreStore.saveGutScore(any())).thenAnswer((_) async {});
  });

  Future<GenerateInsightUseCase> createUseCase({String? lastRun}) async {
    SharedPreferences.setMockInitialValues({'last_insight_run_user': ?lastRun});
    final prefs = await SharedPreferences.getInstance();
    return GenerateInsightUseCase(
      insightRepository: repository,
      authFirestoreService: auth,
      prefs: prefs,
      notificationService: notifications,
      patternEngineService: patternEngine,
      gutScoreCalculatorService: const GutScoreCalculatorService(),
      gutScoreFirestoreService: scoreStore,
    );
  }

  test('refreshes with recent meals and a symptom accumulated across days', () async {
    final useCase = await createUseCase(lastRun: now.toUtc().toIso8601String());

    await useCase.execute();

    final saved = verify(() => repository.saveInsight(captureAny())).captured.single as AIInsight;
    expect(saved.firestoreId, RuleBasedInsightBuilder.latestDocumentId);
    expect(saved.origin, AIInsight.originRuleBased);
    expect(saved.type, 'Rule-based');
    expect(saved.status, AIInsight.statusReady);
    // Three manually logged meals count; unconfirmed scan projections stay out
    // of personal insight data. These logs are spread across multiple days.
    expect(saved.evidence?.sampleSizes.meals, 3);
    expect(saved.evidence?.sampleSizes.symptoms, symptoms.length);
    // All three scans are informational; none has a consumed confirmation.
    expect(saved.evidence?.sampleSizes.scans, 0);
    expect(saved.weeklyRecap, isNotNull);
    expect(saved.hasGutScore, isFalse);
    expect(saved.topInsight, isNull);
    verifyNever(() => repository.saveHealthAlert(any()));

    verify(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    ).called(1);
    verify(() => scoreStore.saveGutScore(any())).called(1);
  });

  test('does not save an empty snapshot when an Insight history read fails', () async {
    when(() => repository.getRecentMeals(any())).thenThrow(StateError('temporary Firestore failure'));
    final useCase = await createUseCase();

    await expectLater(useCase.execute(), throwsA(isA<StateError>()));

    verifyNever(() => repository.saveInsight(any()));
  });

  test('resolves a confirmed meal rating even when the product was scanned before the window', () async {
    meals = [
      MealLog(items: const ['Oats'], scanId: 'old-source', consumptionConfirmed: true, createdAt: now, occurredAt: now),
      MealLog(items: const ['Rice'], createdAt: now.subtract(const Duration(days: 2))),
      MealLog(items: const ['Egg'], createdAt: now.subtract(const Duration(days: 1))),
    ];
    scans = [];
    when(() => repository.getScansByIds(['old-source'])).thenAnswer((_) async => [_scan('old-source', 80, now.subtract(const Duration(days: 31)))]);
    final useCase = await createUseCase();
    await useCase.execute();
    final saved = verify(() => repository.saveInsight(captureAny())).captured.single as AIInsight;
    expect(saved.hasGutScore, isTrue);
    expect(saved.gutScore, 82);
  });

  test('composes a user-facing observation from detected rules without confidence percentages', () async {
    meals = [
      MealLog(items: const ['Lentils'], createdAt: now.subtract(const Duration(days: 3))),
      MealLog(items: const ['Beans'], createdAt: now.subtract(const Duration(days: 2))),
      MealLog(items: const ['Oats'], createdAt: now.subtract(const Duration(days: 1))),
    ];
    scans = const [];
    when(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    ).thenAnswer((_) async => [_pattern()]);
    final useCase = await createUseCase();

    await useCase.execute();

    final saved = verify(() => repository.saveInsight(captureAny())).captured.single as AIInsight;
    expect(saved.detectedPatterns.single.trigger, 'Oats');
    expect(saved.topInsight?.title, 'Bloating reported after Oats');
    expect(saved.topInsight?.strength, 'Repeated observation');
    expect(saved.topInsight?.evidenceRatio, isNull);
    expect(saved.topInsight?.description, contains('not proof of cause'));
    expect(saved.foodImpacts, hasLength(3));
    expect(saved.foodImpacts.first.food, 'Oats');
    expect(saved.foodImpactBalance?.negativePercent, 100);
    verify(
      () => notifications.showPatternAlert(
        body: any(named: 'body'),
        details: any(named: 'details'),
        notificationKey: any(named: 'notificationKey'),
      ),
    ).called(1);
    verifyNever(() => notifications.showInsightSummaryNotification());
  });

  test('sends a summary for changed food patterns and suppresses unchanged refreshes', () async {
    meals = [
      MealLog(items: const ['Lentils'], createdAt: now.subtract(const Duration(days: 3))),
      MealLog(items: const ['Beans'], createdAt: now.subtract(const Duration(days: 2))),
      MealLog(items: const ['Oats'], createdAt: now.subtract(const Duration(days: 1))),
    ];
    scans = const [];
    final profile = UserProfile(uid: 'user', createdAt: now, updatedAt: now, notificationPreferences: const NotificationPreferences(patternAlerts: false, insightSummaries: true));
    when(() => auth.getUserMetadata()).thenAnswer((_) async => profile);
    final useCase = await createUseCase();

    await useCase.execute();
    await useCase.execute();

    meals = [
      MealLog(items: const ['Rice'], createdAt: now.subtract(const Duration(days: 3))),
      MealLog(items: const ['Egg'], createdAt: now.subtract(const Duration(days: 2))),
      MealLog(items: const ['Chicken'], createdAt: now.subtract(const Duration(days: 1))),
    ];
    await useCase.execute();

    verify(() => notifications.showInsightSummaryNotification()).called(2);
    verifyNever(
      () => notifications.showPatternAlert(
        body: any(named: 'body'),
        details: any(named: 'details'),
        notificationKey: any(named: 'notificationKey'),
      ),
    );
  });

  test('passes the fetched journal snapshot to the pattern engine for its time-window filter', () async {
    final oldEventTime = now.subtract(const Duration(days: 31));
    meals = [
      ...meals,
      MealLog(firestoreId: 'old-meal', items: const ['Old meal'], createdAt: now, occurredAt: oldEventTime, occurredAtProvenance: OccurrenceProvenance.user),
    ];
    symptoms = [...symptoms, SymptomLog(firestoreId: 'old-symptom', symptom: 'Bloating', createdAt: now, occurredAt: oldEventTime, occurredAtProvenance: OccurrenceProvenance.user)];
    final useCase = await createUseCase();

    await useCase.execute();

    final call = verify(
      () => patternEngine.runAnalysis(
        mealData: captureAny(named: 'mealData'),
        symptomData: captureAny(named: 'symptomData'),
        scanData: captureAny(named: 'scanData'),
        persistResults: false,
      ),
    ).captured;
    final filteredMeals = call[0] as List<MealLog>;
    final filteredSymptoms = call[1] as List<SymptomLog>;
    expect(filteredMeals.any((meal) => meal.firestoreId == 'old-meal'), isTrue);
    expect(filteredSymptoms.any((symptom) => symptom.firestoreId == 'old-symptom'), isTrue);
  });

  test('does not send insight notifications when the user disabled them', () async {
    final profile = UserProfile(uid: 'user', createdAt: now, updatedAt: now, notificationPreferences: const NotificationPreferences(enableAll: false, patternAlerts: true));
    when(() => auth.getUserMetadata()).thenAnswer((_) async => profile);
    when(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    ).thenAnswer((_) async => [_pattern()]);
    final useCase = await createUseCase();

    await useCase.execute();

    verify(() => repository.saveInsight(any())).called(1);
    verifyNever(() => repository.saveHealthAlert(any()));
    verifyNever(() => notifications.showInsightSummaryNotification());
  });

  test('does not generate an insight before meal and symptom readiness thresholds', () async {
    meals = const [];
    symptoms = const [];
    scans = const [];
    when(() => repository.getRecentMeals(any())).thenAnswer((_) async => const []);
    when(() => repository.getRecentSymptoms(any())).thenAnswer((_) async => const []);
    when(() => repository.getRecentScans(any())).thenAnswer((_) async => const []);
    final useCase = await createUseCase();

    await useCase.execute();

    verifyNever(() => repository.saveInsight(any()));
    verifyNever(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    );
  });

  test('requires eligible logs within the rolling seven-day readiness window', () async {
    final olderThanWindow = now.subtract(const Duration(days: 8));
    meals = [
      for (var i = 0; i < 3; i++)
        MealLog(
          items: ['Food $i'],
          createdAt: olderThanWindow.add(Duration(days: i)),
        ),
    ];
    symptoms = [SymptomLog(symptom: 'Bloating', severity: 3, createdAt: olderThanWindow.add(const Duration(days: 1)))];
    scans = const [];
    when(() => repository.getRecentMeals(any())).thenAnswer((_) async => meals);
    when(() => repository.getRecentSymptoms(any())).thenAnswer((_) async => symptoms);
    when(() => repository.getRecentScans(any())).thenAnswer((_) async => scans);
    final useCase = await createUseCase();

    await useCase.execute();

    verifyNever(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    );
    final saved = verify(() => repository.saveInsight(captureAny())).captured.single as AIInsight;
    expect(saved.status, AIInsight.statusInsufficientData);
  });

  test('keyword-fallback symptom entries do not unlock personalized Insights', () async {
    symptoms = [SymptomLog(symptom: 'Bloating', severity: 8, provenance: RecordProvenance.keywordFallback, createdAt: now.subtract(const Duration(hours: 1)))];
    when(() => repository.getRecentSymptoms(any())).thenAnswer((_) async => symptoms);
    final useCase = await createUseCase();

    await useCase.execute();

    verifyNever(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    );
    final saved = verify(() => repository.saveInsight(captureAny())).captured.single as AIInsight;
    expect(saved.status, AIInsight.statusInsufficientData);
    expect(saved.evidence?.sampleSizes.symptoms, 0);
    expect(saved.weeklyRecap?.stats, contains('No symptom check-ins recorded'));
  });

  test('generates only a weekly recap without symptom check-ins', () async {
    symptoms = const [];
    when(() => repository.getRecentSymptoms(any())).thenAnswer((_) async => const []);
    final useCase = await createUseCase();

    await useCase.execute();

    final saved = verify(() => repository.saveInsight(captureAny())).captured.single as AIInsight;
    expect(saved.status, AIInsight.statusInsufficientData);
    expect(saved.detectedPatterns, isEmpty);
    expect(saved.weeklyRecap?.stats, contains('No symptom check-ins recorded'));
    verifyNever(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    );
  });

  test('a recap refresh does not block personalized readiness later that day', () async {
    final reportedSymptoms = symptoms;
    symptoms = const [];
    final useCase = await createUseCase();
    await useCase.execute();
    symptoms = reportedSymptoms;
    await useCase.execute();
    await useCase.execute();

    final saved = verify(() => repository.saveInsight(captureAny())).captured.cast<AIInsight>();
    expect(saved, hasLength(2));
    expect(saved.first.status, AIInsight.statusInsufficientData);
    expect(saved.last.status, AIInsight.statusReady);
  });

  test('an account change during generation cancels the insight save', () async {
    var metadataReads = 0;
    when(() => auth.getUserMetadata()).thenAnswer((_) async => UserProfile(uid: metadataReads++ == 0 ? 'user' : 'other', createdAt: now, updatedAt: now));
    final useCase = await createUseCase();

    await useCase.execute(force: true);

    verifyNever(() => repository.saveInsight(any()));
    verifyNever(() => notifications.showInsightSummaryNotification());
  });

  test('Insights-disabled profiles are not read, analyzed, or saved', () async {
    final profile = UserProfile(uid: 'user', createdAt: now, updatedAt: now, insightsDisabled: true);
    when(() => auth.getUserMetadata()).thenAnswer((_) async => profile);
    final useCase = await createUseCase();

    await useCase.execute();

    verifyNever(() => repository.getRecentMeals(any()));
    verifyNever(
      () => patternEngine.runAnalysis(
        mealData: any(named: 'mealData'),
        symptomData: any(named: 'symptomData'),
        scanData: any(named: 'scanData'),
        persistResults: false,
      ),
    );
    verifyNever(() => repository.saveInsight(any()));
  });
}
