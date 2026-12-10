import 'dart:convert';
import 'dart:typed_data';

import 'package:gutgood/core/ai/classification/ai_classifier_service.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/services/streak_service.dart';
import 'package:gutgood/core/utils/ai_display_text.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/narrative_text.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/logs/data/services/domain_event_persister.dart';
import 'package:gutgood/features/scanner/data/services/scanner_score_service.dart';
import 'package:gutgood/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:gutgood/infrastructure/open_food_facts/off_service.dart';
import 'package:uuid/uuid.dart';

class ScannerRepositoryImpl implements ScannerRepository {
  ScannerRepositoryImpl({
    required OffService offService,
    required AiClient aiService,
    required AiClassifierService aiClassifierService,
    required ChatFirestoreService chatFirestoreService,
    required HistoryFirestoreService historyFirestoreService,
    // ignore: avoid_unused_constructor_parameters
    NotificationService? notificationService,
    required AppStateService appStateService,
    required AnalyticsService analyticsService,
    required StreakService streakService,
    required ProcessChatTagUseCase processChatTagUseCase,
    required DomainEventPersister eventPersister,
    ScannerScoreService? scoreService,
  }) : _offService = offService,
       _aiService = aiService,
       _aiClassifierService = aiClassifierService,
       _chatFirestoreService = chatFirestoreService,
       _historyFirestoreService = historyFirestoreService,
       _appStateService = appStateService,
       _analyticsService = analyticsService,
       _streakService = streakService,
       _processChatTagUseCase = processChatTagUseCase,
       _persister = eventPersister,
       _scoreService = scoreService ?? const ScannerScoreService();
  final OffService _offService;
  final AiClient _aiService;
  final AiClassifierService _aiClassifierService;
  final ChatFirestoreService _chatFirestoreService;
  final HistoryFirestoreService _historyFirestoreService;
  final AppStateService _appStateService;
  final AnalyticsService _analyticsService;
  final StreakService _streakService;
  final ProcessChatTagUseCase _processChatTagUseCase;
  final DomainEventPersister _persister;
  final ScannerScoreService _scoreService;

  String _foodTypeFromProduct(OffProduct product) {
    final category = product.category?.trim();
    if (category?.isNotEmpty == true) return category!;

    final tag = product.categoryTag?.trim();
    if (tag == null || tag.isEmpty) return '';
    final normalized = tag.replaceFirst(RegExp('^[a-z]{2,3}:'), '').replaceAll(RegExp('[-_]+'), ' ').trim();
    return normalized.split(RegExp(r'\s+')).map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}').join(' ');
  }

  /// Uses the exact OFF-backed breakdown shown in the barcode preview.
  /// AI-extracted additive fields are excluded from the score and persisted
  /// structured barcode details because they are not verified label data.
  ScanResult _applyCanonicalBarcodeScore(ScanResult scan, OffProduct product) {
    final breakdown = product.yukaBreakdown;
    final trustedAdditives = product.additives ?? const <String>[];
    final scoreAvailable = breakdown.scoreAvailable || scan.scoreAvailable;
    final score = breakdown.scoreAvailable ? breakdown.score : scan.score;

    return scan.copyWith(
      score: score,
      scoreAvailable: scoreAvailable,
      scoreEstimated: breakdown.scoreAvailable ? breakdown.scoreEstimated : scan.scoreEstimated,
      impactType: !scoreAvailable
          ? ImpactType.neutral
          : score >= 70
          ? ImpactType.positive
          : score >= 30
          ? ImpactType.neutral
          : ImpactType.negative,
      impact: breakdown.explanation.trim().isNotEmpty ? breakdown.explanation : scan.impact,
      category: 'food',
      foodType: _foodTypeFromProduct(product),
      additives: trustedAdditives.join(', '),
      additiveItems: trustedAdditives,
      additiveDataReliable: product.additiveDataReliable,
      isOrganic: product.isOrganic ?? false,
    );
  }

  Map<String, dynamic> _productFactsForAi(OffProduct product) {
    final ingredientsText = product.ingredientsText?.trim();
    final facts =
        <String, dynamic>{
          'productName': product.productName,
          'brand': product.brand,
          'barcode': product.barcode,
          'category': 'food',
          'foodType': _foodTypeFromProduct(product),
          'categoryTag': product.categoryTag,
          'quantity': product.quantity,
          'servingSize': product.servingSize,
          'nutrientDataPer': product.nutrientDataPer,
          'nutriscore': product.nutriscore,
          'nutriscoreScore': product.nutriscoreScore,
          'novaGroup': product.novaGroup,
          'isOrganic': product.isOrganic,
          'ingredientsText': ingredientsText?.substring(0, ingredientsText.length > 2500 ? 2500 : ingredientsText.length),
          'ingredients': product.ingredients?.take(15).toList(),
          'ingredientsDetail': product.ingredientsDetail?.take(15).map((ingredient) => ingredient.toMap()).toList(),
          'additivesCount': product.additivesCount,
          'additives': product.additives?.take(20).toList(),
          'additiveDataReliable': product.additiveDataReliable,
          'allergens': product.allergens?.take(15).toList(),
          'allergensText': product.allergensText,
          'tracesTags': product.tracesTags?.take(15).toList(),
          'labels': product.labels?.take(20).toList(),
          'nutrients': product.nutrients?.toMap(),
          'servingNutrients': product.servingNutrients?.toMap(),
          'nutrientLevels': product.nutrientLevels?.toMap(),
          'ingredientAnalysisVegan': product.ingredientAnalysisVegan,
          'ingredientAnalysisVegetarian': product.ingredientAnalysisVegetarian,
          'ingredientAnalysisPalmOilFree': product.ingredientAnalysisPalmOilFree,
        }..removeWhere((_, value) {
          if (value == null) return true;
          if (value is String) return value.trim().isEmpty;
          if (value is Iterable) return value.isEmpty;
          return false;
        });
    return facts;
  }

  @override
  Future<OffProduct?> getProductByBarcode(String barcode) async => _offService.getProduct(barcode);

  @override
  Future<bool> savePersonalizedInsightRequest(ChatMessage message) async {
    final messageId = await _chatFirestoreService.saveMessage(message);
    if (messageId == null) return false;
    _appStateService.notifyChatUpdated();
    return true;
  }

  @override
  Future<ScanResult?> getCachedBarcodeScan({required String barcode, required List<String> sensitivities, String? requestId, DateTime? profileUpdatedAt}) async {
    if (barcode.isEmpty) return null;
    ScanResult? cached;
    try {
      cached = await _historyFirestoreService.getLatestScanByBarcode(barcode);
    } catch (e) {
      AppLogger.error('ScannerRepository: barcode cache lookup failed', error: e);
      return null;
    }
    if (cached == null) return null;
    if (cached.promptVersion != AiVersions.barcodePromptVersion) return null;
    if (DateTime.now().difference(cached.createdAt) > ScannerRepository.barcodeCacheMaxAge) {
      AppLogger.ai('ScannerRepository: barcode cache stale for $barcode — running full analysis');
      return null;
    }
    if (profileUpdatedAt != null && profileUpdatedAt.isAfter(cached.createdAt)) {
      AppLogger.ai('ScannerRepository: barcode cache invalidated because profile was updated at $profileUpdatedAt (cached: ${cached.createdAt})');
      return null;
    }

    late final String turnId;
    late final String stableScanId;
    late final ScanResult view;
    try {
      // The stored barcode rating was computed from Open Food Facts. Keep it
      // as-is on cache hits; re-scoring AI-enriched scan fields could change
      // the score for the same product.
      final cachedScan = cached;
      turnId = requestId?.trim().isNotEmpty == true ? requestId!.trim() : const Uuid().v4();
      // A cache hit is a new scan, but it must be confirmed before it counts
      // as a consumed meal. Keep IDs stable across retries from this sheet.
      stableScanId = '${turnId}_scan';
      final scoredScan = _scoreService.applyEngineScore(cachedScan, refreshExplanation: true);
      view = scoredScan.copyWith(
        flaggedIngredients: _scoreService.reflagWithSensitivities(scoredScan, sensitivities),
        scanId: stableScanId,
        chatMessageId: turnId,
        source: cachedScan.source ?? 'barcode_cache',
        createdAt: DateTime.now(),
        clearConsumed: true,
      );
    } catch (e) {
      AppLogger.error('ScannerRepository: cached barcode analysis could not be prepared; running full analysis', error: e);
      return null;
    }

    try {
      final didPersistScan = await _historyFirestoreService.trySaveToScanHistory(view, userImageUrl: view.userImageUrl, scanId: stableScanId);
      if (!didPersistScan) {
        AppLogger.warning('ScannerRepository: cached scan history write failed; continuing with chat response');
      }
    } catch (e) {
      AppLogger.warning('ScannerRepository: cached scan history write failed; continuing with chat response', error: e);
    }

    try {
      await _chatFirestoreService.saveMessage(
        ChatMessage(
          localId: turnId,
          role: 'ai',
          text: 'Welcome back — **${view.productName}**, from your scan history with a fresh analysis ✨${view.scoreAvailable ? '\n\n${NarrativeText.ratingLine(view.score)}' : ''}',
          scanData: view,
          imageUrl: view.displayImageUrl,
          source: view.source,
          createdAt: DateTime.now(),
        ),
      );
      _appStateService.notifyChatUpdated();
    } catch (e) {
      AppLogger.warning('ScannerRepository: cached scan chat write failed', error: e);
    }
    try {
      await _analyticsService.logEvent(name: 'scan_performed', parameters: {'source': 'barcode_cache', 'product_name': view.productName, if (view.scoreAvailable) 'score': view.score});
    } catch (e) {
      AppLogger.warning('ScannerRepository: cached scan analytics write failed', error: e);
    }
    AppLogger.ai('ScannerRepository: barcode cache HIT for ${view.productName} — skipped OFF + AI');
    return view;
  }

  @override
  Future<ScanResult?> getCachedImageScan({required String photoHash, required List<String> sensitivities, String? requestId, DateTime? profileUpdatedAt}) async {
    if (photoHash.isEmpty) return null;
    ScanResult? cached;
    try {
      cached = await _historyFirestoreService.getLatestScanByImageHash(photoHash);
    } catch (e) {
      AppLogger.error('ScannerRepository: image cache lookup failed', error: e);
      return null;
    }
    if (cached == null) return null;
    if (cached.promptVersion != AiVersions.visionPromptVersion) return null;
    if (DateTime.now().difference(cached.createdAt) > ScannerRepository.barcodeCacheMaxAge) {
      AppLogger.ai('ScannerRepository: image cache stale for $photoHash — running full analysis');
      return null;
    }
    if (profileUpdatedAt != null && profileUpdatedAt.isAfter(cached.createdAt)) {
      AppLogger.ai('ScannerRepository: image cache invalidated because profile was updated at $profileUpdatedAt (cached: ${cached.createdAt})');
      return null;
    }

    late final String turnId;
    late final String stableScanId;
    late final ScanResult view;
    try {
      final cachedScan = cached;
      turnId = requestId?.trim().isNotEmpty == true ? requestId!.trim() : const Uuid().v4();
      stableScanId = '${turnId}_scan';
      final scoredScan = _scoreService.applyEngineScore(cachedScan, deferToModelWhenNoData: true, refreshExplanation: true);
      view = scoredScan.copyWith(
        flaggedIngredients: _scoreService.reflagWithSensitivities(scoredScan, sensitivities),
        scanId: stableScanId,
        chatMessageId: turnId,
        source: cachedScan.source ?? 'vision_cache',
        createdAt: DateTime.now(),
        clearConsumed: true,
      );
    } catch (e) {
      AppLogger.error('ScannerRepository: cached image analysis could not be prepared; running full analysis', error: e);
      return null;
    }

    try {
      final didPersistScan = await _historyFirestoreService.trySaveToScanHistory(view, userImageUrl: view.userImageUrl, scanId: stableScanId);
      if (!didPersistScan) {
        AppLogger.warning('ScannerRepository: cached image scan history write failed; continuing with chat response');
      }
    } catch (e) {
      AppLogger.warning('ScannerRepository: cached image scan history write failed; continuing with chat response', error: e);
    }

    try {
      await _chatFirestoreService.saveMessage(
        ChatMessage(
          localId: turnId,
          role: 'ai',
          text: 'Welcome back — **${view.productName}**, from your scan history with a fresh analysis ✨${view.scoreAvailable ? '\n\n${NarrativeText.ratingLine(view.score)}' : ''}',
          scanData: view,
          imageUrl: view.displayImageUrl,
          source: view.source,
          createdAt: DateTime.now(),
        ),
      );
      _appStateService.notifyChatUpdated();
    } catch (e) {
      AppLogger.warning('ScannerRepository: cached image scan chat write failed', error: e);
    }
    try {
      await _analyticsService.logEvent(name: 'scan_performed', parameters: {'source': 'vision_cache', 'product_name': view.productName, if (view.scoreAvailable) 'score': view.score});
    } catch (e) {
      AppLogger.warning('ScannerRepository: cached image scan analytics write failed', error: e);
    }
    AppLogger.ai('ScannerRepository: image cache HIT for $photoHash (${view.productName})');
    return view;
  }

  @override
  Future<AiAnalysisResult> analyzeProductWithAi({
    required OffProduct product,
    required List<String> sensitivities,
    required String cyclePhase,
    UserProfile? profile,
    String? historySummary,
    List<OffProduct>? alternatives,
  }) async {
    var alternativesText = '';
    if (alternatives != null && alternatives.isNotEmpty) {
      final productAlternatives = alternatives
          .take(5)
          .map((alternative) => {'name': alternative.productName, 'brand': alternative.brand, 'barcode': alternative.barcode, 'imageUrl': alternative.imageUrl, 'nutriscore': alternative.nutriscore})
          .toList();
      alternativesText = '\n\nREAL PRODUCT ALTERNATIVES FROM DATABASE: ${jsonEncode(productAlternatives)}';
    }

    // Keep the model request focused on label facts it can analyze. Full OFF
    // records also contain image URLs, state tags, detail-page tables, and
    // other fields that add tokens without improving the personalized insight.
    final productMap = _productFactsForAi(product);

    final prompt = '${Prompts.productAnalysisPrompt(productData: productMap, historySummary: historySummary, profile: profile)}$alternativesText';

    final systemInstruction = Prompts.barcodeAnalysisSystemInstruction(
      displayName: profile?.displayName,
      goals: profile?.goals,
      sensitivities: profile?.sensitivities ?? sensitivities,
      lifestyle: profile?.lifestyle,
      cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
      cyclePhase: cyclePhase,
      aiPreferences: profile?.aiPrefs,
      gutScore: profile?.gutScore,
      streak: profile?.streak,
    );
    final aiResultStr = await _aiService.generateContent(prompt: prompt, systemInstruction: systemInstruction, usageType: 'scan', mode: 'plain', promptVersion: AiVersions.barcodePromptVersion);

    // Catalog facts enrich selected recommendations without filling a quota.
    final fallbackSwaps = (alternatives ?? const <OffProduct>[]).map((product) => product.toSwap()).toList();

    AiAnalysisResult parseResponse(String response) {
      try {
        return _processChatTagUseCase(
          response,
          source: 'barcode',
          cyclePhase: cyclePhase,
          userSensitivities: sensitivities,
          promptVersion: _aiService.lastPromptVersion ?? AiVersions.barcodePromptVersion,
          servedModel: _aiService.lastServedModel,
          fallbackSwaps: fallbackSwaps,
        );
      } catch (e, st) {
        // Keep a usable narrative if malformed structured data trips parsing;
        // the retry below gets another chance to return a valid scan object.
        AppLogger.warning('ScannerRepository: could not parse barcode response payload', error: e, stackTrace: st);
        return AiAnalysisResult(text: stripAiStructuredDataForDisplay(response));
      }
    }

    var result = parseResponse(aiResultStr);

    bool hasUsableNarrative(AiAnalysisResult candidate) {
      final narrative = candidate.text.trim();
      return narrative.length >= 40 &&
          !narrative.startsWith('{') &&
          !RegExp(r'\b(unauthenticated|resource exhausted|internal server error|bad gateway|service unavailable|unable to analyze|could not analyze)\b', caseSensitive: false).hasMatch(narrative);
    }

    // A good narrative is enough to render the insight; the structured scan
    // shell can be grounded in OFF below. Avoid paying for a second full model
    // round trip just to repair JSON the user never sees.
    if (result.scan == null && !hasUsableNarrative(result)) {
      try {
        AppLogger.ai('ScannerRepository: retrying barcode analysis because the scan payload was missing or malformed');
        final retryText = await _aiService.generateContent(
          prompt:
              '$prompt\n\nThe previous response did not include a valid structured scan payload. Recreate the complete response in the required format, with exactly one valid [GUTGOOD_DATA] block containing a fully populated scan object. Preserve your product analysis, use only the supplied product facts, and do not invent missing label values.',
          systemInstruction: systemInstruction,
          usageType: 'scan',
          mode: 'plain',
          promptVersion: AiVersions.barcodePromptVersion,
        );
        result = parseResponse(retryText);
      } catch (error) {
        AppLogger.warning('ScannerRepository: barcode payload retry failed', error: error);
      }
    }

    // Occasionally the model returns a useful explanation but omits or
    // corrupts its structured data block. Keep that explanation and build the
    // report shell from Open Food Facts, rather than leaving the user with
    // repeated request bubbles and no result. Numeric score availability is
    // still determined only by the existing deterministic evidence engine.
    if (result.scan == null && hasUsableNarrative(result)) {
      final fallbackScore = product.gutScore;
      final fallbackImpact = product.yukaBreakdown.explanation.trim();
      final fallbackScan = ScanResult(
        productName: product.productName,
        brand: product.brand ?? '',
        score: fallbackScore ?? 0,
        scoreAvailable: fallbackScore != null,
        scoreEstimated: product.gutScoreEstimated,
        impactType: fallbackScore == null
            ? ImpactType.neutral
            : fallbackScore >= 70
            ? ImpactType.positive
            : fallbackScore < 40
            ? ImpactType.negative
            : ImpactType.neutral,
        impact: fallbackImpact.isNotEmpty ? fallbackImpact : 'Analysis based on the available product label data.',
        category: 'food',
        foodType: _foodTypeFromProduct(product),
        imageUrl: product.imageUrl,
        nutriscore: product.nutriscore,
        nutriscoreScore: product.nutriscoreScore,
        novaGroup: product.novaGroup?.toString(),
        isOrganic: product.isOrganic,
        allergens: product.allergens?.join(', ') ?? product.allergensText,
        additives: product.additives?.join(', '),
        additiveItems: product.additives ?? const [],
        additiveDataReliable: product.additiveDataReliable,
        nutrients: product.nutrients,
        nutrientLevels: product.nutrientLevels,
        impacts: product.impacts ?? const [],
        barcode: product.barcode,
        source: 'barcode',
        createdAt: DateTime.now(),
        promptVersion: _aiService.lastPromptVersion ?? AiVersions.barcodePromptVersion,
        model: _aiService.lastServedModel,
      );
      result = result.copyWith(scan: fallbackScan);
      AppLogger.warning('ScannerRepository: using OFF-grounded report because the AI payload was missing');
    }

    final initialMetricIssues = ProcessChatTagUseCase.scanMetricIssues(result);
    if (result.scan != null && initialMetricIssues.isNotEmpty) {
      try {
        AppLogger.ai('ScannerRepository: repairing missing barcode scan metrics: ${initialMetricIssues.join(', ')}');
        final retryText = await _aiService.generateContent(
          prompt: '$prompt\n\n${SchemaDefinitions.scanMetricsRetryInstruction}',
          systemInstruction: systemInstruction,
          usageType: 'scan',
          mode: 'plain',
          promptVersion: AiVersions.barcodePromptVersion,
        );
        final repaired = parseResponse(retryText);
        if (ProcessChatTagUseCase.scanMetricIssues(repaired).isEmpty) {
          result = repaired;
        } else {
          AppLogger.warning('ScannerRepository: barcode metric repair still omitted required fields');
        }
      } catch (error) {
        AppLogger.warning('ScannerRepository: barcode metric repair failed; keeping the first response', error: error);
      }
    }

    if (result.scan != null) {
      final scan = result.scan!;
      final trustedAdditives = product.additives ?? const <String>[];
      final productBackedScan = scan.copyWith(
        barcode: product.barcode,
        imageUrl: product.imageUrl,
        category: 'food',
        foodType: _foodTypeFromProduct(product),
        additives: trustedAdditives.join(', '),
        additiveItems: trustedAdditives,
        additiveDataReliable: product.additiveDataReliable,
        nutriscore: product.nutriscore,
        nutriscoreScore: product.nutriscoreScore,
        novaGroup: product.novaGroup?.toString(),
        isOrganic: product.isOrganic ?? false,
        nutrients: product.nutrients,
        nutrientLevels: product.nutrientLevels,
        createdAt: DateTime.now(),
      );
      var updatedScan = _applyCanonicalBarcodeScore(productBackedScan, product);

      // Retry only when OFF returned no usable product evidence. If partial
      // label facts exist, an AI estimate must not fill the missing nutrition.
      if (!updatedScan.scoreAvailable && !product.hasPackagedProductEvidence) {
        try {
          AppLogger.ai('ScannerRepository: retrying barcode analysis because no supported score was returned');
          final retryText = await _aiService.generateContent(
            prompt: '$prompt\n\n${SchemaDefinitions.scoreRetryInstruction}',
            systemInstruction: systemInstruction,
            usageType: 'scan',
            mode: 'plain',
            promptVersion: AiVersions.barcodePromptVersion,
          );
          final retried = _processChatTagUseCase(
            retryText,
            source: 'barcode',
            cyclePhase: cyclePhase,
            userSensitivities: sensitivities,
            promptVersion: _aiService.lastPromptVersion ?? AiVersions.barcodePromptVersion,
            servedModel: _aiService.lastServedModel,
            fallbackSwaps: fallbackSwaps,
          );
          final retryScan = retried.scan;
          if (retryScan != null) {
            final retryProductBackedScan = retryScan.copyWith(
              barcode: product.barcode,
              imageUrl: product.imageUrl,
              category: 'food',
              foodType: _foodTypeFromProduct(product),
              additives: trustedAdditives.join(', '),
              additiveItems: trustedAdditives,
              additiveDataReliable: product.additiveDataReliable,
              nutriscore: product.nutriscore,
              nutriscoreScore: product.nutriscoreScore,
              novaGroup: product.novaGroup?.toString(),
              isOrganic: product.isOrganic ?? false,
              nutrients: product.nutrients,
              nutrientLevels: product.nutrientLevels,
              createdAt: DateTime.now(),
            );
            final retryUpdated = _applyCanonicalBarcodeScore(retryProductBackedScan, product);
            result = retried;
            updatedScan = retryUpdated;
          }
        } catch (error) {
          // The original analysis still remains available with its score
          // explicitly marked unavailable; a retry failure never becomes 0.
          AppLogger.warning('ScannerRepository: barcode score retry failed', error: error);
        }
      }

      try {
        await _analyticsService.logEvent(
          name: 'scan_performed',
          parameters: {'source': 'barcode', 'product_name': updatedScan.productName, if (updatedScan.scoreAvailable) 'score': updatedScan.score},
        );
      } catch (e) {
        // Analytics is secondary to returning the completed analysis.
        AppLogger.warning('ScannerRepository: barcode analytics write failed', error: e);
      }
      return result.copyWith(scan: updatedScan);
    }

    throw Exception('ScannerRepository: Could not parse AI barcode analysis result');
  }

  @override
  Future<AiAnalysisResult> analyzeImageWithAi({
    required Uint8List imageBytes,
    required String mode,
    required List<String> sensitivities,
    required String cyclePhase,
    UserProfile? profile,
    String? historySummary,
    String? userText,
  }) async {
    // K-3: the UI entry point wins — a dedicated scanner mode already knows what
    // the bytes are, so the classifier skips its vision round-trip (the old
    // "visual content wins" behavior doubled vision bytes on every scan).
    // Unknown modes still fall back to full vision classification inside.
    final classification = await _aiClassifierService.classifyImage(imageBytes: imageBytes, userText: userText, modeHint: mode);

    final userPrompt = (userText != null && userText.trim().isNotEmpty)
        ? 'Analyze this image and user message: "$userText". Provide your full analysis followed by the [GUTGOOD_DATA] block. Intent: ${classification.intent}'
        : 'Analyze this image and provide your full analysis followed by the [GUTGOOD_DATA] block. Intent: ${classification.intent}';

    final systemInstruction = Prompts.visionAnalysisSystemInstruction(
      mode: classification.imageMode,
      displayName: profile?.displayName,
      goals: profile?.goals,
      sensitivities: profile?.sensitivities ?? sensitivities,
      lifestyle: profile?.lifestyle,
      cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
      cyclePhase: cyclePhase,
      aiPreferences: profile?.aiPrefs,
      gutScore: profile?.gutScore,
      streak: profile?.streak,
      historySummary: historySummary,
    );
    final aiResultStr = await _aiService.generateContent(
      imageBytes: imageBytes,
      systemInstruction: systemInstruction,
      prompt: userPrompt,
      usageType: 'scan',
      mode: 'plain',
      promptVersion: AiVersions.visionPromptVersion,
    );

    var result = _processChatTagUseCase(
      aiResultStr,
      userText: userText,
      source: classification.imageMode,
      cyclePhase: cyclePhase,
      userSensitivities: sensitivities,
      promptVersion: _aiService.lastPromptVersion ?? AiVersions.visionPromptVersion,
      servedModel: _aiService.lastServedModel,
    );

    final detectedMode = (result.imageMode ?? result.scan?.category ?? '').toUpperCase();
    final isLabelOrMenuResult = detectedMode.contains('LABEL') || detectedMode.contains('MENU') || detectedMode.contains('INGREDIENT');
    if (isLabelOrMenuResult && (classification.imageMode == ImageMode.food || classification.imageMode == ImageMode.unknown)) {
      final actualMode = (detectedMode.contains('MENU') || result.scan?.category == 'menu') ? ImageMode.restaurantMenu : ImageMode.ingredientsLabel;
      AppLogger.ai('ScannerRepository: image mode mismatch (hinted: ${classification.imageMode}, detected: $actualMode) — regenerating analysis with $actualMode prompt');
      final correctSystemInstruction = Prompts.visionAnalysisSystemInstruction(
        mode: actualMode,
        displayName: profile?.displayName,
        goals: profile?.goals,
        sensitivities: profile?.sensitivities ?? sensitivities,
        lifestyle: profile?.lifestyle,
        cycleSyncEnabled: profile?.cycleSyncEnabled ?? false,
        cyclePhase: cyclePhase,
        aiPreferences: profile?.aiPrefs,
        gutScore: profile?.gutScore,
        streak: profile?.streak,
        historySummary: historySummary,
      );
      final correctedText = await _aiService.generateContent(
        imageBytes: imageBytes,
        systemInstruction: correctSystemInstruction,
        prompt: userPrompt,
        usageType: 'scan',
        mode: 'plain',
        promptVersion: AiVersions.visionPromptVersion,
      );
      result = _processChatTagUseCase(
        correctedText,
        userText: userText,
        source: actualMode,
        cyclePhase: cyclePhase,
        userSensitivities: sensitivities,
        promptVersion: _aiService.lastPromptVersion ?? AiVersions.visionPromptVersion,
        servedModel: _aiService.lastServedModel,
      );
    }

    // The dedicated label scanner must leave a history record even when the
    // model follows the conversational label contract and omits its scan
    // object. Preserve the analysis text and captured image, but do not infer
    // a product name or any label facts that the model did not return.
    if (result.scan == null && classification.imageMode == ImageMode.ingredientsLabel && result.text.trim().isNotEmpty) {
      AppLogger.warning('ScannerRepository: label analysis omitted its structured scan; creating an unidentified label history record');
      result = result.copyWith(
        scan: ScanResult(
          productName: 'Unidentified product label',
          brand: '',
          category: 'label',
          score: 0,
          scoreAvailable: false,
          impactType: ImpactType.neutral,
          impact: result.text.trim(),
          summary: result.text.trim(),
          source: 'label',
          scanConfidence: result.confidence,
          scanVerdict: result.verdict,
          createdAt: DateTime.now(),
          nutritionEstimated: false,
        ),
      );
    }

    if (result.scan == null && classification.imageMode == ImageMode.restaurantMenu && result.text.trim().isNotEmpty) {
      MenuScanResult? menuDetails;
      final rawMenu = result.menu;
      if (rawMenu != null) {
        try {
          menuDetails = MenuScanResult.fromMap(rawMenu);
        } catch (error) {
          AppLogger.warning('ScannerRepository: invalid structured menu details; keeping the analysis text', error: error);
        }
      }
      final restaurantName = menuDetails?.restaurantName?.trim();
      final usableRestaurantName = restaurantName?.isNotEmpty == true ? restaurantName : null;
      AppLogger.warning('ScannerRepository: menu analysis omitted its structured scan; creating a menu history record');
      result = result.copyWith(
        scan: ScanResult(
          productName: usableRestaurantName ?? 'Restaurant menu',
          brand: usableRestaurantName ?? '',
          category: 'menu',
          score: 0,
          scoreAvailable: false,
          impactType: ImpactType.neutral,
          impact: result.text.trim(),
          summary: result.text.trim(),
          source: 'menu',
          scanConfidence: result.confidence,
          scanVerdict: result.verdict,
          createdAt: DateTime.now(),
          nutritionEstimated: false,
          menuDetails: menuDetails,
          rawData: {'analysisText': result.text.trim(), 'imageMode': classification.imageMode, 'menu': ?rawMenu},
        ),
      );
    }

    if (classification.imageMode == ImageMode.restaurantMenu && result.scan != null) {
      final scan = result.scan!;
      var menuDetails = scan.menuDetails;
      final rawMenu = result.menu;
      if (menuDetails == null && rawMenu != null) {
        try {
          menuDetails = MenuScanResult.fromMap(rawMenu);
        } catch (error) {
          AppLogger.warning('ScannerRepository: invalid structured menu details; keeping the analysis text', error: error);
        }
      }
      final restaurantName = menuDetails?.restaurantName?.trim();
      final usableRestaurantName = restaurantName?.isNotEmpty == true ? restaurantName : null;
      result = result.copyWith(
        clearMeal: true,
        scan: scan.copyWith(
          productName: usableRestaurantName ?? 'Restaurant menu',
          brand: usableRestaurantName ?? '',
          category: 'menu',
          score: 0,
          scoreAvailable: false,
          scoreEstimated: false,
          impactType: ImpactType.neutral,
          source: 'menu',
          summary: result.text.trim().isNotEmpty ? result.text.trim() : scan.summary,
          clearConsumed: true,
          menuDetails: menuDetails,
          rawData: {...?scan.rawData, 'analysisText': result.text.trim(), 'imageMode': classification.imageMode, 'menu': ?rawMenu},
        ),
      );
    }

    if (result.scan != null && (result.scan!.isLabelScan || result.scan!.isMenuScan)) {
      result = result.copyWith(clearMeal: true, scan: result.scan!.copyWith(clearConsumed: true, score: null, scoreAvailable: false));
    }

    // Keep the AI's food-photo score consistent with the score shown in chat.
    // Product/barcode scans continue to use the deterministic engine.
    final requiresGutGoodScore = classification.imageMode == ImageMode.food && UserIntent.requiresGutGoodScore(classification.intent);
    ScanResult? scoreVisionScan(ScanResult? scan) => scan == null
        ? null
        : (requiresGutGoodScore ? _scoreService.applyEngineScore(scan, deferToModelWhenNoData: true, refreshExplanation: true, onDiagnostic: AppLogger.ai) : scan.copyWith(scoreAvailable: false));

    var scoredVisionScan = scoreVisionScan(result.scan);
    final initialVisionMetricIssues = ProcessChatTagUseCase.scanMetricIssues(result);
    if (classification.imageMode == ImageMode.food && (initialVisionMetricIssues.isNotEmpty || (requiresGutGoodScore && (scoredVisionScan == null || !scoredVisionScan.scoreAvailable)))) {
      try {
        AppLogger.ai('ScannerRepository: repairing incomplete food-photo metrics: ${initialVisionMetricIssues.join(', ')}');
        final retryText = await _aiService.generateContent(
          imageBytes: imageBytes,
          systemInstruction: systemInstruction,
          prompt: '$userPrompt\n\n${SchemaDefinitions.scanMetricsRetryInstruction}',
          usageType: 'scan',
          mode: 'plain',
          promptVersion: AiVersions.visionPromptVersion,
        );
        final retried = _processChatTagUseCase(
          retryText,
          userText: userText,
          source: classification.imageMode,
          cyclePhase: cyclePhase,
          userSensitivities: sensitivities,
          promptVersion: _aiService.lastPromptVersion ?? AiVersions.visionPromptVersion,
          servedModel: _aiService.lastServedModel,
        );
        final retryScan = scoreVisionScan(retried.scan);
        final repairedMetricIssues = ProcessChatTagUseCase.scanMetricIssues(retried);
        if (retryScan != null && repairedMetricIssues.isEmpty) {
          final previousScan = scoredVisionScan;
          final repairedWithScore = retryScan.scoreAvailable || previousScan?.scoreAvailable != true
              ? retryScan
              : retryScan.copyWith(score: previousScan!.score, scoreAvailable: true, scoreEstimated: previousScan.scoreEstimated);
          result = retried.copyWith(scan: repairedWithScore);
          scoredVisionScan = repairedWithScore;
        } else if (retryScan?.scoreAvailable == true && scoredVisionScan?.scoreAvailable != true) {
          // Preserve the existing score-repair behavior if metric repair is
          // incomplete but the retry did recover a score.
          result = retried;
          scoredVisionScan = retryScan;
        }
      } catch (error) {
        AppLogger.warning('ScannerRepository: food-photo metric repair failed', error: error);
      }
    }
    if (scoredVisionScan != null) {
      final sensitivities = profile?.sensitivities ?? const <String>[];
      if (sensitivities.isNotEmpty) {
        scoredVisionScan = scoredVisionScan.copyWith(flaggedIngredients: _scoreService.reflagWithSensitivities(scoredVisionScan, sensitivities));
      }
      result = result.copyWith(scan: scoredVisionScan);
    }

    // Add classification info to result
    final finalResult = result.copyWith(imageMode: classification.imageMode, intent: classification.intent);

    if (finalResult.scan != null) {
      await _analyticsService.logEvent(
        name: 'scan_performed',
        parameters: {
          'source': 'vision',
          'detected_mode': classification.imageMode,
          'detected_intent': classification.intent,
          'product_name': finalResult.scan!.productName,
          if (finalResult.scan!.scoreAvailable) 'score': finalResult.scan!.score,
        },
      );
      return finalResult;
    } else {
      throw Exception('ScannerRepository: Could not parse AI vision result');
    }
  }

  @override
  Future<void> saveScanResult(AiAnalysisResult result, {String? userImageUrl, String? scanId}) async {
    final scan = result.scan;
    if (scan == null) return;

    AppLogger.info('ScannerRepository: Processing scan result persistence for: ${scan.productName}');
    final finalScanId = scanId ?? scan.scanId ?? const Uuid().v4();

    // P1-4: record writes go through the shared persister — the same
    // validation override and stable IDs as the chat path. Scan history is
    // saved now; a later chat response confirms whether it becomes a meal.
    final outcome = await _persister.persist(
      result,
      chatMessageId: finalScanId,
      imageUrl: userImageUrl,
      source: scan.source,
      // This method is reached only for a completed scanner result. The
      // upload may still be unavailable, but mode-specific label/menu
      // normalization must not depend on Storage succeeding first.
      hasAttachedImage: true,
    );
    final isLabelScan = (scan.category?.toLowerCase().contains('label') ?? false) || (scan.source?.toLowerCase().contains('label') ?? false);
    if (isLabelScan && !outcome.persistedScan) {
      throw StateError('The label scan could not be saved to History.');
    }
    final isMenuScan = (scan.category?.toLowerCase().contains('menu') ?? false) || (scan.source?.toLowerCase().contains('menu') ?? false);
    if (isMenuScan && !outcome.persistedScan) {
      throw StateError('The menu analysis could not be saved to History.');
    }

    final hydrated = outcome.result;
    final hydratedScan = hydrated.scan ?? scan;

    // 🚀 Consistent UX: Use the AI's actual conversational text in the chat bubble.
    // Bracket-emoji decorations are stripped and the final scan rating is spliced
    // under the greeting — the number matches the score gauge.
    final narrative = NarrativeText.sanitize(hydrated.text.isEmpty ? '' : hydrated.text);
    final bubbleText = narrative.isNotEmpty
        ? (hydratedScan.scoreAvailable ? NarrativeText.injectRating(narrative, hydratedScan.score) : NarrativeText.withoutRating(narrative))
        : 'I analyzed **${hydratedScan.productName}** for you. ✨${hydratedScan.scoreAvailable ? '\n\n${NarrativeText.ratingLine(hydratedScan.score)}' : '\n\nA GutGood Score could not be calculated from the available evidence.'}';

    final aiMsg = ChatMessage(
      localId: finalScanId,
      role: 'ai',
      text: bubbleText,
      scanData: hydratedScan,
      // Scanner-created chat bubbles render swaps from `swapData`; carrying
      // them only inside `scanData` leaves the scan result intact but hides
      // the swap cards in chat history.
      swapData: hydratedScan.swaps.isEmpty ? null : hydratedScan.swaps,
      isSwap: hydratedScan.swaps.isNotEmpty,
      imageUrl: hydratedScan.displayImageUrl ?? (hydratedScan.isBarcodeScan ? null : userImageUrl),
      symptomLogs: hydrated.symptoms,
      mealLogs: hydrated.meal != null ? [hydrated.meal!] : const [],
      source: scan.source,
      createdAt: DateTime.now(),
    );

    await _chatFirestoreService.saveMessage(aiMsg);
    try {
      await _streakService.markActivityToday();
    } catch (e) {
      // A local streak write must not make a completed report look failed.
      AppLogger.warning('ScannerRepository: streak update failed after completed scan', error: e);
    }
    AppLogger.info('ScannerRepository: Chat message saved and activity marked');

    _appStateService.notifyChatUpdated();
  }
}
