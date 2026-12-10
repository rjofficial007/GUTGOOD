import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/classification/ai_classifier_service.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/services/streak_service.dart';
import 'package:gutgood/core/utils/image_hash.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/logs/data/services/domain_event_persister.dart';
import 'package:gutgood/features/scanner/data/repositories/scanner_repository_impl.dart';
import 'package:gutgood/features/scanner/presentation/providers/scanner_notifier.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:gutgood/infrastructure/firebase/storage_service.dart';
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

class MockAuthFirestoreService extends Mock implements AuthFirestoreService {}

class MockStorageService extends Mock implements StorageService {}

ScanResult _cachedImageScan({required String hash, DateTime? createdAt}) => ScanResult(
  productName: 'Cached Guacamole',
  brand: 'Guac Brand',
  category: 'food',
  score: 75,
  scoreAvailable: true,
  impactType: ImpactType.positive,
  impact: 'High in healthy fats',
  imageHash: hash,
  createdAt: createdAt ?? DateTime.now(),
  promptVersion: AiVersions.visionPromptVersion,
);

void main() {
  late MockHistoryFirestoreService history;
  late MockChatFirestoreService chat;
  late MockAnalyticsService analytics;
  late MockOffService offService;
  late MockAuthFirestoreService authFirestore;
  late MockStorageService storage;
  late ScannerRepositoryImpl repo;

  setUpAll(() {
    registerFallbackValue(ChatMessage(localId: '', role: '', text: '', createdAt: DateTime.now()));
    registerFallbackValue(ScanResult(productName: '', brand: '', score: 0, impactType: ImpactType.neutral, impact: '', createdAt: DateTime.now()));
    registerFallbackValue(MealLog(items: const [], createdAt: DateTime.now()));
    registerFallbackValue(SymptomLog(symptom: '', createdAt: DateTime.now()));
  });

  setUp(() {
    history = MockHistoryFirestoreService();
    chat = MockChatFirestoreService();
    analytics = MockAnalyticsService();
    offService = MockOffService();
    authFirestore = MockAuthFirestoreService();
    storage = MockStorageService();

    repo = ScannerRepositoryImpl(
      offService: offService,
      aiService: MockAiService(),
      aiClassifierService: MockAiClassifierService(),
      chatFirestoreService: chat,
      historyFirestoreService: history,
      notificationService: MockNotificationService(),
      appStateService: MockAppStateService(),
      analyticsService: analytics,
      streakService: MockStreakService(),
      processChatTagUseCase: MockProcessChatTagUseCase(),
      eventPersister: DomainEventPersister(historyFirestoreService: history),
    );

    when(() => chat.saveMessage(any())).thenAnswer((_) async => 'msg-id');
    when(
      () => analytics.logEvent(
        name: any(named: 'name'),
        parameters: any(named: 'parameters'),
      ),
    ).thenAnswer((_) async {});
    when(
      () => history.trySaveToScanHistory(
        any(),
        userImageUrl: any(named: 'userImageUrl'),
        scanId: any(named: 'scanId'),
      ),
    ).thenAnswer((_) async => true);
    when(() => authFirestore.getUserMetadata()).thenAnswer((_) async => null);
  });

  group('getCachedImageScan', () {
    test('identical image hash returns cached scan result', () async {
      final imageBytes = Uint8List.fromList([10, 20, 30, 40, 50]);
      final hash = imageHash(imageBytes);
      final cached = _cachedImageScan(hash: hash);

      when(() => history.getLatestScanByImageHash(hash)).thenAnswer((_) async => cached);

      final result = await repo.getCachedImageScan(photoHash: hash, sensitivities: const []);

      expect(result, isNotNull);
      expect(result!.productName, 'Cached Guacamole');
      expect(result.score, 75);
      expect(result.impact, 'High in healthy fats');
    });

    test('stale or unversioned image cache misses', () async {
      final imageBytes = Uint8List.fromList([1, 2, 3]);
      final hash = imageHash(imageBytes);
      final stale = _cachedImageScan(hash: hash, createdAt: DateTime.now().subtract(const Duration(days: 35)));

      when(() => history.getLatestScanByImageHash(hash)).thenAnswer((_) async => stale);

      final result = await repo.getCachedImageScan(photoHash: hash, sensitivities: const []);

      expect(result, isNull);
    });

    test('profile updated after scan invalidates cache to re-analyze for new preferences', () async {
      final imageBytes = Uint8List.fromList([10, 20, 30]);
      final hash = imageHash(imageBytes);
      final scanTime = DateTime.now().subtract(const Duration(hours: 2));
      final profileUpdateTime = DateTime.now().subtract(const Duration(minutes: 30));
      final cached = _cachedImageScan(hash: hash, createdAt: scanTime);

      when(() => history.getLatestScanByImageHash(hash)).thenAnswer((_) async => cached);

      final result = await repo.getCachedImageScan(photoHash: hash, sensitivities: const ['Dairy'], profileUpdatedAt: profileUpdateTime);

      expect(result, isNull, reason: 'Cache must be invalidated when user updated profile after the scan.');
    });
  });

  group('ScannerNotifier cache retention', () {
    test('analyzeBarcodeProduct uses cached barcode result under unchanged conditions', () async {
      const product = OffProduct(barcode: '777888', productName: 'Doritos Sweet Chilli', brand: 'Doritos');
      final cachedScan = ScanResult(
        productName: 'Doritos Sweet Chilli',
        brand: 'Doritos',
        score: 55,
        scoreAvailable: true,
        impactType: ImpactType.neutral,
        impact: 'Moderate gut impact',
        barcode: '777888',
        createdAt: DateTime.now(),
        promptVersion: AiVersions.barcodePromptVersion,
      );

      when(() => history.getLatestScanByBarcode('777888')).thenAnswer((_) async => cachedScan);

      final notifier = ScannerNotifier(repository: repo, authFirestoreService: authFirestore, offService: offService, storageService: storage);

      final result = await notifier.analyzeBarcodeProduct(product, requestId: 'req-123');

      expect(result, isNotNull);
      expect(result!.productName, 'Doritos Sweet Chilli');
      expect(result.score, 55);
      expect(result.impact, 'Moderate gut impact');
      verify(() => history.getLatestScanByBarcode('777888')).called(1);
    });
  });
}
