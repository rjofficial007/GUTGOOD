import 'dart:typed_data';

import 'package:gutgood/core/ai/classification/ai_classifier_service.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/prompts/schema_definitions.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/scoring/scoring.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/services/streak_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/narrative_text.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/logs/data/services/domain_event_persister.dart';
import 'package:gutgood/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:uuid/uuid.dart';

class ScannerRepositoryImpl implements ScannerRepository {
  ScannerRepositoryImpl({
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
  }) : _aiService = aiService,
       _aiClassifierService = aiClassifierService,
       _chatFirestoreService = chatFirestoreService,
       _historyFirestoreService = historyFirestoreService,
       _appStateService = appStateService,
       _analyticsService = analyticsService,
       _streakService = streakService,
       _processChatTagUseCase = processChatTagUseCase,
       _persister = eventPersister,
       _scoreService = scoreService ?? const ScannerScoreService();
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

  @override
  Future<bool> savePersonalizedInsightRequest(ChatMessage message) async {
    final messageId = await _chatFirestoreService.saveMessage(message);
    if (messageId == null) return false;
    _appStateService.notifyChatUpdated();
    return true;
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
    if (DateTime.now().difference(cached.createdAt) > ScannerRepository.imageCacheMaxAge) {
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
