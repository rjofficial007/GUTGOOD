import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/ai/validation/ai_response_validator.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';

void main() {
  late ProcessChatTagUseCase useCase;

  setUp(() {
    useCase = ProcessChatTagUseCase();
  });

  group('ProcessChatTagUseCase', () {
    test('should extract symptom when [SYMPTOM] tag is present', () {
      const text = 'I feel bad [SYMPTOM]{"symptom": "Bloating", "severity": 3, "time": "2023-01-01T12:00:00Z"}[/SYMPTOM]';

      final result = useCase.call(text, isFinal: true);

      expect(result.text, 'I feel bad');
      expect(result.symptoms.first.symptom, 'Bloating');
    });

    test('should extract meal when [MEAL] tag is present', () {
      const text = 'Had lunch [MEAL]{"items": [{"name": "Apple", "confidence": 0.9}, {"name": "Banana", "confidence": 0.9}], "time": "2023-01-01T12:00:00Z"}[/MEAL]';

      final result = useCase.call(text, isFinal: true);

      expect(result.text, 'Had lunch');
      expect(result.meal?.items.length, 2);
    });

    test('preserves structured food tags and omits unknown occurrence metadata', () {
      const text = 'Saved [GUTGOOD_DATA]{"meal":{"items":["Lentils","Brown rice"],"foodTags":["Legumes","whole grains","unknown"]}}[/GUTGOOD_DATA]';

      final result = useCase.call(text, isFinal: true);

      expect(result.meal!.foodTags, ['legumes', 'whole_grains']);
      expect(result.meal!.toMap(), contains('foodTags'));
      expect(result.meal!.toMap(), isNot(contains('occurredAtProvenance')));
      expect(result.meal!.toMap(), isNot(contains('occurredAt')));
    });

    test('should extract scan when [SCAN] tag is present', () {
      const text = 'Check this [SCAN]{"productName": "Oats", "brand": "Quaker", "category": "food", "score": 90, "impact": "Great"}[/SCAN]';

      final result = useCase.call(text, isFinal: true);

      expect(result.text, 'Check this');
      expect(result.scan?.productName, 'Oats');
    });

    test('food photo strips unsupported label and packaging claims before persistence', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Dessert Platter',
            'category': 'meal',
            'allergens': 'Contains gluten, dairy, and nuts.',
            'additives': 'None',
            'additiveItems': ['E621'],
            'servingSize': '1 platter',
            'servingsPerPack': 4,
            'portionEaten': '1 serving',
            'nutriscore': 'B',
            'novaGroup': 2,
            'nutritionBasis': 'per_serving',
            'cycleInsight': {'phase': 'string', 'description': 'string', 'tags': []},
          },
        })}[/GUTGOOD_DATA]',
        isFinal: true,
      );

      final scan = result.scan!;
      expect(scan.allergens, isNull);
      expect(scan.additives, isNull);
      expect(scan.additiveItems, isEmpty);
      expect(scan.servingSize, isNull);
      expect(scan.nutriscore, isNull);
      expect(scan.novaGroup, isNull);
      expect(scan.nutritionEstimated, isTrue);
      expect(scan.cycleInsight, isNull);
      final storedScan = scan.rawData!['scan'] as Map<String, dynamic>;
      expect(storedScan['allergens'], isNull);
      expect(storedScan['additives'], isNull);
      expect(storedScan['cycleInsight'], isNull);
    });

    test('pizza scan rejects ingredient swaps and sanitizes persisted photo facts', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Veggie Pizza',
            'brand': 'GutGood',
            'nutritionBasis': 'per_serving',
            'nutrients': {'calories': 250},
            'nutrientLevels': {'salt': 'moderate'},
            'ingredients': [
              {'name': 'Whole Wheat Crust', 'confidence': 1.0},
              {'name': 'Bell Peppers', 'confidence': 1.0},
            ],
          },
          'meal': {
            'mealType': 'lunch',
            'foodTags': ['high_fiber'],
          },
          'swaps': [
            for (final name in ['Grilled Chicken', 'Chickpeas', 'Quinoa Crust', 'Avocado', 'Vegetable pizza with chicken']) {
                'name': name,
                'replaces': 'Veggie Pizza',
                'reason': 'A different preparation.',
                'nutrition': {'calories': 165},
                'structuredBenefits': [
                  {'title': 'High Protein', 'description': 'Muscle recovery.', 'icon': 'dumbbell'},
                ],
              },
          ],
        })}[/GUTGOOD_DATA]',
        source: 'chat',
        isFinal: true,
      );
      expect(result.swaps.map((swap) => swap.title), ['Vegetable pizza with chicken']);
      expect(result.scan!.swaps, result.swaps);
      expect(result.scan!.brand, isEmpty);
      expect(result.scan!.nutrients, isNull);
      expect(result.scan!.ingredients.single.name, 'Bell Peppers');
      expect(result.scan!.ingredients.single.confidence, isNull);
      expect(result.swaps.single.toAlternative().nutrition.hasData, isFalse);
      expect(result.swaps.single.toAlternative().benefits, isEmpty);
      final raw = result.scan!.rawData!;
      expect((raw['swaps'] as List).length, 1);
      expect((raw['meal'] as Map)['mealType'], isNull);
      expect((raw['meal'] as Map)['foodTags'], isEmpty);
    });

    test('trusted photo mode preserves pictured estimates and catalog swap macros', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'PACKAGED_PRODUCT',
          'scan': {
            'productName': 'Pizza',
            'brand': 'Made up',
            'nutritionBasis': 'pictured_portion',
            'nutrients': {'calories': 400},
          },
        })}[/GUTGOOD_DATA]',
        source: 'FOOD',
        isFinal: true,
      );
      expect(result.scan!.brand, isEmpty);
      expect(result.scan!.nutrients!.calories, 400);
      expect(result.imageMode, ImageMode.food);
      final candidate = ProductSwap.fromMap(const {
        'name': 'Vegetable pizza',
        'reason': 'A different preparation.',
        'barcode': '123',
        'nutrition': {'calories': 200, 'protein': '8 g', 'carbohydrates': '25 g', 'fiber': '4 g', 'sodium': '100 mg', 'basis': 'per 100 g'},
      });
      final selected = ProductSwap.fromMap(const {
        'name': 'Vegetable pizza',
        'reason': 'A different preparation.',
        'nutrition': {'calories': 999},
      });
      final normalized = normalizeSwapCards([selected], [candidate], sourceFoodName: 'Pizza');
      expect(normalized.single.toAlternative().nutrition, candidate.toAlternative().nutrition);
    });

    test('photo preserves typical-serving estimates and recovers named components', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Meatball Rice Bowl',
            'ingredients': [],
            'nutritionEstimated': false,
            'nutritionBasis': 'per_serving',
            'servingSize': '1 bowl',
            'nutrients': {'calories': 650, 'proteins': 30},
            'confidenceByField': {'identification': 0.8, 'components': 0.8, 'portion': 0.5, 'nutrition': 0.2},
          },
          'meal': {
            'items': [
              {'name': 'meatballs', 'confidence': 0.8},
              {'name': 'rice', 'confidence': 0.8},
            ],
          },
        })}[/GUTGOOD_DATA]',
        isFinal: true,
      );
      expect(result.scan!.nutritionEstimated, isTrue);
      expect(result.scan!.nutrients!.calories, 650);
      expect(result.scan!.nutritionBasis, 'per_serving');
      expect(result.scan!.servingSize, 'Estimated typical serving: 1 bowl');
      expect(result.scan!.confidenceByField['nutrition'], 0.2);
      expect(result.scan!.ingredients.map((item) => item.name), ['meatballs', 'rice']);
      expect(ProcessChatTagUseCase.photoDetailIssues(result), contains(startsWith('Missing insight')));
      final additions = normalizeSwapCards(
        [
          ProductSwap.fromMap(const {'name': 'Avocado', 'replaces': 'none', 'reason': 'Creamy texture.'}),
          ProductSwap.fromMap(const {'name': 'Quinoa', 'replaces': 'rice', 'reason': 'A nutty flavor.'}),
          ProductSwap.fromMap(const {'name': 'Meatball quinoa bowl', 'replaces': 'Meatball Rice Bowl', 'reason': 'A bowl with a different grain base.'}),
        ],
        [],
        sourceFoodName: 'Meatball Rice Bowl',
      );
      expect(additions.map((item) => item.title), ['Meatball quinoa bowl']);
    });

    test('legacy food photo payload without nutritionBasis preserves per-serving estimates', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Rice Bowl',
            'servingSize': '1 bowl',
            'nutrients': {'calories': 420, 'carbs': 55, 'proteins': 18},
          },
        })}[/GUTGOOD_DATA]',
        isFinal: true,
      );

      expect(result.scan!.nutritionEstimated, isTrue);
      expect(result.scan!.nutritionBasis, 'per_serving');
      expect(result.scan!.servingSize, 'Estimated typical serving: 1 bowl');
      expect(result.scan!.nutrients!.calories, 420);
      expect(result.scan!.nutrients!.carbs, 55);
      expect(result.scan!.nutrients!.proteins, 18);
    });

    test('food photo validation rejects unsupported bases and keeps field confidence', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Margherita Pizza',
            'category': 'product',
            'barcode': '123',
            'servingsPerPack': 8,
            'nutritionBasis': 'per_100g',
            'servingSize': '100 g',
            'nutrients': {'calories': 250, 'fat': -3},
            'confidenceByField': {'identification': 0.92, 'components': 0.7, 'portion': null, 'nutrition': 1.5},
          },
        })}[/GUTGOOD_DATA]',
        source: 'FOOD',
        isFinal: true,
      );

      final scan = result.scan!;
      expect(scan.category, 'meal');
      expect(scan.barcode, isNull);
      expect((scan.rawData!['scan'] as Map<String, dynamic>)['servingsPerPack'], isNull);
      expect(scan.nutrients, isNull);
      expect(scan.nutritionBasis, isNull);
      expect(scan.confidenceByField, {'identification': 0.92, 'components': 0.7, 'portion': null, 'nutrition': null});
      expect(scan.toPersistenceMap()['confidenceByField'], scan.confidenceByField);
    });

    test('photo detail validation detects numerical nutrition claims that disagree with structured values', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Margherita Pizza',
            'nutritionBasis': 'pictured_portion',
            'nutrients': {'calories': 250},
            'confidenceByField': {'identification': 0.9, 'components': 0.8, 'portion': 0.6, 'nutrition': 0.5},
          },
        })}[/GUTGOOD_DATA]',
        source: 'FOOD',
        isFinal: true,
      );
      final narrative = result.copyWith(text: 'This pictured portion is approximately 320 calories.');

      expect(ProcessChatTagUseCase.photoDetailIssues(narrative), contains(startsWith('A numeric nutrition claim')));
      final validation = AiResponseValidator.validate(narrative, preserveScanRecords: true);
      expect(validation.persistRecords, isFalse);
      expect(validation.reasons, contains('food-photo narrative nutrition does not match structured scan values'));
    });

    test('should extract intent when [INTENT] tag is present', () {
      const text = 'Help me [INTENT]{"category": "meal_analysis", "confidence": 0.9}[/INTENT]';

      final result = useCase.call(text, isFinal: true);

      expect(result.text, 'Help me');
      expect(result.intent, 'meal_analysis');
      expect(result.metadata['intentConfidence'], 0.9);
    });

    test('extracts direct user-reported symptoms without fallback provenance or invented values', () {
      final energetic = useCase.call('AI Response', userText: 'I feel energetic after eating this', isFinal: true);
      expect(energetic.symptoms.first.symptom, 'Energetic');
      expect(energetic.symptoms.first.severity, isNull);
      expect(energetic.symptoms.first.provenance, RecordProvenance.user);
      expect(energetic.symptoms.first.occurredAt, isNull);
      expect(energetic.symptoms.first.notes, isNull);
      expect(energetic.symptoms.first.toMap(), isNot(contains('severity')));
      expect(energetic.symptoms.first.toMap(), isNot(contains('mood')));
      expect(energetic.symptoms.first.toMap(), isNot(contains('sleep')));

      final bloating = useCase.call('AI Response', userText: 'I am feeling bloated', isFinal: true);
      expect(bloating.symptoms.first.symptom, 'Bloating');
      expect(bloating.symptoms.first.severity, isNull);
      expect(bloating.symptoms.first.provenance, RecordProvenance.user);

      final headache = useCase.call('AI Response', userText: 'I have a bad headache', isFinal: true);
      expect(headache.symptoms.first.symptom, 'Headache');
      expect(headache.symptoms.first.severity, isNull);

      final negated = useCase.call('AI Response', userText: "I don't feel energetic after eating this", isFinal: true);
      expect(negated.symptoms, isEmpty);
    });

    test('should parse envelope v and verdict from the unified block', () {
      const text = 'Done [GUTGOOD_DATA]{"v": 1, "verdict": "food", "intent": "COMPLETE_ANALYSIS"}[/GUTGOOD_DATA]';
      final result = useCase.call(text, isFinal: true);
      expect(result.schemaVersion, 1);
      expect(result.verdict, 'food');
      expect(result.intent, 'COMPLETE_ANALYSIS');
    });

    test('should route AI meal time to occurredAt, not the ordering clock', () {
      final mealTime = DateTime.now().subtract(const Duration(hours: 3));
      final text = 'Logged [GUTGOOD_DATA]{"meal": {"items": ["Dal"], "time": "${mealTime.toIso8601String()}"}}[/GUTGOOD_DATA]';
      final before = DateTime.now();
      final result = useCase.call(text, isFinal: true);
      expect(result.meal, isNotNull);
      expect(result.meal!.occurredAt, mealTime);
      expect(result.meal!.occurredAtProvenance, OccurrenceProvenance.aiEstimated);
      // createdAt is log time (≈ now), never the AI estimate.
      expect(result.meal!.createdAt.isAfter(before.subtract(const Duration(seconds: 5))), isTrue);
      expect(result.meal!.eventTime, mealTime);
    });

    test('should NOT extract symptoms from AI text to prevent hallucinations', () {
      final result = useCase.call('This meal will make you feel energetic!', isFinal: true);
      expect(result.symptoms, isEmpty);
    });

    test('should still extract symptoms from structured [SYMPTOM] tag in AI text even if userText is null', () {
      const text = 'Logged. [SYMPTOM]{"symptom": "Bloating", "severity": 3}[/SYMPTOM]';
      final result = useCase.call(text, userText: null, isFinal: true);
      expect(result.symptoms.first.symptom, 'Bloating');
    });

    test('should return original text if no tags are present', () {
      const text = 'Hello world';
      final result = useCase.call(text, isFinal: true);
      expect(result.text, 'Hello world');
      expect(result.scan, isNull);
      expect(result.meal, isNull);
      expect(result.symptoms, isEmpty);
    });

    test('J-4 stamps promptVersion/servedModel onto every extracted record', () {
      const text =
          'Done [SCAN]{"productName": "Oats", "brand": "Quaker", "category": "food", "score": 90, "impact": "Great"}[/SCAN] '
          '[MEAL]{"items": [{"name": "Apple", "confidence": 0.9}]}[/MEAL] '
          '[SYMPTOM]{"symptom": "Bloating", "severity": 3}[/SYMPTOM]';
      final result = useCase.call(text, isFinal: true, promptVersion: AiVersions.chatPromptVersion, servedModel: 'gpt-test');

      expect(result.scan?.promptVersion, AiVersions.chatPromptVersion);
      expect(result.scan?.model, 'gpt-test');
      expect(result.meal?.promptVersion, AiVersions.chatPromptVersion);
      expect(result.meal?.model, 'gpt-test');
      expect(result.symptoms.single.promptVersion, AiVersions.chatPromptVersion);
      expect(result.symptoms.single.model, 'gpt-test');
    });

    test('J-4 leaves records unversioned when no versions are passed', () {
      const text = 'Done [SCAN]{"productName": "Oats", "brand": "Quaker", "category": "food", "score": 90, "impact": "Great"}[/SCAN]';
      final result = useCase.call(text, isFinal: true);

      expect(result.scan?.promptVersion, isNull);
      expect(result.scan?.model, isNull);
    });

    test('J-4 stamps explicit user-text symptom records', () {
      final result = useCase.call('AI Response', userText: 'I am feeling bloated', isFinal: true, promptVersion: AiVersions.chatPromptVersion, servedModel: 'gpt-test');

      expect(result.symptoms.single.symptom, 'Bloating');
      expect(result.symptoms.single.provenance, RecordProvenance.user);
      expect(result.symptoms.single.promptVersion, AiVersions.chatPromptVersion);
      expect(result.symptoms.single.model, 'gpt-test');
    });

    test('swaps are trimmed to exactly 4 cards', () {
      const text =
          'Here you go [GUTGOOD_DATA]{"swaps": [{"title": "A", "subtitle": "s", "imageKeyword": "a", "tag": "T"}, {"title": "B", "subtitle": "s", "imageKeyword": "b", "tag": "T"}, {"title": "C", "subtitle": "s", "imageKeyword": "c", "tag": "T"}, {"title": "D", "subtitle": "s", "imageKeyword": "d", "tag": "T"}]}[/GUTGOOD_DATA]';

      final result = useCase.call(text, isFinal: true);

      expect(result.swaps.map((s) => s.title).toList(), ['A', 'B', 'C', 'D']);
    });

    test('swap benefit tags match structured benefit titles after normalization', () {
      const text = '''
[GUTGOOD_DATA]{
  "swaps": [{
    "name": "Veggie sushi roll",
    "replaces": "Sushi roll",
    "reason": "A different filling and texture.",
    "tag": "Alternative",
    "benefitTags": ["Colorful option"],
    "structuredBenefits": [
      {"title": "Vegetable filling", "description": "Uses visible vegetables as the filling.", "icon": "leaf"},
      {"title": "Soft texture", "description": "Offers a softer bite.", "icon": "leaf"}
    ]
  }]
}[/GUTGOOD_DATA]
''';

      final result = useCase.call(text, isFinal: true);
      final alternative = result.swaps.single.toAlternative();

      expect(alternative.benefitTags, ['Vegetable filling', 'Soft texture']);
      expect(alternative.benefits.map((benefit) => benefit.title).toList(), alternative.benefitTags);
    });

    test('generic swaps with unsupported nutrient comparisons are kept neutrally', () {
      const text = '''
[GUTGOOD_DATA]{
  "swaps": [{
    "name": "Brown rice sushi roll",
    "replaces": "Sushi roll",
    "reason": "Has fewer carbohydrates.",
    "tag": "Lower carbs"
  }]
}[/GUTGOOD_DATA]
''';

      final result = useCase.call(text, isFinal: true);

      expect(result.swaps, hasLength(1));
      final alternative = result.swaps.single.toAlternative();
      expect(alternative.name, 'Brown rice sushi roll');
      expect(alternative.reason, 'A complete Brown rice sushi roll alternative to Sushi roll.');
      expect(alternative.whyBetterOption, alternative.reason);
      expect(alternative.tag, 'ALTERNATIVE');
      expect(alternative.impactLevel, 'unknown');
    });

    test('catalog data enriches selected swaps without adding unselected products', () {
      const text =
          'Here you go [GUTGOOD_DATA]{"swaps": [{"title": "A", "subtitle": "s", "imageKeyword": "a", "tag": "T", "barcode": "111"}, {"title": "B", "subtitle": "s", "imageKeyword": "b", "tag": "T"}, {"title": "C", "subtitle": "s", "imageKeyword": "c", "tag": "T"}, {"title": "D", "subtitle": "s", "imageKeyword": "d", "tag": "T"}]}[/GUTGOOD_DATA]';
      const fallback = [
        ProductSwap(title: 'A-grounded', subtitle: 's', imageKeyword: 'a', tag: 'T', barcode: '111'),
        ProductSwap(title: 'B-grounded', subtitle: 's', imageKeyword: 'b', tag: 'T', barcode: '222'),
        ProductSwap(title: 'C-grounded', subtitle: 's', imageKeyword: 'c', tag: 'T', barcode: '333'),
        ProductSwap(title: 'D-grounded', subtitle: 's', imageKeyword: 'd', tag: 'T', barcode: '444'),
      ];

      final result = useCase.call(text, isFinal: true, fallbackSwaps: fallback);

      // The catalog enriches selected choices without replacing them with unselected candidates.
      expect(result.swaps.map((s) => s.title).toList(), ['A-grounded', 'B', 'C', 'D']);
    });

    test('shared swap details survive AI, chat and scan persistence', () {
      final payload = {
        'scan': {'productName': 'Original yogurt', 'score': 50},
        'swaps': [
          {
            'name': 'Plain yogurt',
            'replaces': 'Original yogurt',
            'reason': 'An option without added sugar',
            'tag': 'NO ADDED SUGAR',
            'benefitTags': ['No added sugar'],
            'structuredBenefits': [
              {'title': 'No added sugar', 'description': 'The supplied label lists no added sugar.', 'icon': 'leaf'},
            ],
            'whyBetterOption': 'The supplied labels show less added sugar per 100 g.',
            'nutrition': {'calories': 65, 'protein': '4 g', 'basis': 'per 100 g'},
          },
          {'name': 'Kefir', 'replaces': 'Original yogurt', 'reason': 'Another supported option', 'tag': 'T'},
          {'name': 'Soy yogurt', 'replaces': 'Original yogurt', 'reason': 'Another supported option', 'tag': 'T'},
          {'name': 'Cottage cheese', 'replaces': 'Original yogurt', 'reason': 'Another supported option', 'tag': 'T'},
        ],
      };
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode(payload)}[/GUTGOOD_DATA]',
        isFinal: true,
        fallbackSwaps: const [
          ProductSwap(
            title: 'Plain yogurt',
            subtitle: 'Catalog alternative',
            imageKeyword: 'plain yogurt',
            tag: 'NO ADDED SUGAR',
            alternative: SwapAlternative(
              foodId: 'plain-yogurt-123',
              name: 'Plain yogurt',
              nutrition: SwapNutrition(calories: 65, protein: '4 g', basis: 'per 100 g'),
            ),
          ),
        ],
      );
      expect(result.swaps, hasLength(4));
      final restored = AiAnalysisResult.fromMap(result.toMap());
      final card = ProductSwap.fromMap(restored.swaps.first.toMap()).toAlternative();
      final persisted = ScanResult.fromMap(restored.scan!.toPersistenceMap()).foodSwap!.alternatives.first;
      for (final alternative in [card, persisted]) {
        expect(alternative.benefits.single.description, 'The supplied label lists no added sugar.');
        expect(alternative.whyBetterOption, 'The supplied labels show less added sugar per 100 g.');
        expect(alternative.nutrition.calories, 65);
        expect(alternative.nutrition.basis, 'per 100 g');
      }
    });

    test('shows up to four distinct usable swaps without hiding partial results', () {
      const a = ProductSwap(title: 'A', subtitle: 'Supported reason', imageKeyword: 'a', tag: 'T');
      const duplicate = ProductSwap(title: ' a ', subtitle: 'Same food', imageKeyword: 'a', tag: 'T');
      const b = ProductSwap(title: 'B', subtitle: 'Another reason', imageKeyword: 'b', tag: 'T');
      const c = ProductSwap(title: 'C', subtitle: 'Third reason', imageKeyword: 'c', tag: 'T');
      const d = ProductSwap(title: 'D', subtitle: 'Fourth reason', imageKeyword: 'd', tag: 'T');
      const invalid = ProductSwap(title: '', subtitle: '', imageKeyword: '', tag: 'T');
      expect(normalizeSwapCards([a, b, c, d], []), [a, b, c, d]);
      expect(normalizeSwapCards([a, duplicate, invalid, b, c, d], []), [a, b, c, d]);
      expect(normalizeSwapCards([a, b, c], []), [a, b, c]);
      expect(normalizeSwapCards([], [a, b]), isEmpty);
    });

    test('preserves complete nutrition explicitly labeled as a typical estimate', () {
      final swap = ProductSwap.fromMap(const {
        'name': 'Brown Rice Paella',
        'replaces': 'Seafood Paella',
        'reason': 'A complete rice-based alternative with a different preparation.',
        'tag': 'ALTERNATIVE',
        'category': 'Paella',
        'imageKeyword': 'brown rice paella',
        'impactLevel': 'unknown',
        'benefitTags': ['Chewy rice texture'],
        'structuredBenefits': [
          {'title': 'Chewy rice texture', 'description': 'Brown rice gives this paella a firmer texture.', 'icon': 'leaf'},
        ],
        'whyBetterOption': 'A complete paella variation that keeps the same meal role.',
        'nutrition': {
          'calories': 420,
          'protein': '18 g',
          'totalFat': '12 g',
          'carbohydrates': '58 g',
          'fiber': '6 g',
          'sugars': '4 g',
          'saturatedFat': '3 g',
          'sodium': '640 mg',
          'servingSize': '1 bowl (350 g)',
          'basis': 'Estimated typical single serving',
        },
      });

      final normalized = normalizeSwapCards([swap], [], sourceFoodName: 'Seafood Paella');

      expect(normalized, hasLength(1));
      expect(normalized.single.toAlternative().nutrition.calories, 420);
      expect(normalized.single.toAlternative().nutrition.basis, 'Estimated typical single serving');
    });

    test('keeps a partial complete-dish swap while removing unsupported benefit claims', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'scan': {'productName': 'Seafood Paella', 'category': 'meal'},
          'swaps': [
            {
              'title': 'Vegetable Paella',
              'subtitle': 'A plant-based alternative that adds more fiber and nutrients.',
              'tag': 'BETTER CHOICE',
              'imageKeyword': 'vegetable paella',
              'imageUrl': null,
              'barcode': null,
              'nutriscore': null,
              'impactLevel': 'moderate',
              'category': 'Paella',
              'replaces': 'seafood paella',
              'benefitTags': ['fiber', 'nutrient-dense'],
              'structuredBenefits': [
                {'title': 'Increased Fiber', 'description': 'Helps with digestion and satiety.', 'icon': 'leaf'},
              ],
              'whyBetterOption': 'This swap provides more fiber and nutrients.',
              'nutrition': {'calories': null, 'protein': null, 'totalFat': null, 'carbohydrates': null, 'fiber': null, 'sugars': null, 'saturatedFat': null, 'sodium': null, 'servingSize': null, 'basis': null},
            },
          ],
        })}[/GUTGOOD_DATA]',
        isFinal: true,
      );

      expect(result.swaps, hasLength(1));
      expect(result.scan!.swaps, hasLength(1));
      expect(result.scan!.effectiveFoodSwap?.alternatives.single.name, 'Vegetable Paella');
      final swap = result.swaps.single;
      final alternative = swap.toAlternative();
      expect(swap.title, 'Vegetable Paella');
      expect(alternative.reason, 'A complete Vegetable Paella alternative to Seafood Paella.');
      expect(alternative.whyBetterOption, alternative.reason);
      expect(alternative.tag, 'ALTERNATIVE');
      expect(alternative.impactLevel, 'unknown');
      expect(alternative.benefits, isEmpty);
      expect(alternative.benefitTags, isEmpty);
      expect(alternative.nutrition.hasData, isFalse);
      expect(result.metadata['discardedSwapCount'], isNull);
    });

    test('ice cream photo keeps swaps but removes unverified nutrition', () {
      final swaps = ['Coconut milk ice cream', 'Soy frozen yogurt bowl', 'Oat milk ice cream', 'Banana nice cream']
          .map(
            (name) => {
              'name': name,
              'replaces': 'vanilla ice cream',
              'reason': 'A different frozen dessert base; check its label.',
              'nutrition': {'calories': 150, 'protein': 2, 'basis': 'per serving'},
            },
          )
          .toList();
      AiAnalysisResult parse(List<Map<String, Object>> alternatives) => useCase.call(
        '**Would I swap anything?**\nTry a different frozen dessert.\n**The GutGood take:**\nEnjoy your dessert.\n'
        '[GUTGOOD_DATA]${jsonEncode({
          'scan': {'productName': 'Vanilla Ice Cream', 'category': 'meal', 'swaps': swaps},
          'swaps': alternatives,
        })}[/GUTGOOD_DATA]',
        isFinal: true,
      );

      final complete = parse(swaps);
      expect(complete.swaps, hasLength(4));
      expect(complete.scan!.swaps, hasLength(4));
      expect(complete.swaps.every((swap) => swap.toAlternative().nutrition.hasData), isFalse);
      expect(complete.swaps.first.toAlternative().nutrition.basis, isNull);
      expect(complete.text, contains('Would I swap anything?'));

      final partial = parse(swaps.take(1).toList());
      expect(partial.swaps, hasLength(1));
      expect(partial.scan!.swaps, hasLength(1));
      expect(partial.text, contains('Would I swap anything?'));
    });

    test('dessert spread keeps component swaps in chat and scan persistence', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'scan': {'productName': 'Dessert Spread', 'category': 'meal'},
          'swaps': [
            for (final name in ['Fruit Parfait', 'Yogurt with Berries', 'Chia Seed Pudding', 'Dark Chocolate Bark with Nuts']) {
                'name': name,
                'replaces': 'Chocolate Cake',
                'reason': 'A different dessert option.',
                'nutrition': {'calories': 150},
              },
          ],
        })}[/GUTGOOD_DATA]',
        isFinal: true,
      );
      expect(result.swaps, hasLength(4));
      expect(result.scan!.swaps, hasLength(4));
      expect(result.swaps.first.toAlternative().replaces, 'Chocolate Cake');
      expect(result.swaps.every((swap) => swap.toAlternative().nutrition.hasData), isFalse);
      expect(result.swaps.first.toAlternative().nutrition.basis, isNull);
      final restored = AiAnalysisResult.fromMap(result.toMap());
      expect(restored.swaps.map((swap) => swap.title), result.swaps.map((swap) => swap.title));
    });

    test('keeps swap details but removes unsupported nutrition', () {
      const a = ProductSwap(
        title: 'Chickpeas',
        subtitle: 'Adds a plant-based option.',
        imageKeyword: 'chickpeas',
        tag: 'ALTERNATIVE',
        alternative: SwapAlternative(
          foodId: 'Chickpeas',
          name: 'Chickpeas',
          whyBetterOption: 'Replace the rice with chickpeas for a different texture.',
          benefits: [SwapBenefit(title: 'Plant-based', description: 'A legume option.', icon: 'leaf')],
          nutrition: SwapNutrition(calories: 164, fiber: '7.6 g', basis: 'per 100 g'),
        ),
      );
      const b = ProductSwap(title: 'B', subtitle: 'Reason B', imageKeyword: 'b', tag: 'T');
      const c = ProductSwap(title: 'C', subtitle: 'Reason C', imageKeyword: 'c', tag: 'T');
      const d = ProductSwap(title: 'D', subtitle: 'Reason D', imageKeyword: 'd', tag: 'T');

      final normalized = normalizeSwapCards([a, b, c, d], []);

      expect(normalized, hasLength(4));
      expect(normalized.first.toAlternative().whyBetterOption, contains('Replace the rice'));
      expect(normalized.first.toAlternative().benefits.single.title, 'Plant-based');
      expect(normalized.first.toAlternative().nutrition.hasData, isFalse);
      expect(normalized.first.toAlternative().nutrition.basis, isNull);
      expect(normalized.first.barcode, isNull);
      expect(normalized.first.nutriscore, isNull);
    });

    test('no swaps emitted stays empty without fallback (never manufactured)', () {
      final result = useCase.call('Solid meal, no changes needed', isFinal: true);

      expect(result.swaps, isEmpty);
    });
  });
}
