import 'dart:convert';

import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/insights/food_swap.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/chat/domain/repositories/chat_repository.dart';
import 'package:gutgood/features/insights/old_insight/presentation/pages/better_swaps_screen.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart';
import 'package:mocktail/mocktail.dart';

class MockChatRepository extends Mock implements ChatRepository {}

class MockAuthFirestoreService extends Mock implements AuthFirestoreService {}

class MockSwapRecommendationFirestoreService extends Mock
    implements SwapRecommendationFirestoreService {}

Map<String, Object?> _swapPayload(
  String name, {
  String replaces = 'Steel Cut Oats',
}) => {
  'name': name,
  'replaces': replaces,
  'reason': 'A source-matched breakfast alternative.',
  'category': 'Breakfast',
  'tag': 'Breakfast option',
  'imageKeyword': name.toLowerCase(),
  'imageUrl': null,
  'barcode': null,
  'nutriscore': null,
  'impactLevel': 'moderate',
  'benefitTags': <String>[],
  'structuredBenefits': <Map<String, String>>[],
  'whyBetterOption': 'A source-specific comparison.',
  'nutrition': {
    'calories': null,
    'protein': null,
    'totalFat': null,
    'carbohydrates': null,
    'fiber': null,
    'sugars': null,
    'saturatedFat': null,
    'sodium': null,
    'servingSize': null,
    'basis': null,
  },
};

void main() {
  late MockChatRepository chatRepository;
  late MockAuthFirestoreService authFirestoreService;
  late MockSwapRecommendationFirestoreService swapCache;
  var cacheHit = true;

  const alternatives = [
    SwapAlternative(
      foodId: 'quinoa',
      name: 'Quinoa',
      imageKeyword: 'quinoa',
      reason: 'A whole-grain alternative with a similar texture.',
      tag: 'Whole grain',
      category: 'Grain',
      replaces: 'Steel Cut Oats',
      whyBetterOption: 'A source-specific comparison.',
    ),
    SwapAlternative(
      foodId: 'buckwheat',
      name: 'Buckwheat Porridge',
      imageKeyword: 'buckwheat porridge',
      reason: 'A warm grain-based alternative.',
      tag: 'Whole grain',
      category: 'Breakfast',
      replaces: 'Steel Cut Oats',
      whyBetterOption: 'A source-specific comparison.',
    ),
    SwapAlternative(
      foodId: 'millet',
      name: 'Millet Porridge',
      imageKeyword: 'millet porridge',
      reason: 'A mild, spoonable breakfast option.',
      tag: 'Grain option',
      category: 'Breakfast',
      replaces: 'Steel Cut Oats',
      whyBetterOption: 'A source-specific comparison.',
    ),
    SwapAlternative(
      foodId: 'amaranth',
      name: 'Amaranth Porridge',
      imageKeyword: 'amaranth porridge',
      reason: 'A soft, warm breakfast alternative.',
      tag: 'Grain option',
      category: 'Breakfast',
      replaces: 'Steel Cut Oats',
      whyBetterOption: 'A source-specific comparison.',
    ),
  ];

  setUp(() async {
    await sl.reset();
    chatRepository = MockChatRepository();
    authFirestoreService = MockAuthFirestoreService();
    swapCache = MockSwapRecommendationFirestoreService();
    cacheHit = true;
    sl
      ..registerSingleton<ChatRepository>(chatRepository)
      ..registerSingleton<AuthFirestoreService>(authFirestoreService)
      ..registerSingleton<SwapRecommendationFirestoreService>(swapCache);
    when(authFirestoreService.getUserMetadata).thenAnswer((_) async => null);
    when(
      () => swapCache.getCachedSwaps(
        sourceFoodName: any(named: 'sourceFoodName'),
        requestContext: any(named: 'requestContext'),
        promptVersion: any(named: 'promptVersion'),
      ),
    ).thenAnswer((_) async => cacheHit ? alternatives : null);
    when(
      () => swapCache.saveSwaps(
        sourceFoodName: any(named: 'sourceFoodName'),
        requestContext: any(named: 'requestContext'),
        promptVersion: any(named: 'promptVersion'),
        alternatives: any(named: 'alternatives'),
      ),
    ).thenAnswer((_) async {});
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets('loads cached swaps without requesting another AI response', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return const BetterSwapsScreen(
              swap: FoodSwap(
                id: 'oats',
                source: SwapSource(foodId: 'oats', name: 'Steel Cut Oats'),
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    verifyNever(
      () => chatRepository.sendMessageStream(
        systemInstruction: any(named: 'systemInstruction'),
        history: const [],
        userText: any(named: 'userText'),
        intent: any(named: 'intent'),
        promptVersion: any(named: 'promptVersion'),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Quinoa'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quinoa'), findsOneWidget);
    verify(
      () => swapCache.getCachedSwaps(
        sourceFoodName: 'Steel Cut Oats',
        requestContext: any(named: 'requestContext'),
        promptVersion: any(named: 'promptVersion'),
      ),
    ).called(1);
  });

  testWidgets('uses supplied alternatives without cache or AI requests', (
    tester,
  ) async {
    cacheHit = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) {
            Responsive.init(context);
            return const BetterSwapsScreen(
              swap: FoodSwap(
                id: 'oats',
                source: SwapSource(foodId: 'oats', name: 'Steel Cut Oats'),
                alternatives: alternatives,
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    verifyNever(
      () => swapCache.getCachedSwaps(
        sourceFoodName: any(named: 'sourceFoodName'),
        requestContext: any(named: 'requestContext'),
        promptVersion: any(named: 'promptVersion'),
      ),
    );
    verifyNever(
      () => chatRepository.sendMessageStream(
        systemInstruction: any(named: 'systemInstruction'),
        history: const [],
        userText: any(named: 'userText'),
        intent: any(named: 'intent'),
        promptVersion: any(named: 'promptVersion'),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Quinoa'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quinoa'), findsOneWidget);
  });

  testWidgets('iOS category filters provide 44pt targets and semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const BetterSwapsScreen(
                swap: FoodSwap(
                  id: 'oats',
                  source: SwapSource(foodId: 'oats', name: 'Steel Cut Oats'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final target = find
        .ancestor(
          of: find.text('All Swaps'),
          matching: find.byType(GestureDetector),
        )
        .first;
    expect(tester.getSize(target).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(target).height, 44);

    final filterSemantics = tester.getSemantics(
      find.bySemanticsLabel('All Swaps'),
    );
    expect(filterSemantics.flagsCollection.isButton, isTrue);
    expect(filterSemantics.flagsCollection.isSelected.toBoolOrNull(), isTrue);
    expect(filterSemantics.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    semantics.dispose();
    debugDefaultTargetPlatformOverride = previousPlatform;
  });

  testWidgets('Android category filters use the shared 44pt target', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return const BetterSwapsScreen(
                swap: FoodSwap(
                  id: 'oats',
                  source: SwapSource(foodId: 'oats', name: 'Steel Cut Oats'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final target = find
        .ancestor(
          of: find.text('All Swaps'),
          matching: find.byType(GestureDetector),
        )
        .first;
    expect(tester.getSize(target).height, 44);
    debugDefaultTargetPlatformOverride = previousPlatform;
  });

  testWidgets(
    'shows and caches a partial generated set after a cache miss',
    (tester) async {
      cacheHit = false;
      when(() => chatRepository.lastResponseTruncated).thenReturn(false);
      when(
        () => chatRepository.sendMessageStream(
          systemInstruction: any(named: 'systemInstruction'),
          history: any(named: 'history'),
          userText: any(named: 'userText'),
          intent: any(named: 'intent'),
          promptVersion: any(named: 'promptVersion'),
        ),
      ).thenAnswer(
        (_) => Stream.value(
          jsonEncode([
            _swapPayload('Quinoa'),
            _swapPayload('Buckwheat Porridge'),
          ]),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return const BetterSwapsScreen(
                swap: FoodSwap(
                  id: 'oats',
                  source: SwapSource(foodId: 'oats', name: 'Steel Cut Oats'),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      verify(
        () => chatRepository.sendMessageStream(
          systemInstruction: any(named: 'systemInstruction'),
          history: const [],
          userText: any(named: 'userText'),
          intent: 'meal_swaps',
          promptVersion: any(named: 'promptVersion'),
        ),
      ).called(1);
      final savedAlternatives = verify(
        () => swapCache.saveSwaps(
          sourceFoodName: 'Steel Cut Oats',
          requestContext: any(named: 'requestContext'),
          promptVersion: any(named: 'promptVersion'),
          alternatives: captureAny(named: 'alternatives'),
        ),
      ).captured.single as List<SwapAlternative>;
      expect(savedAlternatives, hasLength(2));
      await tester.scrollUntilVisible(
        find.text('Quinoa'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Buckwheat Porridge'), findsOneWidget);
    },
  );

  testWidgets(
    'accepts swaps targeting foods in a comma-separated source label',
    (tester) async {
      cacheHit = false;
      when(() => chatRepository.lastResponseTruncated).thenReturn(false);
      when(
        () => chatRepository.sendMessageStream(
          systemInstruction: any(named: 'systemInstruction'),
          history: any(named: 'history'),
          userText: any(named: 'userText'),
          intent: any(named: 'intent'),
          promptVersion: any(named: 'promptVersion'),
        ),
      ).thenAnswer(
        (_) => Stream.value(
          jsonEncode([
            _swapPayload('Black Tea', replaces: 'Red Wine'),
            _swapPayload('Herbal Cooler', replaces: 'Red Wine'),
            _swapPayload('Chocolate Almonds', replaces: 'Dark Chocolate'),
            _swapPayload('Oat Energy Bites', replaces: 'Dark Chocolate'),
          ]),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Builder(
            builder: (context) {
              Responsive.init(context);
              return const BetterSwapsScreen(
                swap: FoodSwap(
                  id: 'wine-chocolate',
                  source: SwapSource(
                    foodId: 'wine-chocolate',
                    name: 'Red Wine, Dark Chocolate',
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Couldn’t load food-matched options right now.'),
        findsNothing,
      );
      final savedAlternatives = verify(
        () => swapCache.saveSwaps(
          sourceFoodName: 'Red Wine, Dark Chocolate',
          requestContext: any(named: 'requestContext'),
          promptVersion: any(named: 'promptVersion'),
          alternatives: captureAny(named: 'alternatives'),
        ),
      ).captured.single as List<SwapAlternative>;
      expect(savedAlternatives, hasLength(4));
      expect(
        savedAlternatives.map((alternative) => alternative.replaces),
        ['Red Wine', 'Red Wine', 'Dark Chocolate', 'Dark Chocolate'],
      );
      for (final name in [
        'Black Tea',
        'Herbal Cooler',
        'Chocolate Almonds',
        'Oat Energy Bites',
      ]) {
        await tester.scrollUntilVisible(
          find.text(name),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(name), findsOneWidget);
      }
    },
  );
}
