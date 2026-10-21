part of 'chat_composer_notifier.dart';

/// Streaming, tag processing, and response persistence workflow.

extension ChatComposerStream on ChatComposerNotifier {
  String? _displayImageForScan(ScanResult? scan, String? fallback) {
    if (scan == null) return fallback;
    return scan.isBarcodeScan
        ? scan.displayImageUrl
        : scan.displayImageUrl ?? fallback;
  }

  Future<void> _streamReply({
    required String userText,
    List<Uint8List>? images,
    String? imageUrl,
    String? source,
    String? detectedIntent,
    bool isRegenerate = false,
  }) async {
    final aiLocalId = _activeAiLocalId;
    if (aiLocalId == null) {
      _finishTurn();
      return;
    }

    _chunkBuffer = '';
    _fullAiText = '';
    _persistedTags.clear();
    _persistTagsForActiveTurn = !isRegenerate;

    // 🚀 PRD §10: Unified AI-driven routing.
    final intent = detectedIntent ?? source ?? 'full_analysis';
    _activeTurnHasImages = images?.isNotEmpty == true;
    _activeTurnIsContextualFollowUp =
        !_activeTurnHasImages &&
        ChatPromptContext.isContextualFollowUpIntent(intent);

    AppLogger.ai(
      'Final intent for prompt: "$intent" (detected: "$detectedIntent", source: "$source")',
    );

    final systemInstruction = Prompts.chatSystemInstruction(
      userGoals: _historyNotifier.userGoals,
      userSensitivities: _historyNotifier.userSensitivities,
      userLifestyle: _historyNotifier.userLifestyle,
      cyclePhase: _historyNotifier.cyclePhase,
      communicationStyle: _historyNotifier.commStyle,
      historySummary: _historyNotifier.cachedSummary,
      pinnedEntities: _pinnedEntities(),
      latestMealContext: ChatPromptContext.buildLatestMealContext(
        _historyNotifier.messages,
      ),
      currentTime: DateTime.now().toIso8601String(),
      mode: source,
      intent: intent,
    );

    await _aiSubscription?.cancel();

    try {
      final stream = _sendMessageStreamUseCase(
        systemInstruction: systemInstruction,
        history: _buildHistory(),
        userText: userText,
        images: images,
        intent: intent,
        promptVersion: AiVersions.chatPromptVersion,
      );

      var hapticTriggered = false;
      var streamClosed = false;

      _aiSubscription = stream.listen(
        (chunk) {
          if (_generationCancelled || streamClosed) return;
          if (!hapticTriggered && chunk.isNotEmpty) {
            HapticHelper.medium();
            hapticTriggered = true;
          }
          if (chunk.isNotEmpty && !_isStreaming) {
            _isStreaming = true;
          }
          _chunkBuffer += chunk;
        },
        onError: (e) {
          if (streamClosed || _generationCancelled) return;
          streamClosed = true;
          unawaited(_aiSubscription?.cancel());
          AppLogger.ai('AI stream error', error: e);
          unawaited(_handleStreamError(e, aiLocalId));
        },
        onDone: () {
          if (streamClosed || _generationCancelled) return;
          streamClosed = true;
          unawaited(
            _finalizeStream(
              turnIntent: intent,
              turnSource: source,
              turnSystemInstruction: systemInstruction,
              turnImages: images,
            ),
          );
        },
        cancelOnError: false,
      );
    } catch (e, st) {
      AppLogger.ai('Stream setup failed', error: e, stackTrace: st);
      await _handleStreamError(e, aiLocalId);
    }
  }

  Future<void> _handleStreamError(Object error, String aiLocalId) async {
    try {
      final currentMsg = _historyNotifier.messages.firstWhere(
        (m) => m.localId == aiLocalId,
        orElse: () => ChatMessage(
          localId: '',
          role: '',
          text: '',
          createdAt: DateTime.now(),
        ),
      );
      if (currentMsg.localId.isEmpty) {
        _finishTurn();
        return;
      }

      final kind = error is AiQuotaExceededException
          ? ChatErrorKind.quota
          : ChatErrorKind.connection;
      _chunkBuffer = '';
      _fullAiText = '';
      _historyNotifier.replaceMessage(
        aiLocalId,
        currentMsg.copyWith(text: '', errorKind: kind),
      );
      _finishTurn();
    } catch (e, st) {
      AppLogger.ai('Stream error recovery failed', error: e, stackTrace: st);
      for (final message in _historyNotifier.messages.where(
        (m) => m.localId == aiLocalId,
      )) {
        _historyNotifier.replaceMessage(
          aiLocalId,
          message.copyWith(errorKind: ChatErrorKind.connection),
        );
        break;
      }
    } finally {
      if (_activeAiLocalId == aiLocalId) _finishTurn();
    }
  }

  Future<void> _finalizeStream({
    String? turnIntent,
    String? turnSource,
    String? turnSystemInstruction,
    List<Uint8List>? turnImages,
  }) async {
    final aiLocalId = _activeAiLocalId;
    if (aiLocalId == null) {
      _finishTurn();
      return;
    }
    if (_generationCancelled) {
      _chunkBuffer = '';
      _fullAiText = '';
      _historyNotifier.removeMessage(aiLocalId);
      _finishTurn();
      return;
    }
    try {
      final currentMsg = _historyNotifier.messages.firstWhere(
        (m) => m.localId == aiLocalId,
        orElse: () => ChatMessage(
          localId: '',
          role: '',
          text: '',
          createdAt: DateTime.now(),
        ),
      );
      if (currentMsg.localId.isEmpty) {
        _finishTurn();
        return;
      }

      _fullAiText += _chunkBuffer;
      _chunkBuffer = '';
      final userText = _findUserTextForAiMessage(aiLocalId);
      final resolvedImageUrl = _activeTurnHasImages
          ? (_findUserImageUrlForAiMessage(aiLocalId) ?? currentMsg.imageUrl)
          : null;
      var result = _processChatTagUseCase(
        _fullAiText,
        userText: userText,
        imageUrl: resolvedImageUrl,
        source: currentMsg.source,
        chatMessageId: aiLocalId,
        isFinal: true,
        promptVersion:
            _repository.lastPromptVersion ?? AiVersions.chatPromptVersion,
        servedModel: _repository.lastServedModel,
      );

      final initialScoredScan = result.scan == null
          ? null
          : const ScannerScoreService().applyEngineScore(
              result.scan!,
              deferToModelWhenNoData: true,
              refreshExplanation: true,
              onDiagnostic: AppLogger.ai,
            );
      if (initialScoredScan != null) {
        result = result.copyWith(scan: initialScoredScan);
      }
      final scoreIntent = UserIntent.requiresGutGoodScore(
        result.intent ?? turnIntent,
      );
      final shouldRetryFoodScore =
          _activeTurnHasImages &&
          turnSource?.toUpperCase() == ImageMode.food &&
          scoreIntent &&
          (initialScoredScan == null || !initialScoredScan.scoreAvailable);
      if (shouldRetryFoodScore) {
        AppLogger.ai(
          'ChatComposer: retrying food analysis because no supported GutGood score was returned',
        );
        try {
          final retryText = StringBuffer();
          final retryStream = _sendMessageStreamUseCase(
            systemInstruction:
                '${turnSystemInstruction ?? ''}\n\n${SchemaDefinitions.scoreRetryInstruction}',
            history: _buildHistory(),
            userText:
                '${userText ?? ''}\n\n${SchemaDefinitions.scoreRetryInstruction}',
            images: turnImages,
            intent: turnIntent,
            promptVersion: AiVersions.chatPromptVersion,
          );
          await for (final chunk in retryStream) {
            if (_generationCancelled) break;
            retryText.write(chunk);
          }
          if (_generationCancelled) {
            _chunkBuffer = '';
            _fullAiText = '';
            _historyNotifier.removeMessage(aiLocalId);
            _finishTurn();
            return;
          }

          final retried = _processChatTagUseCase(
            retryText.toString(),
            userText: userText,
            imageUrl: resolvedImageUrl,
            source: currentMsg.source,
            chatMessageId: aiLocalId,
            isFinal: true,
            promptVersion:
                _repository.lastPromptVersion ?? AiVersions.chatPromptVersion,
            servedModel: _repository.lastServedModel,
          );
          final retryScan = retried.scan;
          final scoredRetryScan = retryScan == null
              ? null
              : const ScannerScoreService().applyEngineScore(
                  retryScan,
                  deferToModelWhenNoData: true,
                  refreshExplanation: true,
                  onDiagnostic: AppLogger.ai,
                );
          if (scoredRetryScan?.scoreAvailable == true) {
            result = retried.copyWith(scan: scoredRetryScan);
          }
        } catch (error, stackTrace) {
          AppLogger.ai(
            'ChatComposer: food-score retry failed; keeping the original result',
            error: error,
            stackTrace: stackTrace,
          );
        }
      }
      final isSwapRequest =
          RegExp(
            r'\b(swap|swaps|alternative|alternatives|another (?:one|swap|option)|more (?:swaps|options)|different (?:swap|option))\b',
            caseSensitive: false,
          ).hasMatch(userText ?? '') ||
          (result.intent?.toUpperCase().contains('SWAP') ?? false);
      if (isSwapRequest && !_activeTurnHasImages) {
        final alreadyShown = ChatPromptContext.swapsShownForLatestMeal(
          _historyNotifier.messages,
          excludingMessageId: aiLocalId,
        );
        final unseenSwaps = ChatPromptContext.unseenSwaps(
          result.swaps,
          alreadyShown,
        );
        final hadDuplicates = unseenSwaps.length < result.swaps.length;
        final responseText = unseenSwaps.isEmpty
            ? (alreadyShown.isEmpty
                  ? 'No swaps are available for this meal right now.'
                  : 'No more swaps are available for this meal.')
            : (alreadyShown.isNotEmpty || hadDuplicates
                  ? 'Here are a few other options for your meal.'
                  : result.text);
        result = result.copyWith(text: responseText, swaps: unseenSwaps);
      }
      if (_activeTurnIsContextualFollowUp) {
        result = result.copyWith(clearScan: true, clearMeal: true);
      }

      final scan = result.scan;
      if (scan != null) {
        if (UserIntent.requiresGutGoodScore(result.intent)) {
          final scoredScan = const ScannerScoreService().applyEngineScore(
            scan,
            deferToModelWhenNoData: true,
            refreshExplanation: true,
            onDiagnostic: AppLogger.ai,
          );
          result = result.copyWith(
            scan: scoredScan,
            text: scoredScan.scoreAvailable
                ? NarrativeText.injectRating(result.text, scoredScan.score)
                : NarrativeText.withoutRating(result.text),
          );
        } else {
          result = result.copyWith(
            scan: scan.copyWith(scoreAvailable: false),
            text: NarrativeText.withoutRating(result.text),
          );
        }
      }

      final scanWithUploadedImage =
          result.scan != null && resolvedImageUrl != null
          ? result.scan!.copyWith(userImageUrl: resolvedImageUrl)
          : result.scan;
      final displayImageUrl = _displayImageForScan(
        scanWithUploadedImage,
        resolvedImageUrl,
      );
      final finalMsg = currentMsg.copyWith(
        text: ChatSafetyGuardrails.apply(result.text),
        scanData: scanWithUploadedImage,
        clearScanData: _activeTurnIsContextualFollowUp,
        imageUrl: displayImageUrl,
        imageUrls: _activeTurnIsContextualFollowUp
            ? const []
            : (displayImageUrl != null
                  ? [displayImageUrl]
                  : (result.scan?.isBarcodeScan == true ? const [] : null)),
        imageHashes: _activeTurnIsContextualFollowUp ? const [] : null,
        clearImageUrl:
            _activeTurnIsContextualFollowUp ||
            (displayImageUrl == null && result.scan?.isBarcodeScan == true),
        clearLocalImages: _activeTurnIsContextualFollowUp,
        mealLogs: result.scan == null && result.meal != null
            ? [result.meal!]
            : const [],
        symptomLogs: result.symptoms,
        swapData: result.swaps,
        isSwap: result.swaps.isNotEmpty,
        analysisResult: result,
        foodMentions: [
          if (result.scan == null && result.meal != null) ...result.meal!.items,
          if (result.scan != null) result.scan!.productName,
        ].whereType<String>().toList(),
        symptomMentions: result.symptoms.map((e) => e.symptom).toList(),
        wasTruncated: _repository.lastResponseTruncated,
        promptVersion:
            _repository.lastPromptVersion ?? AiVersions.chatPromptVersion,
        model: _repository.lastServedModel,
      );
      _historyNotifier.replaceMessage(aiLocalId, finalMsg);

      if (finalMsg.text.isEmpty && finalMsg.scanData == null) {
        _historyNotifier.replaceMessage(
          aiLocalId,
          finalMsg.copyWith(
            errorKind: _generationCancelled
                ? ChatErrorKind.none
                : ChatErrorKind.connection,
          ),
        );
        if (_generationCancelled) _historyNotifier.removeMessage(aiLocalId);
        _finishTurn();
        return;
      }

      // 🟢 ATOMIC PERSISTENCE: Now that the AI turn is finished and validated,
      // persist all domain logs (meals, symptoms, scans) to history.
      var finalToPersist = finalMsg;
      if (_persistTagsForActiveTurn && !_generationCancelled) {
        final latestImageUrl = _activeTurnHasImages
            ? (_findUserImageUrlForAiMessage(aiLocalId) ?? resolvedImageUrl)
            : null;
        final hydratedResult = await _persistAiResponseUseCase(
          result,
          chatMessageId: aiLocalId,
          imageUrl: latestImageUrl,
          source: currentMsg.source,
          persistedTagBlocks: _persistedTags,
        );
        final uploadedImageUrl = _activeTurnHasImages
            ? (_findUserImageUrlForAiMessage(aiLocalId) ?? latestImageUrl)
            : null;
        final persistedScan =
            uploadedImageUrl != null && hydratedResult.scan != null
            ? hydratedResult.scan!.copyWith(userImageUrl: uploadedImageUrl)
            : hydratedResult.scan;
        if (uploadedImageUrl != null &&
            persistedScan?.scanId?.isNotEmpty == true) {
          await _historyNotifier.patchScanUserImageUrl(
            scanId: persistedScan!.scanId!,
            imageUrl: uploadedImageUrl,
          );
        }
        final persistedImageUrl = _displayImageForScan(
          persistedScan,
          uploadedImageUrl,
        );

        // Update final message with IDs (firestoreId) so they can be saved as references in chat_history
        finalToPersist = finalMsg.copyWith(
          scanData: persistedScan,
          imageUrl: persistedImageUrl,
          imageUrls: _activeTurnIsContextualFollowUp
              ? const []
              : (persistedImageUrl != null
                    ? [persistedImageUrl]
                    : (persistedScan?.isBarcodeScan == true ? const [] : null)),
          imageHashes: _activeTurnIsContextualFollowUp ? const [] : null,
          clearImageUrl:
              _activeTurnIsContextualFollowUp ||
              (persistedImageUrl == null &&
                  persistedScan?.isBarcodeScan == true),
          clearLocalImages: _activeTurnIsContextualFollowUp,
          mealLogs: hydratedResult.meal == null
              ? const []
              : [hydratedResult.meal!],
          symptomLogs: hydratedResult.symptoms,
          swapData: hydratedResult.swaps,
          analysisResult: hydratedResult,
        );
        _historyNotifier.replaceMessage(aiLocalId, finalToPersist);
      }

      await _persistAiMessage(aiLocalId);
      _finishTurn();
      await _historyNotifier.precomputeSummary();
    } catch (e, st) {
      AppLogger.ai(
        'Final response processing failed',
        error: e,
        stackTrace: st,
      );
      for (final message in _historyNotifier.messages.where(
        (m) => m.localId == aiLocalId,
      )) {
        _historyNotifier.replaceMessage(
          aiLocalId,
          message.copyWith(errorKind: ChatErrorKind.connection),
        );
        break;
      }
    } finally {
      if (_activeAiLocalId == aiLocalId) _finishTurn();
    }
  }

  Future<void> _persistAiMessage(
    String localId, {
    ChatErrorKind errorKind = ChatErrorKind.none,
  }) async {
    try {
      final msg = _historyNotifier.messages.firstWhere(
        (m) => m.localId == localId,
      );
      final saved = await _repository.saveMessage(
        msg.copyWith(errorKind: errorKind),
      );
      _historyNotifier.replaceMessage(
        localId,
        saved.copyWith(errorKind: errorKind),
      );
    } catch (e) {
      AppLogger.ai('Saving AI response failed', error: e);
    }
  }
}
