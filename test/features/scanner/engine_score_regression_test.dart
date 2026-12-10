import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/classification/ai_classifier_service.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/services/streak_service.dart';
import 'package:gutgood/core/utils/yuka_score.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/logs/data/services/domain_event_persister.dart';
import 'package:gutgood/features/scanner/data/repositories/scanner_repository_impl.dart';
import 'package:gutgood/features/scanner/data/services/scanner_score_service.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:gutgood/infrastructure/open_food_facts/off_service.dart';
import 'package:mocktail/mocktail.dart';

class MockOffService extends Mock implements OffService {}

class MockAiService extends Mock implements AiClient {}

class MockAiClassifierService extends Mock implements AiClassifierService {}

class MockProcessChatTagUseCase extends Mock implements ProcessChatTagUseCase {}

class MockChatFirestoreService extends Mock implements ChatFirestoreService {}

class MockHistoryFirestoreService extends Mock implements HistoryFirestoreService {}

class MockNotificationService extends Mock implements NotificationService {}

class MockAppStateService extends Mock implements AppStateService {}

class MockAnalyticsService extends Mock implements AnalyticsService {}

class MockStreakService extends Mock implements StreakService {}

/// Builds a repository wired entirely to mocks.
ScannerRepositoryImpl buildRepository({required MockAiService ai, required MockAiClassifierService classifier, required ProcessChatTagUseCase tagUseCase, required MockAnalyticsService analytics}) =>
    ScannerRepositoryImpl(
      offService: MockOffService(),
      aiService: ai,
      aiClassifierService: classifier,
      chatFirestoreService: MockChatFirestoreService(),
      historyFirestoreService: MockHistoryFirestoreService(),
      notificationService: MockNotificationService(),
      appStateService: MockAppStateService(),
      analyticsService: analytics,
      streakService: MockStreakService(),
      processChatTagUseCase: tagUseCase,
      eventPersister: DomainEventPersister(historyFirestoreService: MockHistoryFirestoreService()),
    );

ScanResult bareScan({int score = 50, bool scoreAvailable = true, String? source}) => ScanResult(
  productName: 'Grilled chicken salad',
  brand: '',
  score: score,
  scoreAvailable: scoreAvailable,
  impactType: ImpactType.neutral,
  impact: 'A balanced plate',
  source: source,
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  late MockAiService mockAiService;
  late MockAiClassifierService mockClassifier;
  late MockProcessChatTagUseCase mockTagUseCase;
  late MockAnalyticsService mockAnalytics;

  setUpAll(() {
    registerFallbackValue(ScanResult(productName: '', brand: '', score: 0, impactType: ImpactType.neutral, impact: '', createdAt: DateTime.now()));
    registerFallbackValue(ChatMessage(localId: '', role: '', text: '', createdAt: DateTime.now()));
    registerFallbackValue(Uint8List(0));
  });

  setUp(() {
    mockAiService = MockAiService();
    mockClassifier = MockAiClassifierService();
    mockTagUseCase = MockProcessChatTagUseCase();
    mockAnalytics = MockAnalyticsService();

    when(
      () => mockAnalytics.logEvent(
        name: any(named: 'name'),
        parameters: any(named: 'parameters'),
      ),
    ).thenAnswer((_) async {});
    when(() => mockAiService.lastPromptVersion).thenReturn(null);
    when(() => mockAiService.lastServedModel).thenReturn(null);
  });

  group('Vision path — engine must not flatten photo scans to a neutral 50', () {
    Future<ScanResult?> runVision(ScanResult modelScan) async {
      final repo = buildRepository(ai: mockAiService, classifier: mockClassifier, tagUseCase: mockTagUseCase, analytics: mockAnalytics);

      when(
        () => mockClassifier.classifyImage(
          imageBytes: any(named: 'imageBytes'),
          userText: any(named: 'userText'),
          modeHint: any(named: 'modeHint'),
        ),
      ).thenAnswer((_) async => const AiClassificationResult(imageMode: 'FOOD', intent: 'COMPLETE_ANALYSIS', confidence: 1.0));
      when(
        () => mockAiService.generateContent(
          prompt: any(named: 'prompt'),
          systemInstruction: any(named: 'systemInstruction'),
          imageBytes: any(named: 'imageBytes'),
          usageType: any(named: 'usageType'),
          mode: any(named: 'mode'),
          promptVersion: any(named: 'promptVersion'),
        ),
      ).thenAnswer((_) async => 'analysis text');
      when(
        () => mockTagUseCase(
          any(),
          userText: any(named: 'userText'),
          source: any(named: 'source'),
          cyclePhase: any(named: 'cyclePhase'),
          userSensitivities: any(named: 'userSensitivities'),
          promptVersion: any(named: 'promptVersion'),
          servedModel: any(named: 'servedModel'),
        ),
      ).thenAnswer((invocation) {
        final text = invocation.positionalArguments.first as String;
        final src = invocation.namedArguments[#source] as String?;
        if (text == 'analysis text') {
          return AiAnalysisResult(text: 'analysis text', scan: modelScan);
        }
        return ProcessChatTagUseCase()(text, source: src);
      });

      final result = await repo.analyzeImageWithAi(imageBytes: Uint8List.fromList([1, 2, 3]), mode: 'FOOD', sensitivities: const [], cyclePhase: 'none');
      return result.scan;
    }

    test('food photo analysis uses one AI generation and keeps its structured result', () async {
      final repo = buildRepository(ai: mockAiService, classifier: mockClassifier, tagUseCase: ProcessChatTagUseCase(), analytics: mockAnalytics);
      when(
        () => mockClassifier.classifyImage(
          imageBytes: any(named: 'imageBytes'),
          userText: any(named: 'userText'),
          modeHint: any(named: 'modeHint'),
        ),
      ).thenAnswer((_) async => const AiClassificationResult(imageMode: 'FOOD', intent: 'COMPLETE_ANALYSIS', confidence: 0.8));
      var calls = 0;
      final systemInstructions = <String>[];
      when(
        () => mockAiService.generateContent(
          prompt: any(named: 'prompt'),
          systemInstruction: any(named: 'systemInstruction'),
          imageBytes: any(named: 'imageBytes'),
          usageType: any(named: 'usageType'),
          mode: any(named: 'mode'),
          promptVersion: any(named: 'promptVersion'),
        ),
      ).thenAnswer((invocation) async {
        calls++;
        systemInstructions.add(invocation.namedArguments[#systemInstruction] as String);
        return '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'verdict': 'food',
          'scan': {
            'productName': 'Meatball Rice Bowl',
            'score': 85,
            'impactType': 'positive',
            'novaGroup': '1',
            'foodType': 'Grain bowl',
            'nutritionBasis': 'pictured_portion',
            'confidenceByField': {'identification': 0.9, 'components': 0.8, 'portion': 0.7, 'nutrition': 0.6},
            'ingredients': [
              {'name': 'Rice', 'confidence': 0.8},
            ],
            'nutrients': {'calories': 650, 'proteins': 30, 'fat': 20, 'carbs': 85},
          },
          'insight': {
            'summary': 'A meatball rice bowl.',
            'positives': [
              {'title': 'Vegetable toppings', 'detail': 'Visible vegetables add variety.'},
            ],
            'concerns': [],
            'nutritionInsights': [],
          },
        })}[/GUTGOOD_DATA]';
      });
      final result = await repo.analyzeImageWithAi(imageBytes: Uint8List.fromList([1, 2, 3]), mode: 'FOOD', sensitivities: [], cyclePhase: 'none');
      expect(calls, 1);
      expect(systemInstructions.single, contains('Prioritize the primary score and key takeaway first'));
      expect(result.scan!.productName, 'Meatball Rice Bowl');
      expect(result.scan!.nutrients!.calories, 650);
      expect(result.scan!.rawData!['insight'], isNotEmpty);
      expect(ProcessChatTagUseCase.photoDetailIssues(result), isEmpty);
    });

    test('food photo retries once when the initial score is missing', () async {
      final repo = buildRepository(ai: mockAiService, classifier: mockClassifier, tagUseCase: ProcessChatTagUseCase(), analytics: mockAnalytics);
      when(
        () => mockClassifier.classifyImage(
          imageBytes: any(named: 'imageBytes'),
          userText: any(named: 'userText'),
          modeHint: any(named: 'modeHint'),
        ),
      ).thenAnswer((_) async => const AiClassificationResult(imageMode: 'FOOD', intent: 'COMPLETE_ANALYSIS', confidence: 1));
      var calls = 0;
      String response(int? score) => score == null
          ? '[GUTGOOD_DATA]${jsonEncode({
              'image_mode': 'FOOD',
              'scan': {'productName': 'Chicken and rice bowl', 'category': 'meal'},
            })}[/GUTGOOD_DATA]'
          : '[GUTGOOD_DATA]${jsonEncode({
              'image_mode': 'FOOD',
              'scan': {'productName': 'Chicken and rice bowl', 'category': 'meal', 'score': score, 'scoreAvailable': true, 'impactType': 'positive', 'novaGroup': '1', 'foodType': 'Grain bowl'},
            })}[/GUTGOOD_DATA]';
      when(
        () => mockAiService.generateContent(
          prompt: any(named: 'prompt'),
          systemInstruction: any(named: 'systemInstruction'),
          imageBytes: any(named: 'imageBytes'),
          usageType: any(named: 'usageType'),
          mode: any(named: 'mode'),
          promptVersion: any(named: 'promptVersion'),
        ),
      ).thenAnswer((_) async => response(calls++ == 0 ? null : 78));

      final result = await repo.analyzeImageWithAi(imageBytes: Uint8List.fromList([1, 2, 3]), mode: 'FOOD', sensitivities: const [], cyclePhase: 'none');

      expect(calls, 2);
      expect(result.scan!.scoreAvailable, isTrue);
      expect(result.scan!.score, 78);
    });

    test('a photo scan with no measurable nutrients keeps the model score instead of 50', () async {
      final scan = await runVision(bareScan(score: 82));

      expect(scan, isNotNull);
      expect(scan!.impact, contains('Provisional visual score'));
      expect(scan.score, 82, reason: 'Engine has no inputs here; overriding a reasoned 82 with a flat 50 would make every photo scan look identical.');
    });

    test('a photo scan WITH extracted signals is still scored by the engine', () async {
      final scan = await runVision(bareScan(score: 20).copyWith(nutriscore: 'a', novaGroup: '1'));

      expect(scan, isNotNull);
      expect(scan!.score, greaterThan(50), reason: 'Nutri-Score A / NOVA 1 must raise the score above the neutral baseline.');
    });

    test('NOVA changes the production scan score by the processing weight', () async {
      final minimallyProcessed = await runVision(bareScan().copyWith(nutriscore: 'a', novaGroup: '1'));
      final ultraProcessed = await runVision(bareScan().copyWith(nutriscore: 'a', novaGroup: '4'));

      expect(minimallyProcessed!.score - ultraProcessed!.score, 10);
    });

    test('engine override supplies the calculation explanation', () async {
      final scan = await runVision(bareScan(score: 20).copyWith(nutriscore: 'a', impact: 'Mostly whole foods. High in fibre.'));

      expect(scan!.impact, contains('nutrition'));
      expect(scan.impact, contains('additives'));
      expect(scan.impact, contains('processing'));
      expect(scan.score, greaterThan(50));
    });

    test('an AI schema zero without supporting evidence is unavailable, not a food score of zero', () {
      final parsed = ProcessChatTagUseCase()(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {'productName': 'Unclear plate', 'score': 0, 'scoreAvailable': false, 'impact': 'Analysis'},
        })}[/GUTGOOD_DATA]',
        source: 'FOOD',
      );
      final scored = const ScannerScoreService().applyEngineScore(parsed.scan!);

      expect(scored.score, 0);
      expect(scored.scoreAvailable, isFalse);
      expect(scored.toPersistenceMap()['score'], isNull);
    });

    test('a missing AI score is recovered from existing meal balance evidence', () {
      final parsed = ProcessChatTagUseCase()(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {'productName': 'Lentil bowl', 'category': 'meal', 'scoreAvailable': false, 'impactType': 'positive'},
          'meal': {
            'balance': {'protein': 'good', 'fiber': 'high'},
          },
        })}[/GUTGOOD_DATA]',
        source: 'FOOD',
      );
      final scored = const ScannerScoreService().applyEngineScore(parsed.scan!);

      expect(scored.scoreAvailable, isTrue);
      expect(scored.score, 85);
      expect(scored.impact, contains('available processing, balance, and nutrient signals'));
    });
  });

  group('Barcode path — engine scoring behaviour is unchanged', () {
    Future<ScanResult?> runBarcode({required OffProduct product, required ScanResult modelScan}) async {
      final repo = buildRepository(ai: mockAiService, classifier: mockClassifier, tagUseCase: mockTagUseCase, analytics: mockAnalytics);

      when(
        () => mockAiService.generateContent(
          prompt: any(named: 'prompt'),
          systemInstruction: any(named: 'systemInstruction'),
          imageBytes: any(named: 'imageBytes'),
          usageType: any(named: 'usageType'),
          mode: any(named: 'mode'),
          promptVersion: any(named: 'promptVersion'),
        ),
      ).thenAnswer((_) async => 'analysis text');
      when(
        () => mockTagUseCase(
          any(),
          source: any(named: 'source'),
          cyclePhase: any(named: 'cyclePhase'),
          userSensitivities: any(named: 'userSensitivities'),
          promptVersion: any(named: 'promptVersion'),
          servedModel: any(named: 'servedModel'),
          fallbackSwaps: any(named: 'fallbackSwaps'),
        ),
      ).thenAnswer((invocation) {
        final text = invocation.positionalArguments.first as String;
        final src = invocation.namedArguments[#source] as String?;
        if (text == 'analysis text') {
          return AiAnalysisResult(text: 'analysis text', scan: modelScan);
        }
        return ProcessChatTagUseCase()(text, source: src);
      });

      final result = await repo.analyzeProductWithAi(product: product, sensitivities: const [], cyclePhase: 'none');
      return result.scan;
    }

    test('Open Food Facts ground truth drives the score, not the model', () async {
      final scan = await runBarcode(
        product: const OffProduct(productName: 'Sugary cereal', nutriscore: 'e', novaGroup: 4),
        modelScan: bareScan(score: 95, source: 'barcode'),
      );

      expect(scan!.score, lessThan(50), reason: 'Nutri-Score E / NOVA 4 must pull the score down regardless of what the model claimed.');
    });

    test('an OFF product with no scoring facts keeps the valid model estimate', () async {
      final scan = await runBarcode(
        product: const OffProduct(productName: 'Unknown item'),
        modelScan: bareScan(score: 88, source: 'barcode'),
      );

      expect(scan!.score, 88, reason: 'No engine inputs means there is no basis for replacing a valid model estimate with a neutral placeholder.');
      expect(scan.scoreAvailable, isTrue);
    });

    test('when areAdditivesUnreliable is true, additives yield neutral subscore instead of 100', () {
      final breakdownNormal = YukaScore.evaluate(nutriscore: 'b', additiveConcerns: const [], areAdditivesUnreliable: false);

      final breakdownUnreliable = YukaScore.evaluate(nutriscore: 'b', additiveConcerns: const [], areAdditivesUnreliable: true);

      expect(breakdownNormal.additiveSubscore, 100);
      expect(breakdownUnreliable.additiveSubscore, 50);
      expect(breakdownUnreliable.score, lessThan(breakdownNormal.score));
    });
  });

  group('Legacy compatibility — old scans parse correctly', () {
    test('scans saved before schema v2 still parse correctly', () {
      final legacy = ScanResult.fromMap(const {'productName': 'Old scan', 'brand': 'Legacy', 'score': 74, 'impactType': 'positive', 'impact': 'Fine', 'createdAt': '2026-01-01T00:00:00.000'});

      expect(legacy.score, 74);
    });

    test('copyWith works correctly', () {
      final scan = bareScan(score: 80);
      final renamed = scan.copyWith(productName: 'Renamed');

      expect(renamed.productName, 'Renamed');
      expect(renamed.score, 80);
    });
  });
}
