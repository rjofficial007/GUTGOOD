import 'dart:typed_data';

import 'package:gutgood/core/models/models.dart';

abstract class ScannerRepository {
  /// Image cache max age.
  static const Duration imageCacheMaxAge = Duration(days: 30);

  /// Returns the stored analysis for [photoHash] when a fresh-enough entry exists.
  Future<ScanResult?> getCachedImageScan({
    required String photoHash,
    required List<String> sensitivities,
    String? requestId,
    DateTime? profileUpdatedAt,
  });
  Future<bool> savePersonalizedInsightRequest(ChatMessage message);
  Future<AiAnalysisResult> analyzeImageWithAi({
    required Uint8List imageBytes,
    required String mode,
    required List<String> sensitivities,
    required String cyclePhase,
    UserProfile? profile,
    String? historySummary,
    String? userText,
  });
  Future<void> saveScanResult(AiAnalysisResult result, {String? userImageUrl, String? scanId});
}
