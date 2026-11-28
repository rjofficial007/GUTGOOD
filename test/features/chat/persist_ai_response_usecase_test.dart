import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/services/streak_service.dart';
import 'package:gutgood/features/chat/application/usecases/persist_ai_response_usecase.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:mocktail/mocktail.dart';

class MockHistoryFirestoreService extends Mock implements HistoryFirestoreService {}

class MockAppStateService extends Mock implements AppStateService {}

class MockStreakService extends Mock implements StreakService {}

void main() {
  late PersistAiResponseUseCase useCase;
  late MockHistoryFirestoreService mockFirestoreService;
  late MockAppStateService mockAppStateService;
  late MockStreakService mockStreakService;

  setUpAll(() {
    registerFallbackValue('');
    registerFallbackValue(ScanResult(productName: '', brand: '', score: 0, impactType: ImpactType.neutral, impact: '', createdAt: DateTime.now()));
    registerFallbackValue(MealLog(items: const [], createdAt: DateTime.now()));
    registerFallbackValue(SymptomLog(symptom: '', createdAt: DateTime.now()));
  });

  setUp(() {
    mockFirestoreService = MockHistoryFirestoreService();
    mockAppStateService = MockAppStateService();
    mockStreakService = MockStreakService();
    useCase = PersistAiResponseUseCase(firestoreService: mockFirestoreService, appStateService: mockAppStateService, streakService: mockStreakService);
    when(
      () => mockFirestoreService.trySaveToScanHistory(
        any(that: isA<ScanResult>()),
        userImageUrl: any(named: 'userImageUrl', that: anything),
        scanId: any(named: 'scanId', that: anything),
      ),
    ).thenAnswer((_) async => true);
    when(
      () => mockFirestoreService.trySaveToScanHistory(
        any(that: isA<ScanResult>()),
        userImageUrl: null,
        scanId: any(named: 'scanId', that: anything),
      ),
    ).thenAnswer((_) async => true);
    when(
      () => mockFirestoreService.logMeal(
        any(that: isA<MealLog>()),
        docId: any(named: 'docId', that: anything),
      ),
    ).thenAnswer((_) async => 'meal_id');
    when(() => mockFirestoreService.logMeal(any(that: isA<MealLog>()), docId: null)).thenAnswer((_) async => 'meal_id');
    when(
      () => mockFirestoreService.logSymptom(
        any(that: isA<SymptomLog>()),
        docId: any(named: 'docId', that: anything),
      ),
    ).thenAnswer((_) async => 'symptom_id');
    when(() => mockFirestoreService.logSymptom(any(that: isA<SymptomLog>()), docId: null)).thenAnswer((_) async => 'symptom_id');
    when(() => mockStreakService.markActivityToday()).thenAnswer((_) async => {});
    when(() => mockAppStateService.notifyChatUpdated()).thenAnswer((_) {});
  });

  group('PersistAiResponseUseCase', () {
    test('persists scan and symptoms without logging an unconfirmed scan as a meal', () async {
      final now = DateTime.now();
      final result = AiAnalysisResult(
        text: 'Analysis',
        scan: ScanResult(productName: 'Food', brand: 'Brand', score: 80, impactType: ImpactType.positive, impact: 'Good', category: 'food', createdAt: now),
        meal: MealLog(items: const ['Food'], createdAt: now),
        symptoms: [SymptomLog(symptom: 'Bloating', severity: 2, createdAt: now)],
      );

      final persistedTags = <String>{};
      await useCase.call(result, chatMessageId: 'turn-1', persistedTagBlocks: persistedTags);

      verify(
        () => mockFirestoreService.trySaveToScanHistory(
          captureAny(),
          userImageUrl: any(named: 'userImageUrl'),
          scanId: 'turn-1_scan',
        ),
      ).captured;
      verifyNever(
        () => mockFirestoreService.logMeal(
          any(),
          docId: any(named: 'docId', that: anything),
        ),
      );
      verify(() => mockFirestoreService.logSymptom(any(), docId: 'turn-1_symptom_0')).called(1);
      verify(() => mockStreakService.markActivityToday()).called(1);
    });

    test('should handle duplicates using persistedTagBlocks', () async {
      final now = DateTime.now();
      final result = AiAnalysisResult(
        text: 'Analysis',
        symptoms: [SymptomLog(symptom: 'Bloating', severity: 2, createdAt: now)],
      );

      final persistedTags = <String>{};

      // First call
      await useCase.call(result, persistedTagBlocks: persistedTags);

      // Second call with same tags
      await useCase.call(result, persistedTagBlocks: persistedTags);

      verify(() => mockFirestoreService.logSymptom(any(), docId: null)).called(1);
    });

    test('retains a label scan without counting it as a consumed food', () async {
      final now = DateTime.now();
      final labelResult = AiAnalysisResult(
        text: 'Label Analysis',
        intent: 'INGREDIENT_ANALYSIS',
        scan: ScanResult(productName: 'Processed Snack', brand: 'Brand', score: 60, impactType: ImpactType.neutral, impact: 'Ok', category: 'label', createdAt: now),
        meal: MealLog(items: const ['Processed Snack'], createdAt: now),
      );

      final persistedTags = <String>{};
      final output = await useCase.call(labelResult, source: 'label', chatMessageId: 'label-turn', persistedTagBlocks: persistedTags);

      expect(output.meal, isNull);
      verify(
        () => mockFirestoreService.trySaveToScanHistory(
          captureAny(),
          userImageUrl: any(named: 'userImageUrl'),
          scanId: 'label-turn_scan',
        ),
      ).captured;
      verifyNever(
        () => mockFirestoreService.logMeal(
          any(),
          docId: any(named: 'docId', that: anything),
        ),
      );
    });

    test('should persist a scan even when AI reports low confidence', () async {
      final now = DateTime.now();
      final lowConfidenceResult = AiAnalysisResult(
        text: 'Analysis',
        scan: ScanResult(productName: 'Blurry Food', brand: 'Brand', score: 80, impactType: ImpactType.positive, impact: 'Good', category: 'food', createdAt: now),
        meal: MealLog(items: const ['Blurry Food'], createdAt: now),
        symptoms: [SymptomLog(symptom: 'Bloating', severity: 2, createdAt: now)],
        confidence: 0.3,
      );

      final persistedTags = <String>{};
      final output = await useCase.call(lowConfidenceResult, chatMessageId: 'low-confidence-turn', persistedTagBlocks: persistedTags);

      expect(output, isNot(equals(lowConfidenceResult)));
      expect(output.meal, isNull);
      verify(
        () => mockFirestoreService.trySaveToScanHistory(
          captureAny(),
          userImageUrl: any(named: 'userImageUrl'),
          scanId: 'low-confidence-turn_scan',
        ),
      ).captured;
      verifyNever(
        () => mockFirestoreService.logMeal(
          any(),
          docId: any(named: 'docId', that: anything),
        ),
      );
      verify(() => mockFirestoreService.logSymptom(any(), docId: 'low-confidence-turn_symptom_0')).called(1);
      verify(() => mockStreakService.markActivityToday()).called(1);
    });

    test('should persist as normal when AI confidence is above threshold', () async {
      final now = DateTime.now();
      final highConfidenceResult = AiAnalysisResult(
        text: 'Analysis',
        scan: ScanResult(productName: 'Clear Food', brand: 'Brand', score: 80, impactType: ImpactType.positive, impact: 'Good', category: 'food', createdAt: now),
        confidence: 0.9,
      );

      final persistedTags = <String>{};
      await useCase.call(highConfidenceResult, chatMessageId: 'high-confidence-turn', persistedTagBlocks: persistedTags);

      verify(
        () => mockFirestoreService.trySaveToScanHistory(
          captureAny(),
          userImageUrl: any(named: 'userImageUrl'),
          scanId: 'high-confidence-turn_scan',
        ),
      ).captured;
    });
  });
}
