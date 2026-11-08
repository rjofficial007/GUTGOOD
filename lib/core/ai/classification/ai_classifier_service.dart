import 'dart:typed_data';

import 'package:gutgood/core/ai/classification/local_intent_classifier.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/utils/logger_service.dart';

class AiClassificationResult {
  const AiClassificationResult({
    required this.imageMode,
    required this.intent,
    required this.confidence,
    this.reason,
  });

  factory AiClassificationResult.fromMap(Map<String, dynamic> map) {
    final rawMode = map['image_mode']?.toString().trim().toUpperCase();
    final rawIntent = map['intent']?.toString().trim().toUpperCase();
    return AiClassificationResult(
      imageMode: rawMode != null && ImageMode.all.contains(rawMode)
          ? rawMode
          : ImageMode.unknown,
      intent: rawIntent != null && UserIntent.all.contains(rawIntent)
          ? rawIntent
          : UserIntent.completeAnalysis,
      confidence: (map['confidence'] as num?)?.toDouble() ?? 0.0,
      reason: map['reason'] as String?,
    );
  }

  final String imageMode;
  final String intent;
  final double confidence;
  final String? reason;

  Map<String, dynamic> toMap() => {
    'image_mode': imageMode,
    'intent': intent,
    'confidence': confidence,
    'reason': reason,
  };

  @override
  String toString() =>
      'AiClassificationResult(mode: $imageMode, intent: $intent, confidence: $confidence)';
}

abstract class AiClassifierService {
  /// Classifies an image turn. [modeHint] is the UI entry point
  /// (`ScannerMode.name` / attachment source): when it names a known mode,
  /// the redundant vision round-trip is skipped and the text intent is
  /// classified locally. Null/unknown hints (gallery and legacy callers)
  /// use the main vision response to identify the image and emit data tags.
  Future<AiClassificationResult> classifyImage({
    required Uint8List imageBytes,
    String? userText,
    String? modeHint,
    String? historySummary,
  });
  Future<String> classifyTextIntent({
    required String userText,
    String? historySummary,
  });
}

class AiClassifierServiceImpl implements AiClassifierService {
  AiClassifierServiceImpl();

  /// UI entry-point → image-mode map (K-3/P2-3). The scanner's dedicated
  /// modes already know what the bytes are — re-detecting that with a vision
  /// call doubles vision bytes/tokens on the turn. Anything unmapped (gallery,
  /// unknown, legacy) is handled in the main vision response.
  static String? _imageModeForHint(String? hint) =>
      switch (hint?.trim().toLowerCase()) {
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

    // Trust the UI mode hint to avoid re-classifying a known scan mode. Intent
    // classification is local too, so this does not add a request before the
    // actual answer.
    final hintedMode = _imageModeForHint(modeHint);
    if (hintedMode != null) {
      final trimmed = userText?.trim() ?? '';
      final hintedIntent = trimmed.isEmpty
          ? null
          : LocalIntentClassifier.classify(
              userText!,
              allowWeightGoal: false,
            );
      final intent = hintedIntent ?? UserIntent.completeAnalysis;
      AppLogger.ai(
        'AiClassifier: UI hint "$modeHint" → $hintedMode (vision call skipped).',
      );
      return AiClassificationResult(
        imageMode: hintedMode,
        intent: intent,
        confidence: 1.0,
        reason: 'ui-hint',
      );
    }

    final localIntent = userText == null
        ? null
        : LocalIntentClassifier.classify(userText, allowWeightGoal: false);
    final hasText = userText?.trim().isNotEmpty == true;
    final intent = hasText
        ? (localIntent ?? UserIntent.completeAnalysis)
        : UserIntent.generalImageAnalysis;
    AppLogger.ai('AiClassifier: Single-pass vision route (intent=$intent).');
    return AiClassificationResult(
      imageMode: ImageMode.unknown,
      intent: intent,
      confidence: localIntent == null && hasText ? 0.5 : 1.0,
      reason: localIntent == null ? 'single-pass-vision' : 'local-intent',
    );
  }

  @override
  Future<String> classifyTextIntent({
    required String userText,
    String? historySummary,
  }) async {
    if (userText.trim().isEmpty) return UserIntent.completeAnalysis;

    final localIntent = LocalIntentClassifier.classify(userText);
    if (localIntent != null) {
      AppLogger.ai(
        'AiClassifier: Local rules selected text intent $localIntent',
      );
      return localIntent;
    }

    // Ambiguous text is sent to the main answer request with the broad
    // analysis prompt. A separate model classification call would duplicate
    // latency and often ask the model to reason about the same text twice.
    // Keep historySummary in the signature for compatibility with callers.
    AppLogger.ai(
      'AiClassifier: No local intent; using ${UserIntent.completeAnalysis}.',
    );
    return UserIntent.completeAnalysis;
  }
}
