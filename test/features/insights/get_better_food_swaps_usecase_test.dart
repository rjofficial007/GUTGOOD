import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/chat/domain/repositories/chat_repository.dart';
import 'package:gutgood/features/insights/application/usecases/get_better_food_swaps_usecase.dart';
import 'package:gutgood/features/insights/domain/repositories/insight_repository.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart';
import 'package:mocktail/mocktail.dart';

class MockInsightRepository extends Mock implements InsightRepository {}

class MockChatRepository extends Mock implements ChatRepository {}

class MockAuthFirestoreService extends Mock implements AuthFirestoreService {}

class MockSwapRecommendationFirestoreService extends Mock implements SwapRecommendationFirestoreService {}

void main() {
  late MockInsightRepository insightRepository;
  late MockChatRepository chatRepository;
  late MockAuthFirestoreService authFirestoreService;
  late MockSwapRecommendationFirestoreService swapCache;
  late GetBetterFoodSwapsUseCase useCase;

  setUpAll(() {
    registerFallbackValue(DateTime.now());
  });

  setUp(() {
    insightRepository = MockInsightRepository();
    chatRepository = MockChatRepository();
    authFirestoreService = MockAuthFirestoreService();
    swapCache = MockSwapRecommendationFirestoreService();

    useCase = GetBetterFoodSwapsUseCase(insightRepository: insightRepository, chatRepository: chatRepository, authFirestoreService: authFirestoreService, swapCache: swapCache);

    when(() => authFirestoreService.getUserMetadata()).thenAnswer((_) async => null);
  });

  tearDown(() {
    GetBetterFoodSwapsUseCase.reuseChatSwaps = true;
  });

  test('reuses chat swaps directly when reuseChatSwaps is true without calling AI stream', () async {
    GetBetterFoodSwapsUseCase.reuseChatSwaps = true;
    final now = DateTime.now();

    final meal = MealLog(firestoreId: 'meal_1', items: const ['Double Cheeseburger'], createdAt: now.subtract(const Duration(hours: 2)));

    const chatSwap = ProductSwap(
      title: 'Veggie Bean Burger',
      subtitle: 'Higher in fiber and easier on digestion',
      imageKeyword: 'veggie burger',
      tag: 'BETTER CHOICE',
      benefits: ['High Fiber', 'Gentle Digestion'],
    );

    final chatMsg = ChatMessage(
      localId: 'msg_1',
      role: 'assistant',
      text: 'Here are some swaps',
      createdAt: now.subtract(const Duration(hours: 1)),
      swapData: const [chatSwap],
      foodMentions: const ['Double Cheeseburger'],
    );

    when(() => insightRepository.getRecentMeals(any())).thenAnswer((_) async => [meal]);
    when(() => insightRepository.getRecentScans(any())).thenAnswer((_) async => []);
    when(
      () => chatRepository.getRecentMessages(
        limit: any(named: 'limit'),
        since: any(named: 'since'),
      ),
    ).thenAnswer((_) async => [chatMsg]);

    final result = await useCase.execute(null);

    expect(result, hasLength(1));
    expect(result.first.source.name, 'Double Cheeseburger');
    expect(result.first.alternatives, hasLength(1));
    expect(result.first.alternatives.first.name, 'Veggie Bean Burger');

    // Verify AI stream was NOT called when reuseChatSwaps is true
    verifyNever(
      () => chatRepository.sendMessageStream(
        systemInstruction: any(named: 'systemInstruction'),
        history: any(named: 'history'),
        userText: any(named: 'userText'),
        images: any(named: 'images'),
        intent: any(named: 'intent'),
        usageType: any(named: 'usageType'),
        promptVersion: any(named: 'promptVersion'),
      ),
    );
  });

  test('calls AI stream when reuseChatSwaps is false', () async {
    GetBetterFoodSwapsUseCase.reuseChatSwaps = false;
    final now = DateTime.now();

    final meal = MealLog(firestoreId: 'meal_1', items: const ['Cheese Pizza'], createdAt: now.subtract(const Duration(hours: 2)));

    when(() => authFirestoreService.getUserMetadata()).thenAnswer((_) async => UserProfile(uid: 'user_1', sensitivities: const ['gluten'], createdAt: now, updatedAt: now));
    when(() => insightRepository.getRecentMeals(any())).thenAnswer((_) async => [meal]);
    when(() => insightRepository.getRecentScans(any())).thenAnswer((_) async => []);
    when(
      () => swapCache.getCachedSwaps(
        sourceFoodName: any(named: 'sourceFoodName'),
        requestContext: any(named: 'requestContext'),
        promptVersion: any(named: 'promptVersion'),
      ),
    ).thenAnswer((_) async => null);

    when(
      () => chatRepository.sendMessageStream(
        systemInstruction: any(named: 'systemInstruction'),
        history: any(named: 'history'),
        userText: any(named: 'userText'),
        images: any(named: 'images'),
        intent: any(named: 'intent'),
        usageType: any(named: 'usageType'),
        promptVersion: any(named: 'promptVersion'),
      ),
    ).thenAnswer(
      (_) => Stream.value('''[
      {
        "foodId": "cauliflower_crust_pizza",
        "name": "Cauliflower Crust Pizza",
        "replaces": "Cheese Pizza",
        "reason": "Gluten-free crust with rich vegetables",
        "category": "Pizza",
        "tag": "BETTER CHOICE",
        "imageKeyword": "cauliflower pizza",
        "impactLevel": "positive",
        "whyBetterOption": "Gluten-free and higher fiber",
        "benefitTags": ["Gluten Free", "Higher Fiber"]
      }
    ]'''),
    );

    when(() => chatRepository.lastResponseTruncated).thenReturn(false);
    when(
      () => swapCache.saveSwaps(
        sourceFoodName: any(named: 'sourceFoodName'),
        requestContext: any(named: 'requestContext'),
        promptVersion: any(named: 'promptVersion'),
        alternatives: any(named: 'alternatives'),
      ),
    ).thenAnswer((_) async {});

    final result = await useCase.execute(null);

    expect(result, hasLength(1));
    expect(result.first.alternatives.first.name, 'Cauliflower Crust Pizza');

    // Verify AI stream WAS called when reuseChatSwaps is false
    verify(
      () => chatRepository.sendMessageStream(
        systemInstruction: any(named: 'systemInstruction'),
        history: any(named: 'history'),
        userText: any(named: 'userText'),
        images: any(named: 'images'),
        intent: any(named: 'intent'),
        usageType: any(named: 'usageType'),
        promptVersion: any(named: 'promptVersion'),
      ),
    ).called(1);
  });

  test('includes wholesome logged meal in insights when chat swaps exist for it even without symptom or sensitivity conflict', () async {
    GetBetterFoodSwapsUseCase.reuseChatSwaps = true;
    final now = DateTime.now();

    // Wholesome meal with no negative impact count, no sensitivities, and no ultra-processed scan
    final meal = MealLog(firestoreId: 'meal_wholesome', items: const ['Oatmeal Bowl'], createdAt: now.subtract(const Duration(hours: 3)));

    const chatSwap = ProductSwap(
      title: 'Overnight Chia Oats',
      subtitle: 'Higher omega-3 and sustained energy',
      imageKeyword: 'chia oats',
      tag: 'BETTER CHOICE',
      benefits: ['Omega-3', 'Sustained Energy'],
    );

    final chatMsg = ChatMessage(
      localId: 'msg_2',
      role: 'assistant',
      text: 'Here is a swap for your oatmeal',
      createdAt: now.subtract(const Duration(hours: 2)),
      swapData: const [chatSwap],
      foodMentions: const ['Oatmeal Bowl'],
    );

    when(() => insightRepository.getRecentMeals(any())).thenAnswer((_) async => [meal]);
    when(() => insightRepository.getRecentScans(any())).thenAnswer((_) async => []);
    when(
      () => chatRepository.getRecentMessages(
        limit: any(named: 'limit'),
        since: any(named: 'since'),
      ),
    ).thenAnswer((_) async => [chatMsg]);

    final result = await useCase.execute(null);

    expect(result, hasLength(1));
    expect(result.first.source.name, 'Oatmeal Bowl');
    expect(result.first.alternatives.first.name, 'Overnight Chia Oats');
  });
}
