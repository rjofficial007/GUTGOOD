import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gutgood/core/ai/protocol/ai_telemetry.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/errors/app_failure.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/network_error_classifier.dart';
import 'package:gutgood/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/storage_service.dart';
import 'package:gutgood/infrastructure/open_food_facts/off_service.dart';
import 'package:uuid/uuid.dart';

class ScannerNotifier with ChangeNotifier {
  ScannerNotifier({
    required ScannerRepository repository,
    required AuthFirestoreService authFirestoreService,
    required OffService offService,
    required StorageService storageService,
    VoidCallback? onScanCompleted,
  }) : _repository = repository,
       _authFirestoreService = authFirestoreService,
       _offService = offService,
       _storageService = storageService,
       _onScanCompleted = onScanCompleted;
  final ScannerRepository _repository;
  final AuthFirestoreService _authFirestoreService;
  final OffService _offService;
  final StorageService _storageService;
  final VoidCallback? _onScanCompleted;

  bool _isProcessing = false;
  bool _isAnalyzing = false;
  bool _lastErrorWasOffline = false;
  AppFailure? _lastFailure;

  bool get isProcessing => _isProcessing;
  bool get isAnalyzing => _isAnalyzing;
  AppFailure? get lastFailure => _lastFailure;

  /// True when the most recent scan op failed from a reachability error.
  /// Scan methods return null on ANY failure, erasing the cause — consult
  /// this to show "you're offline" instead of "product not found".
  bool get lastErrorWasOffline => _lastErrorWasOffline;

  void _recordFailure(Object error, StackTrace stackTrace) {
    final isNetworkFailure = isOfflineError(error);
    _lastFailure = AppFailure.fromError(
      error,
      stackTrace: stackTrace,
      type: isNetworkFailure ? FailureType.network : FailureType.unknown,
    );
    _lastErrorWasOffline = isNetworkFailure;
  }

  String _cyclePhaseFor(UserProfile? profile) {
    if (profile?.cycleSyncEnabled != true) return AppStrings.notSpecified;
    final phase = profile?.cyclePhase?.trim();
    return phase == null || phase.isEmpty ? AppStrings.notSpecified : phase;
  }

  /// Fetches ground-truth data from Open Food Facts without performing AI analysis.
  Future<OffProduct?> fetchBarcodeProduct(String barcode) async {
    _isProcessing = true;
    _lastErrorWasOffline = false;
    _lastFailure = null;
    notifyListeners();
    try {
      AppLogger.scanner('Scanning barcode via API: $barcode');
      final product = await _repository.getProductByBarcode(barcode);
      if (product != null) {
        AppLogger.scanner(
          'API Barcode scan result: ${product.productName} (Brand: ${product.brand})',
        );
        AppLogger.data('BARCODE_API_PRODUCT_RESULT', product.toMap());

        if (product.areAdditivesUnreliable) {
          AppLogger.warning(
            'Additive information is incomplete or unavailable.',
          );
        }
      } else {
        AppLogger.warning('API Barcode scan result for $barcode: Not found');
      }
      return product;
    } catch (e, st) {
      _recordFailure(e, st);
      AppLogger.error(
        'ScannerNotifier: Failed to fetch product data',
        error: e,
        stackTrace: st,
      );
      return null;
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  /// Performs AI orchestration and deterministic scoring for a fetched product.
  Future<ScanResult?> analyzeBarcodeProduct(
    OffProduct product, {
    Uint8List? capturedImage,
    String? requestId,
  }) async {
    if (_isAnalyzing) return null;
    _isAnalyzing = true;
    _lastErrorWasOffline = false;
    _lastFailure = null;
    notifyListeners();

    final scanId = requestId?.trim().isNotEmpty == true
        ? requestId!.trim()
        : const Uuid().v4();
    final requestCreatedAt = DateTime.now();
    final isExplicitInsightRequest = requestId?.trim().isNotEmpty == true;

    // Start independent network and image preparation while profile context is
    // loading. Explicit insight requests bypass cache, so these tasks are not
    // wasted on a cache hit.
    final profileFuture = _loadProfileForAnalysis();
    final earlyAlternativesFuture = isExplicitInsightRequest
        ? _loadAlternatives(product)
        : null;
    final earlyImageUploadFuture = isExplicitInsightRequest
        ? _uploadCapturedProductImage(capturedImage)
        : null;

    try {
      final profile = await profileFuture;
      final goals = profile?.goals ?? [];
      final sensitivities = profile?.sensitivities ?? [];
      final lifestyle = profile?.lifestyle ?? [];
      final cyclePhase = _cyclePhaseFor(profile);

      final hasPersonalizationContext =
          goals.isNotEmpty ||
          sensitivities.isNotEmpty ||
          lifestyle.isNotEmpty ||
          cyclePhase != 'Not specified';
      final bypassCache = isExplicitInsightRequest || hasPersonalizationContext;
      final cached = bypassCache
          ? null
          : await _repository.getCachedBarcodeScan(
              barcode: product.barcode ?? '',
              sensitivities: sensitivities,
              requestId: scanId,
            );
      if (bypassCache) {
        AppLogger.ai(
          'ScannerNotifier: bypassing barcode cache for a fresh personalized insight',
        );
      }
      if (cached != null) {
        await _savePersonalizedInsightRequest(
          requestId: scanId,
          product: product,
          createdAt: requestCreatedAt,
        );
        return cached;
      }

      final alternativesFuture =
          earlyAlternativesFuture ?? _loadAlternatives(product);
      final userImageUploadFuture =
          earlyImageUploadFuture ?? _uploadCapturedProductImage(capturedImage);
      final alternatives = await alternativesFuture;

      final result = await _repository.analyzeProductWithAi(
        product: product,
        goals: goals,
        sensitivities: sensitivities,
        lifestyle: lifestyle,
        cyclePhase: cyclePhase,
        historySummary: profile?.chatSummary,
        alternatives: alternatives,
      );
      final userImageUrl = await userImageUploadFuture;

      final scan = result.scan;
      if (scan != null) {
        final finalScan = scan.copyWith(
          source: 'barcode',
          userImageUrl: userImageUrl,
          scanId: scanId,
        );
        final finalResult = result.copyWith(scan: finalScan);

        AppLogger.info(
          'ScannerNotifier: Saving barcode scan result for ${finalScan.productName} (Score: ${finalScan.score}, ID: $scanId)',
        );
        AppLogger.data('BARCODE_SCAN_ANALYSIS_RESULT', finalScan.toMap());
        await _repository.saveScanResult(
          finalResult,
          userImageUrl: userImageUrl,
          scanId: scanId,
        );
        await _savePersonalizedInsightRequest(
          requestId: scanId,
          product: product,
          createdAt: requestCreatedAt,
        );

        // 🟢 Trigger streak celebration if one is pending (Scan finished)
        try {
          _onScanCompleted?.call();
        } catch (e) {
          AppLogger.warning(
            'ScannerNotifier: scan completion callback failed',
            error: e,
          );
        }

        return finalScan;
      }
      throw StateError('AI did not return a usable product analysis.');
    } catch (e, st) {
      _recordFailure(e, st);
      AppLogger.error(
        'ScannerNotifier: AI analysis failed for product ${product.productName}',
        error: e,
        stackTrace: st,
      );
      return null;
    } finally {
      _isAnalyzing = false;
      notifyListeners();
    }
  }

  Future<UserProfile?> _loadProfileForAnalysis() async {
    try {
      return await _authFirestoreService.getUserMetadata();
    } catch (e) {
      // A missing or not-yet-created profile must not block a product report.
      AppLogger.warning(
        'ScannerNotifier: profile context unavailable; continuing with general product analysis',
        error: e,
      );
      return null;
    }
  }

  Future<List<OffProduct>?> _loadAlternatives(OffProduct product) async {
    try {
      return await _offService.getBetterAlternatives(
        product.categoryTag,
        product.nutriscore,
      );
    } catch (e) {
      AppLogger.warning(
        'ScannerNotifier: alternatives fetch failed; continuing without catalog alternatives',
        error: e,
      );
      return null;
    }
  }

  Future<String?> _uploadCapturedProductImage(Uint8List? capturedImage) async {
    if (capturedImage == null) return null;
    try {
      final storageBytes = await _storageService.compressForAi(capturedImage);
      return await uploadPreparedAiImage(_storageService, storageBytes);
    } catch (e) {
      AppLogger.warning(
        'ScannerNotifier: optional product image upload failed; continuing without it',
        error: e,
      );
      return null;
    }
  }

  /// Saves the synthetic CTA message only after an analysis is usable. This
  /// keeps failed retries out of chat and lets Firestore's localId idempotency
  /// collapse repeated saves from the same scan sheet.
  Future<void> _savePersonalizedInsightRequest({
    required String requestId,
    required OffProduct product,
    required DateTime createdAt,
  }) async {
    try {
      final saved = await _repository.savePersonalizedInsightRequest(
        ChatMessage(
          localId: '${requestId}_request',
          role: 'user',
          text: 'Get personalized insight for ${product.productName}.',
          imageUrl: product.imageUrl,
          source: 'barcode',
          createdAt: createdAt,
        ),
      );
      if (!saved) {
        AppLogger.warning(
          'ScannerNotifier: personalized insight request could not be saved; analysis remains available',
        );
      }
    } catch (e) {
      // Chat persistence is supplemental; never discard an otherwise usable
      // analysis because a chat message could not be written.
      AppLogger.warning(
        'ScannerNotifier: personalized insight request write failed',
        error: e,
      );
    }
  }

  Future<ScanResult?> processImage(
    Uint8List bytes, {
    String? mode,
    String? userText,
  }) async {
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
      final aiBytes = _storageService is AdaptiveAiImageStorageService
          ? await _storageService.compressForAiAtMinEdge(
              bytes,
              minEdge: minEdge,
            )
          : await _storageService.compressForAi(bytes);
      AiRequestMetrics.logStage(
        'compression',
        compressionWatch.elapsed,
        mode: mode,
      );
      // Use the same normalized bytes for Storage hashing as chat attachments,
      // so a photo shared between chat and scanner reuses one object path. The
      // upload overlaps profile loading and model inference.
      final userImageUrlFuture = uploadPreparedAiImage(
        _storageService,
        aiBytes,
      );

      final profile = await _loadProfileForAnalysis();
      final cyclePhase = _cyclePhaseFor(profile);

      final result = await _repository.analyzeImageWithAi(
        imageBytes: aiBytes,
        mode: mode ?? 'unknown',
        goals: profile?.goals ?? [],
        sensitivities: profile?.sensitivities ?? [],
        lifestyle: profile?.lifestyle ?? [],
        cyclePhase: cyclePhase,
        historySummary: profile?.chatSummary,
        userText: userText,
      );
      final userImageUrl = await userImageUrlFuture;
      final scan = result.scan;
      if (scan != null) {
        final finalScan = scan.copyWith(
          source: result.imageMode ?? mode ?? 'unknown',
          userImageUrl: userImageUrl,
          scanId: scanId,
        );
        final finalResult = result.copyWith(scan: finalScan);

        AppLogger.info(
          'ScannerNotifier: Saving image scan result for ${finalScan.productName} (detected: ${result.imageMode}, ID: $scanId)',
        );
        await _repository.saveScanResult(
          finalResult,
          userImageUrl: userImageUrl,
          scanId: scanId,
        );

        // 🟢 Trigger streak celebration if one is pending (Scan finished)
        _onScanCompleted?.call();

        return finalScan;
      }
      return null;
    } catch (e, st) {
      _recordFailure(e, st);
      AppLogger.error(
        'ScannerNotifier: Image processing failed',
        error: e,
        stackTrace: st,
      );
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
    required Future<String?> Function(String path) analyzeBarcodeInImage,
    required Function(String barcode, Uint8List image) onBarcodeFound,
    required Function(Uint8List image, String mode) onImageCaptured,
    required Function(String message) onError,
    required VoidCallback onHaptic,
    bool fallbackToPhotoWhenBarcodeMissing = false,
  }) async {
    _isProcessing = true;
    notifyListeners();
    onHaptic();

    try {
      if (mode == 'barcode') {
        final tempFile = File('${Directory.systemTemp.path}/temp_barcode.png');
        await tempFile.writeAsBytes(bytes);

        final code = await analyzeBarcodeInImage(tempFile.path);

        try {
          if (tempFile.existsSync()) tempFile.deleteSync();
        } catch (e) {
          AppLogger.warning('ScannerNotifier: Temp file cleanup failed: $e');
        }

        if (code != null) {
          await onBarcodeFound(code, bytes);
        } else if (fallbackToPhotoWhenBarcodeMissing) {
          onImageCaptured(bytes, 'food');
        } else {
          onError(AppStrings.noBarcodeDetected);
        }
      } else {
        onImageCaptured(bytes, mode);
      }
    } catch (e) {
      AppLogger.error('ScannerNotifier: Photo capture error', error: e);
      if (mode == 'barcode' && fallbackToPhotoWhenBarcodeMissing) {
        onImageCaptured(bytes, 'food');
      } else {
        onError(AppStrings.failedToAnalyzeProduct);
      }
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }
}
