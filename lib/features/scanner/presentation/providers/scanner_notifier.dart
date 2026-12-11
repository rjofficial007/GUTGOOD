import 'dart:typed_data';

import 'package:gutgood/core/ai/protocol/ai_telemetry.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/errors/app_failure.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/image_hash.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/network_error_classifier.dart';
import 'package:gutgood/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/storage_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ScannerNotifier with ChangeNotifier {
  ScannerNotifier({required ScannerRepository repository, required AuthFirestoreService authFirestoreService, required StorageService storageService, VoidCallback? onScanCompleted})
    : _repository = repository,
      _authFirestoreService = authFirestoreService,
      _storageService = storageService,
      _onScanCompleted = onScanCompleted;
  final ScannerRepository _repository;
  final AuthFirestoreService _authFirestoreService;
  final StorageService _storageService;
  final VoidCallback? _onScanCompleted;

  bool _isProcessing = false;
  bool _lastErrorWasOffline = false;
  AppFailure? _lastFailure;

  bool get isProcessing => _isProcessing;
  AppFailure? get lastFailure => _lastFailure;

  /// True when the most recent scan op failed from a reachability error.
  /// Scan methods return null on ANY failure, erasing the cause — consult
  /// this to show "you're offline" instead of "product not found".
  bool get lastErrorWasOffline => _lastErrorWasOffline;

  void _recordFailure(Object error, StackTrace stackTrace) {
    final isNetworkFailure = isOfflineError(error);
    _lastFailure = AppFailure.fromError(error, stackTrace: stackTrace, type: isNetworkFailure ? FailureType.network : FailureType.unknown);
    _lastErrorWasOffline = isNetworkFailure;
  }

  String _cyclePhaseFor(UserProfile? profile) {
    if (profile?.cycleSyncEnabled != true) return AppStrings.notSpecified;
    final phase = profile?.cyclePhase?.trim();
    return phase == null || phase.isEmpty ? AppStrings.notSpecified : phase;
  }

  Future<UserProfile?> _loadProfileForAnalysis() async {
    try {
      return await _authFirestoreService.getUserMetadata();
    } catch (e) {
      // A missing or not-yet-created profile must not block a product report.
      AppLogger.warning('ScannerNotifier: profile context unavailable; continuing with general product analysis', error: e);
      return null;
    }
  }

  Future<ScanResult?> processImage(Uint8List bytes, {String? mode, String? userText, bool forceRefresh = false}) async {
    _isProcessing = true;
    _lastErrorWasOffline = false;
    _lastFailure = null;
    notifyListeners();

    final scanId = const Uuid().v4();

    try {
      // Compress ONCE for the vision pipeline and reuse these bytes for both
      // the classifier and the analysis call. Previously the raw camera/gallery
      // bytes (1.5-5 MB) were sent twice: the proxy silently dropped images
      // above ~1.2 MB, so the model analysed nothing and the scan still failed.
      final minEdge = mode?.toLowerCase() == 'food' ? 768 : 1280;
      final compressionWatch = Stopwatch()..start();
      final aiBytes = _storageService is AdaptiveAiImageStorageService ? await _storageService.compressForAiAtMinEdge(bytes, minEdge: minEdge) : await _storageService.compressForAi(bytes);
      AiRequestMetrics.logStage('compression', compressionWatch.elapsed, mode: mode);
      // Use the same normalized bytes for Storage hashing as chat attachments,
      // so a photo shared between chat and scanner reuses one object path. The
      // upload overlaps profile loading and model inference.
      final userImageUrlFuture = uploadPreparedAiImage(_storageService, aiBytes);

      final profile = await _loadProfileForAnalysis();
      final sensitivities = profile?.sensitivities ?? [];
      final cyclePhase = _cyclePhaseFor(profile);

      final photoHash = imageHash(aiBytes);

      if (!forceRefresh && (userText == null || userText.trim().isEmpty)) {
        final cached = await _repository.getCachedImageScan(photoHash: photoHash, sensitivities: sensitivities, requestId: scanId, profileUpdatedAt: profile?.updatedAt);
        if (cached != null) {
          AppLogger.ai('ScannerNotifier: image cache HIT for photoHash $photoHash (${cached.productName})');
          _onScanCompleted?.call();
          return cached;
        }
      }

      final result = await _repository.analyzeImageWithAi(
        imageBytes: aiBytes,
        mode: mode ?? 'unknown',
        sensitivities: profile?.sensitivities ?? [],
        cyclePhase: cyclePhase,
        profile: profile,
        historySummary: profile?.chatSummary,
        userText: userText,
      );
      final userImageUrl = await userImageUrlFuture;
      final scan = result.scan;
      if (scan != null) {
        final finalScan = scan.copyWith(source: result.imageMode ?? mode ?? 'unknown', userImageUrl: userImageUrl, imageHash: photoHash, scanId: scanId);
        final finalResult = result.copyWith(scan: finalScan);

        AppLogger.info('ScannerNotifier: Saving image scan result for ${finalScan.productName} (detected: ${result.imageMode}, ID: $scanId)');
        await _repository.saveScanResult(finalResult, userImageUrl: userImageUrl, scanId: scanId);

        // 🟢 Trigger streak celebration if one is pending (Scan finished)
        _onScanCompleted?.call();

        return finalScan;
      }
      return null;
    } catch (e, st) {
      _recordFailure(e, st);
      AppLogger.error('ScannerNotifier: Image processing failed', error: e, stackTrace: st);
      return null;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Handles photo capture logic, detecting barcodes if in barcode mode or proceeding with vision.
  Future<void> handlePhotoCapture({
    required Uint8List bytes,
    required String mode,
    required bool isBatchMode,
    required Function(Uint8List image, String mode) onImageCaptured,
    required Function(String message) onError,
    required VoidCallback onHaptic,
  }) async {
    _isProcessing = true;
    notifyListeners();
    onHaptic();

    try {
      onImageCaptured(bytes, mode);
    } catch (e) {
      AppLogger.error('ScannerNotifier: Photo capture error', error: e);
      onError(AppStrings.failedToAnalyzeProduct);
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }
}
