import 'dart:convert';
import 'dart:typed_data';

import 'package:gutgood/core/ai/classification/local_intent_classifier.dart';
import 'package:gutgood/core/ai/client/ai_client.dart';
import 'package:gutgood/core/ai/prompts/prompt_catalog.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/utils/logger_service.dart';

class AiClassificationResult {
  const AiClassificationResult({required this.imageMode, required this.intent, required this.confidence, this.reason});

  factory AiClassificationResult.fromMap(Map<String, dynamic> map) {
    final rawMode = map['image_mode']?.toString().trim().toUpperCase();
    final rawIntent = map['intent']?.toString().trim().toUpperCase();
    return AiClassificationResult(
      imageMode: rawMode != null && ImageMode.all.contains(rawMode) ? rawMode : ImageMode.unknown,
      intent: rawIntent != null && UserIntent.all.contains(rawIntent) ? rawIntent : UserIntent.completeAnalysis,
      confidence: (map['confidence'] as num?)?.toDouble() ?? 0.0,
      reason: map['reason'] as String?,
    );
  }

  final String imageMode;
  final String intent;
  final double confidence;
  final String? reason;

  Map<String, dynamic> toMap() => {'image_mode': imageMode, 'intent': intent, 'confidence': confidence, 'reason': reason};

  @override
  String toString() => 'AiClassificationResult(mode: $imageMode, intent: $intent, confidence: $confidence)';
}

abstract class AiClassifierService {
  /// Classifies an image turn. [modeHint] is the UI entry point
  /// (`ScannerMode.name` / attachment source): when it names a known mode,
  /// the redundant vision round-trip is skipped and the text intent is
  /// classified separately. Null/unknown hints —
  /// gallery, legacy callers — still run the full vision classification.
  Future<AiClassificationResult> classifyImage({
    required Uint8List imageBytes,
    String? userText,
    String? modeHint,
    String? historySummary,
  });
  Future<String> classifyTextIntent({required String userText, String? historySummary});
}

class AiClassifierServiceImpl implements AiClassifierService {
  AiClassifierServiceImpl({required AiClient aiService}) : _aiService = aiService;
  final AiClient _aiService;

  /// UI entry-point → image-mode map (K-3/P2-3). The scanner's dedicated
  /// modes already know what the bytes are — re-detecting that with a vision
  /// call doubles vision bytes/tokens on the turn. Anything unmapped (gallery,
  /// unknown, legacy) returns null and keeps the vision classification.
  static String? _imageModeForHint(String? hint) => switch (hint?.trim().toLowerCase()) {
    'food' => ImageMode.food,
    'menu' => ImageMode.restaurantMenu,
    'label' => ImageMode.ingredientsLabel,
    'barcode' => ImageMode.productBarcode,
    _ => null,
  };

  @override
  Future<AiClassificationResult> classifyImage({
    required Uint8List imageBytes,
    String? userText,
    String? modeHint,
    String? historySummary,
  }) async {
    AppLogger.ai('AiClassifier: Starting image classification');

    // Trust the UI mode hint to avoid re-classifying a known scan mode. The
    // user's text still gets its own intent-classification call when present.
    final hintedMode = _imageModeForHint(modeHint);
    if (hintedMode != null) {
      final trimmed = userText?.trim() ?? '';
      final intent = trimmed.isEmpty
          ? UserIntent.completeAnalysis
          : await classifyTextIntent(userText: userText!, historySummary: historySummary);
      AppLogger.ai('AiClassifier: UI hint "$modeHint" → $hintedMode (vision call skipped).');
      return AiClassificationResult(imageMode: hintedMode, intent: intent, confidence: 1.0, reason: 'ui-hint');
    }

    final context = historySummary?.trim();
    final localIntent = userText == null ? null : LocalIntentClassifier.classify(userText);
    final prompt = '''
${context != null && context.isNotEmpty ? 'RECENT CONVERSATION CONTEXT (context only):\n$context\n\n' : ''}Analyze this image and classify the latest user request.
${userText != null && userText.trim().isNotEmpty ? 'LATEST USER MESSAGE:\n${userText.trim()}' : 'No text accompanied the image; infer the image mode and intent from the image.'}
''';

    try {
      final jsonResponse = await _aiService.generateContent(
        imageBytes: imageBytes,
        systemInstruction: Prompts.imageClassificationInstruction,
        prompt: prompt,
        usageType: 'system', // Use system type for classification calls
      );

      final decoded = jsonDecode(jsonResponse) as Map<String, dynamic>;
      final aiResult = AiClassificationResult.fromMap(decoded);
      final result = localIntent == null
          ? aiResult
          : AiClassificationResult(
              imageMode: aiResult.imageMode,
              intent: localIntent,
              confidence: aiResult.confidence,
              reason: 'local-intent',
            );

      AppLogger.info('AiClassifier: Result -> $result${localIntent == null ? '' : ' (local intent override)'}');
      return result;
    } catch (e) {
      AppLogger.error('AiClassifier: Classification failed', error: e);
      // Keep a clear local intent even if vision classification fails.
      return AiClassificationResult(
        imageMode: ImageMode.unknown,
        intent: localIntent ?? UserIntent.completeAnalysis,
        confidence: 0.0,
        reason: 'Classification error',
      );
    }
  }

  @override
  Future<String> classifyTextIntent({required String userText, String? historySummary}) async {
    if (userText.trim().isEmpty) return UserIntent.completeAnalysis;

    final localIntent = LocalIntentClassifier.classify(userText);
    if (localIntent != null) {
      AppLogger.ai('AiClassifier: Local rules selected text intent $localIntent');
      return localIntent;
    }

    AppLogger.ai('AiClassifier: Starting AI text intent classification');

    final context = historySummary?.trim().isNotEmpty == true ? historySummary!.trim() : '(No recent conversation summary.)';
    final prompt = '''
RECENT CONVERSATION CONTEXT (summary and recent turns; context only):
$context

LATEST USER MESSAGE (classify this message):
${userText.trim()}
''';

    try {
      final response = await _aiService.generateContent(
        systemInstruction: Prompts.intentDetectionInstruction,
        prompt: prompt,
        usageType: 'system',
        mode: 'json',
      );

      final decoded = jsonDecode(response);
      final rawIntent = decoded is Map ? decoded['intent']?.toString() : null;
      final intent = rawIntent?.trim().toUpperCase();
      if (intent != null && UserIntent.all.contains(intent)) {
        AppLogger.ai('AiClassifier: AI selected text intent $intent');
        return intent;
      }

      AppLogger.warning('AiClassifier: intent response was missing or invalid; using ${UserIntent.completeAnalysis}.');
    } catch (e, st) {
      AppLogger.warning(
        'AiClassifier: AI text intent classification failed; using ${UserIntent.completeAnalysis}. Error: $e',
        stackTrace: st,
      );
    }

    return UserIntent.completeAnalysis;
  }
}
