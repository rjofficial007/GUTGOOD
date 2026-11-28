import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/ai/classification/local_intent_classifier.dart';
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
    test('weight-goal chat does not surface a model-invented scan context', () {
      const userText = 'I\'m 229.0 trying to get 210.0 can you help me?';
      const response = '''
Here are a few practical ways to work toward your goal.
[SCAN_CONTEXT]{"productName":"Weight Management Support","category":"non-food","score":0,"scoreAvailable":true,"impact":"Score unavailable"}[/SCAN_CONTEXT]
''';

      expect(LocalIntentClassifier.classify(userText), UserIntent.weightSupport);

      final result = useCase.call(response, userText: userText, expectedIntent: UserIntent.weightSupport, isFinal: true);

      expect(result.intent, UserIntent.weightSupport);
      expect(result.scan, isNull);
      expect(result.meal, isNull);
      expect(result.swaps, isEmpty);
      expect(result.text, contains('practical ways'));
      expect(result.text, isNot(contains('SCAN_CONTEXT')));
    });

    test('general chat preserves a valid symptom-only structured report', () {
      const response =
          'I’m sorry you’re dealing with that. '
          '[GUTGOOD_DATA]{"symptoms":[{"symptom":"Headache"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]';

      final result = useCase.call(response, userText: 'I have a headache.', expectedIntent: UserIntent.generalChat, isFinal: true);

      expect(result.scan, isNull);
      expect(result.meal, isNull);
      expect(result.symptoms.map((item) => item.symptom), ['Headache']);
    });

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

    test('does not extract or persist symptoms from user text when AI supplies no data block', () {
      for (final message in [
        'Got a headache.',
        'I feel energetic after eating this.',
        'I am feeling bloated.',
        'I have a bad headache.',
        "I don't feel energetic after eating this.",
        'What can cause a headache?',
        'If I had a headache, what should I do?',
      ]) {
        final result = useCase.call('AI Response', userText: message, isFinal: true);
        expect(result.symptoms, isEmpty, reason: message);
      }
    });

    test('preserves symptom intent routing but parses the symptom only from AI data', () {
      const report = 'Got a headache.';
      expect(LocalIntentClassifier.classify(report), UserIntent.symptomAnalysis);

      final result = useCase.call(
        'I\'m sorry to hear you\'re experiencing a headache. [GUTGOOD_DATA]{"symptoms":[{"symptom":"Headache"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
        userText: report,
        isFinal: true,
      );
      expect(result.text, 'I\'m sorry to hear you\'re experiencing a headache.');
      expect(result.symptoms.single.symptom, 'Headache');
      expect(result.symptoms.single.provenance, RecordProvenance.aiExtracted);
      expect(result.symptoms.single.originalMessage, report);
      expect(LocalIntentClassifier.classify('My friend got a headache.'), isNull);
      expect(LocalIntentClassifier.classify('Got no headache.'), isNull);

      const energyReport = 'feeling energetic';
      expect(LocalIntentClassifier.classify(energyReport), UserIntent.symptomAnalysis);
      final energyResult = useCase.call(
        'That sounds good. [GUTGOOD_DATA]{"symptoms":[{"symptom":"Energetic"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
        userText: energyReport,
        isFinal: true,
      );
      expect(energyResult.symptoms.single.symptom, 'Energetic');
      expect(energyResult.symptoms.single.provenance, RecordProvenance.aiExtracted);

      const sleepyReport = 'feeling sleepy';
      expect(LocalIntentClassifier.classify(sleepyReport), UserIntent.symptomAnalysis);
      final sleepyResult = useCase.call(
        'I\'m sorry you\'re feeling tired. [GUTGOOD_DATA]{"symptoms":[{"symptom":"Fatigue"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
        userText: sleepyReport,
        isFinal: true,
      );
      expect(sleepyResult.symptoms.single.symptom, 'Fatigue');
      expect(sleepyResult.symptoms.single.provenance, RecordProvenance.aiExtracted);
    });

    test('parses every distinct symptom returned by AI for a multi-symptom report', () {
      const report = "I've had bloating, gas, nausea, cramps, heartburn, indigestion, constipation, diarrhea, abdominal pain, headaches, migraines, cravings, low energy and restless sleep";
      expect(LocalIntentClassifier.classify(report), UserIntent.symptomAnalysis);
      final result = useCase.call(
        'Noted. [GUTGOOD_DATA]{"symptoms":[{"symptom":"Bloating"},{"symptom":"Gas"},{"symptom":"Nausea"},{"symptom":"Cramps"},{"symptom":"Heartburn"},{"symptom":"Indigestion"},{"symptom":"Constipation"},{"symptom":"Diarrhea"},{"symptom":"Abdominal Pain"},{"symptom":"Headache"},{"symptom":"Migraine"},{"symptom":"Cravings"},{"symptom":"Fatigue"},{"symptom":"Sleep Shift"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
        userText: report,
        isFinal: true,
      );
      expect(result.symptoms.map((item) => item.symptom).toList(), [
        'Bloating',
        'Gas',
        'Nausea',
        'Cramps',
        'Heartburn',
        'Indigestion',
        'Constipation',
        'Diarrhea',
        'Abdominal Pain',
        'Headache',
        'Migraine',
        'Cravings',
        'Fatigue',
        'Sleep Shift',
      ]);
      expect(result.symptoms.every((item) => item.provenance == RecordProvenance.aiExtracted), isTrue);
    });

    test('parses multi-system symptoms and details extracted by AI', () {
      const report = "I'm dizzy, my joints ache, I've been coughing, I feel nauseous, and I have a rash";
      final result = useCase.call(
        'I hear you. [GUTGOOD_DATA]{"symptoms":[{"symptom":"Dizziness","severity":5,"duration":"since this morning","notes":"after standing up"},{"symptom":"Joint Pain"},{"symptom":"Cough"},{"symptom":"Nausea"},{"symptom":"Rash"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
        userText: report,
        isFinal: true,
      );

      expect(result.symptoms.map((item) => item.symptom).toList(), ['Dizziness', 'Joint Pain', 'Cough', 'Nausea', 'Rash']);
      expect(result.symptoms.every((item) => item.provenance == RecordProvenance.aiExtracted), isTrue);
      expect(result.symptoms.first.severity, 5);
      expect(result.symptoms.first.duration, 'since this morning');
      expect(result.symptoms.first.originalMessage, report);
    });

    test('persists an actual symptom contained in a question only when AI confirms it', () {
      for (final question in ['Why am I so bloated?', 'Why am I feeling bloated?']) {
        final result = useCase.call(
          'Here are some possible associations. [GUTGOOD_DATA]{"symptoms":[{"symptom":"Bloating"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
          userText: question,
          isFinal: true,
        );
        expect(LocalIntentClassifier.classify(question), UserIntent.symptomAnalysis);
        expect(result.symptoms.single.symptom, 'Bloating');
        expect(result.symptoms.single.provenance, RecordProvenance.aiExtracted);
      }
    });

    test('keeps AI-extracted details and exact original message', () {
      const response =
          '[GUTGOOD_DATA]{"symptoms":[{"symptom":"Fatigue","severity":4,"energyLevel":2,"duration":"about two hours","time":"2026-10-23T11:30:00Z","mood":"low","notes":"after lunch"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]';
      final result = useCase.call(response, userText: 'I feel tired', isFinal: true);
      expect(result.symptoms, hasLength(1));
      expect(result.symptoms.single.provenance, RecordProvenance.aiExtracted);
      expect(result.symptoms.single.severity, 4);
      expect(result.symptoms.single.energyLevel, 2);
      expect(result.symptoms.single.duration, 'about two hours');
      expect(result.symptoms.single.mood, 'low');
      expect(result.symptoms.single.notes, 'after lunch');
      expect(result.symptoms.single.originalMessage, 'I feel tired');
      expect(result.symptoms.single.toMap()['energyLevel'], 2);
    });

    test('deduplicates repeated AI symptom names within one response', () {
      const response = '[GUTGOOD_DATA]{"symptoms":[{"symptom":"Headache"},{"symptom":" headache! "},{"symptom":"Nausea"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]';
      final result = useCase.call(response, userText: 'I have a headache and nausea', isFinal: true);
      expect(result.symptoms.map((item) => item.symptom), ['Headache', 'Nausea']);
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

    test('J-4 stamps AI-extracted symptom records', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]{"symptoms":[{"symptom":"Bloating"}],"metadata":{"confidence":0.95,"requiresPersistence":true}}[/GUTGOOD_DATA]',
        userText: 'I am feeling bloated',
        isFinal: true,
        promptVersion: AiVersions.chatPromptVersion,
        servedModel: 'gpt-test',
      );

      expect(result.symptoms.single.symptom, 'Bloating');
      expect(result.symptoms.single.provenance, RecordProvenance.aiExtracted);
      expect(result.symptoms.single.originalMessage, 'I am feeling bloated');
      expect(result.symptoms.single.promptVersion, AiVersions.chatPromptVersion);
      expect(result.symptoms.single.model, 'gpt-test');
    });

    test('swaps are trimmed to exactly 4 cards', () {
      const text =
          'Here you go [GUTGOOD_DATA]{"swaps": [{"title": "A", "subtitle": "s", "imageKeyword": "a", "tag": "T"}, {"title": "B", "subtitle": "s", "imageKeyword": "b", "tag": "T"}, {"title": "C", "subtitle": "s", "imageKeyword": "c", "tag": "T"}, {"title": "D", "subtitle": "s", "imageKeyword": "d", "tag": "T"}]}[/GUTGOOD_DATA]';

      final result = useCase.call(text, isFinal: true);

      expect(result.swaps.map((s) => s.title).toList(), ['A', 'B', 'C', 'D']);
    });

    test('broad dessert categories do not filter swaps for sugar sensitivity', () {
      final swaps = [
        {
          'name': 'Frozen Yogurt',
          'reason': 'A chilled alternative.',
          'category': 'dessert',
          'benefitTags': ['Lower Sugar'],
        },
        {
          'name': 'Banana Nice Cream',
          'reason': 'A fruit-based frozen option.',
          'category': 'dessert',
          'benefitTags': ['Naturally Sweet'],
        },
        {
          'name': 'Sorbet',
          'reason': 'A fruit-based frozen option.',
          'category': 'dessert',
          'benefitTags': ['Fruit-Based'],
        },
        {
          'name': 'Coconut Milk Ice Cream',
          'reason': 'A dairy-free frozen option.',
          'category': 'dessert',
          'benefitTags': ['Lower Sugar'],
        },
      ];

      final result = useCase.call('[GUTGOOD_DATA]${jsonEncode({'swaps': swaps})}[/GUTGOOD_DATA]', userSensitivities: const ['sugar'], isFinal: true);

      expect(result.swaps.map((swap) => swap.title).toList(), ['Frozen Yogurt', 'Banana Nice Cream', 'Sorbet', 'Coconut Milk Ice Cream']);
    });

    test('free-from swap labels stay visible while a real sensitivity match is filtered', () {
      final swaps = [
        {
          'name': 'Banana Nice Cream',
          'reason': 'A fruit-based frozen option.',
          'category': 'dessert',
          'benefitTags': ['Dairy-Free', 'No Added Sugar'],
        },
        {
          'name': 'Peanut-Free Berry Bites',
          'reason': 'A berry-based snack.',
          'category': 'snack',
          'benefitTags': ['Peanut-Free'],
        },
        {
          'name': 'Sesame-Free Rice Crackers',
          'reason': 'A crisp snack option.',
          'category': 'snack',
          'benefitTags': ['Sesame-Free'],
        },
        {
          'name': 'Wheat Noodles',
          'reason': 'A noodle alternative.',
          'category': 'noodles',
          'benefitTags': ['Whole Grain'],
        },
      ];

      final result = useCase.call('[GUTGOOD_DATA]${jsonEncode({'swaps': swaps})}[/GUTGOOD_DATA]', userSensitivities: const ['dairy', 'sugar', 'peanuts', 'sesame', 'gluten'], isFinal: true);

      expect(result.swaps.map((swap) => swap.title).toList(), ['Banana Nice Cream', 'Peanut-Free Berry Bites', 'Sesame-Free Rice Crackers']);
      expect(result.metadata['sensitivityFilteredSwapCount'], 1);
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
          nutrition: SwapNutrition(calories: 164, protein: '4 g', basis: 'per 100 g'),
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

    test('preserves food-grounded cycle insights like protein-rich taco energy claims', () {
      final result = useCase.call(
        '[GUTGOOD_DATA]${jsonEncode({
          'image_mode': 'FOOD',
          'scan': {
            'productName': 'Tacos with beef and toppings',
            'category': 'meal',
            'foodType': 'Tacos',
            'score': 85,
            'time': '2026-11-05T12:38:23Z',
            'cycleInsight': {'phase': 'Ovulatory Phase', 'description': 'Protein-rich meals like these tacos can support energy needs during this phase.', 'tags': []},
          },
        })}[/GUTGOOD_DATA]',
        isFinal: true,
        cyclePhase: 'Ovulatory Phase',
      );

      final scan = result.scan!;
      expect(scan.cycleInsight, isNotNull);
      expect(scan.cycleInsight!.phase, 'Ovulatory Phase');
      expect(scan.cycleInsight!.description, 'Protein-rich meals like these tacos can support energy needs during this phase.');
    });
  });
}
