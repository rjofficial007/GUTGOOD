part of 'chat_composer_notifier.dart';

/// Attachment and prompt-input operations.

extension ChatComposerAttachments on ChatComposerNotifier {
  Future<bool> handleImageAttachment(
    Uint8List bytes, {
    required String type,
  }) async {
    AppLogger.scanner(
      '[MealSnapTrace] Composer received image: type=$type, bytes=${bytes.lengthInBytes}.',
    );
    late final bool added;
    try {
      added = await addAttachment(bytes, source: type);
    } catch (error, stackTrace) {
      AppLogger.scanner(
        '[MealSnapTrace] Composer failed to process image attachment: $error\n$stackTrace',
      );
      rethrow;
    }
    if (added) {
      _pendingHiddenContext = type;
      _notifyStateChanged();
    }
    AppLogger.scanner(
      '[MealSnapTrace] Composer attachment handling finished: added=$added, '
      'pendingAttachments=${_attachments.length}, hiddenContext=${_pendingHiddenContext ?? 'none'}.',
    );
    return added;
  }

  void clearPendingHiddenContext() {
    _pendingHiddenContext = null;
    _notifyStateChanged();
  }

  String getPromptForType(String type) => switch (type) {
    'menu' => AppStrings.menuPhotoPrompt,
    'label' => AppStrings.labelPhotoPrompt,
    'food' => AppStrings.mealPhotoPrompt,
    _ => AppStrings.galleryPhotoPrompt,
  };

  Future<bool> addAttachment(
    Uint8List bytes, {
    String source = 'gallery',
  }) async {
    if (_isLoading) {
      AppLogger.scanner(
        '[MealSnapTrace] Composer rejected image while loading: source=$source.',
      );
      return false;
    }
    AppLogger.scanner(
      '[MealSnapTrace] Composer compressing image: source=$source, inputBytes=${bytes.lengthInBytes}.',
    );
    // Food photos need less detail than labels and menus. Use a smaller vision
    // image for meals while retaining the OCR-friendly profile elsewhere.
    final compressionWatch = Stopwatch()..start();
    final compressed = _storageService is AdaptiveAiImageStorageService
        ? await _storageService.compressForAiAtMinEdge(
            bytes,
            minEdge: source == 'food' ? 768 : 1280,
          )
        : await _storageService.compressForAi(bytes);
    AiRequestMetrics.logStage(
      'compression',
      compressionWatch.elapsed,
      mode: source,
    );
    _attachments
      ..clear()
      ..add(
        ChatAttachment(
          id: const Uuid().v4(),
          bytes: compressed,
          source: source,
        ),
      );
    _notifyStateChanged();
    AppLogger.scanner(
      '[MealSnapTrace] Composer attachment stored: source=$source, '
      'inputBytes=${bytes.lengthInBytes}, compressedBytes=${compressed.lengthInBytes}, '
      'pendingAttachments=${_attachments.length}.',
    );
    unawaited(
      _analyticsService
          .logEvent(name: 'attachment_added', parameters: {'source': source})
          .catchError((Object error, StackTrace stackTrace) {
            AppLogger.warning(
              'ChatComposer: attachment analytics failed',
              error: error,
              stackTrace: stackTrace,
            );
          }),
    );
    return true;
  }

  void removeAttachment(String id) {
    _attachments.removeWhere((a) => a.id == id);
    _notifyStateChanged();
  }
}
