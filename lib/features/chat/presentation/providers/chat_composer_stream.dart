part of 'chat_composer_notifier.dart';

/// Streaming, tag processing, and response persistence workflow.

extension ChatComposerStream on ChatComposerNotifier {
  String? _displayImageForScan(ScanResult? scan, String? fallback) {
    if (scan == null) return fallback;
    return scan.isBarcodeScan
        ? scan.displayImageUrl
        : scan.displayImageUrl ?? fallback;
  }

  void _stopStreamRendering() {
    _streamRenderTimer?.cancel();
    _streamRenderTimer = null;
  }

  String _streamDisplayText(String rawText) {
    final trimmed = rawText.trimLeft();
    if (trimmed.startsWith('{')) {
      final partialContent = _extractPartialJsonContent(trimmed);
      return partialContent == null
          ? ''
          : stripAiStructuredDataForDisplay(partialContent);
    }

    final displayText = stripAiStructuredDataForDisplay(rawText);
    final openTag = rawText.lastIndexOf('[');
    if (openTag < 0) return displayText;

    final suffix = rawText.substring(openTag + 1).toUpperCase();
    const structuredTags = [
      'GUTGOOD_DATA',
      'INTENT',
      'INTENT_CONTEXT',
      'SYMPTOM',
      'SYMPTOM_CONTEXT',
      'MEAL',
      'MEAL_CONTEXT',
      'SCAN',
      'SCAN_CONTEXT',
      'SWAPS',
      'SWAPS_CONTEXT',
    ];
    if (suffix.isEmpty ||
        suffix.contains(']') ||
        !structuredTags.any((tag) => tag.startsWith(suffix))) {
      return displayText;
    }
    return stripAiStructuredDataForDisplay(rawText.substring(0, openTag));
  }

  /// Shows the `content` string while a JSON-wrapped response is still
  /// arriving, without rendering the wrapper or its escape sequences.
  String? _extractPartialJsonContent(String rawBuffer) {
    final contentField = RegExp(r'"content"\s*:\s*"').firstMatch(rawBuffer);
    if (contentField == null) return null;

    final output = StringBuffer();
    var index = contentField.end;
    while (index < rawBuffer.length) {
      final char = rawBuffer[index++];
      if (char == '"') return output.toString();
      if (char != r'\') {
        output.write(char);
        continue;
      }

      if (index >= rawBuffer.length) break;
      final escaped = rawBuffer[index++];
      switch (escaped) {
        case 'n':
          output.write('\n');
        case 'r':
          output.write('\r');
        case 't':
          output.write('\t');
        case 'b':
          output.write('\b');
        case 'f':
          output.write('\f');
        case '"':
          output.write('"');
        case r'\':
          output.write(r'\');
        case '/':
          output.write('/');
        case 'u':
          if (index + 4 > rawBuffer.length) return output.toString();
          final codeUnit = int.tryParse(
            rawBuffer.substring(index, index + 4),
            radix: 16,
          );
          if (codeUnit == null) {
            output.write(r'\u');
          } else {
            output.writeCharCode(codeUnit);
          }
          index += 4;
        default:
          output.write(escaped);
      }
    }
    return output.toString();
  }

  void _startStreamRendering(String aiLocalId) {
    // Swap responses must pass source-family validation before any prose is
    // shown; otherwise an invalid first draft can flash before its retry.
    if (_activeTurnRequestsSwaps) return;
    if (_streamRenderTimer != null) return;
    _streamRenderTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (_generationCancelled || _activeAiLocalId != aiLocalId) {
        _stopStreamRendering();
        return;
      }

      final visibleText = _streamDisplayText(_chunkBuffer);
      if (visibleText.isEmpty) return;

      final messages = _historyNotifier.messages;
      final index = messages.indexWhere(
        (message) => message.localId == aiLocalId,
      );
      if (index < 0) return;
      final current = messages[index];
      if (current.text != visibleText) {
        _historyNotifier.replaceMessage(
          aiLocalId,
          current.copyWith(text: visibleText),
        );
      }
    });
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

    _stopStreamRendering();
    _chunkBuffer = '';
    _fullAiText = '';
    _persistedTags.clear();
    _persistTagsForActiveTurn = !isRegenerate;

    // 🚀 PRD §10: Unified AI-driven routing.
    var intent = detectedIntent ?? source ?? 'full_analysis';
    _activeTurnHasImages = images?.isNotEmpty == true;
    final isSwapRequest = ChatPromptContext.isSwapRequest(
      intent: intent,
      text: userText,
    );
    _activeTurnRequestsSwaps = isSwapRequest;
    if (isSwapRequest && !ChatPromptContext.isSwapIntent(intent)) {
      intent = UserIntent.swapRequest;
    }
    _activeTurnIsSwapRequest = isSwapRequest && !_activeTurnHasImages;
    if (isSwapRequest) {
      for (final placeholder in _historyNotifier.messages) {
        if (placeholder.localId != aiLocalId) continue;
        _historyNotifier.replaceMessage(
          aiLocalId,
          placeholder.copyWith(text: AppStrings.findingSwaps),
        );
        break;
      }
    }
    _activeTurnIsContextualFollowUp =
        !_activeTurnHasImages &&
        (ChatPromptContext.isContextualFollowUpIntent(intent) || isSwapRequest);

    AppLogger.ai(
      'Final intent for prompt: "$intent" (detected: "$detectedIntent", source: "$source")',
    );

    await _historyNotifier.ensureProfileDataLoaded();
    if (_generationCancelled || !_isLoading || _activeAiLocalId != aiLocalId)
      return;
    _activeSwapContextMessages = _activeTurnIsSwapRequest
        ? await _historyNotifier.loadSwapContextMessages()
        : const [];
    if (_generationCancelled || !_isLoading || _activeAiLocalId != aiLocalId)
      return;
    final promptContextMessages = _activeTurnIsSwapRequest
        ? _activeSwapContextMessages
        : _historyNotifier.messages;
    final statelessScan =
        _activeTurnHasImages && ChatPromptContext.isStatelessScanMode(source);
    final previouslyShownSwaps = !statelessScan && _activeTurnIsSwapRequest
        ? ChatPromptContext.swapsShownForLatestMeal(promptContextMessages)
        : const <ProductSwap>[];
    final repeatPreviouslyShownSwaps =
        ChatPromptContext.explicitlyRequestsSwapRepeat(userText);
    final systemInstruction = Prompts.chatSystemInstruction(
      userGoals: _historyNotifier.userGoals,
      userSensitivities: _historyNotifier.userSensitivities,
      userLifestyle: _historyNotifier.userLifestyle,
      cyclePhase: _historyNotifier.cyclePhase,
      communicationStyle: _historyNotifier.commStyle,
      historySummary: statelessScan ? null : _historyNotifier.cachedSummary,
      pinnedEntities: statelessScan ? null : _pinnedEntities(),
      latestMealContext: statelessScan
          ? null
          : ChatPromptContext.buildLatestMealContext(promptContextMessages),
      previousSwapHistory: _activeTurnIsSwapRequest
          ? jsonEncode(
              ChatPromptContext.swapPromptEntries(previouslyShownSwaps),
            )
          : null,
      repeatPreviouslyShownSwaps: repeatPreviouslyShownSwaps,
      currentTime: DateTime.now().toIso8601String(),
      mode: source,
      intent: intent,
      hasImage: _activeTurnHasImages,
    );

    await _aiSubscription?.cancel();

    try {
      final stream = _sendMessageStreamUseCase(
        systemInstruction: systemInstruction,
        history: statelessScan ? const [] : _buildHistory(),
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
            _activeRequestMetrics?.markFirstToken();
            _isStreaming = true;
          }
          _chunkBuffer += chunk;
          if (chunk.isNotEmpty) _startStreamRendering(aiLocalId);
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
    _stopStreamRendering();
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
    _stopStreamRendering();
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
      // Keep symptom reconciliation tied to the exact text sent for this turn.
      // The optimistic message list can be refreshed/replaced while the model
      // streams, so prefer the active request text and use history as fallback.
      final userText = _lastUserText ?? _findUserTextForAiMessage(aiLocalId);
      final resolvedImageUrl = _activeTurnHasImages
          ? (_findUserImageUrlForAiMessage(aiLocalId) ?? currentMsg.imageUrl)
          : null;
      final swapSourceMessages = _activeSwapContextMessages.isNotEmpty
          ? _activeSwapContextMessages
          : _historyNotifier.messages;
      final contextualSwapSourceFoodName = _activeTurnIsSwapRequest
          ? ChatPromptContext.latestMealName(swapSourceMessages)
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
        sourceFoodName: contextualSwapSourceFoodName,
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
            history:
                _activeTurnHasImages &&
                    ChatPromptContext.isStatelessScanMode(turnSource)
                ? const []
                : _buildHistory(),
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
            sourceFoodName: contextualSwapSourceFoodName,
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
          _activeTurnRequestsSwaps ||
          _activeTurnIsSwapRequest ||
          RegExp(
            r'\b(swap|swaps|alternative|alternatives|another (?:one|swap|option)|more (?:swaps|options)|different (?:swap|option))\b',
            caseSensitive: false,
          ).hasMatch(userText ?? '') ||
          (result.intent?.toUpperCase().contains('SWAP') ?? false);
      if (isSwapRequest) {
        final validatedSwapSourceFoodName =
            contextualSwapSourceFoodName ??
            result.metadata['swapSourceFoodName']?.toString();
        final swapContextMessages = _activeTurnIsSwapRequest
            ? _activeSwapContextMessages
            : _historyNotifier.messages;
        final alreadyShown = _activeTurnHasImages
            ? const <ProductSwap>[]
            : ChatPromptContext.swapsShownForLatestMeal(
                swapContextMessages,
                excludingMessageId: aiLocalId,
              );
        final explicitlyRepeating =
            !_activeTurnHasImages &&
            ChatPromptContext.explicitlyRequestsSwapRepeat(userText);
        final unseenSwaps = ChatPromptContext.unseenSwaps(
          result.swaps,
          alreadyShown,
        );
        final hadDuplicates = unseenSwaps.length < result.swaps.length;
        final reportedNoMoreSwaps = RegExp(
          r'\bno\s+more\s+(?:swaps?|alternatives?|options?)\b',
          caseSensitive: false,
        ).hasMatch(result.text);
        final reusedPreviousSwaps =
            explicitlyRepeating &&
            result.swaps.isEmpty &&
            alreadyShown.isNotEmpty;
        var swapsToDisplay = explicitlyRepeating
            ? (result.swaps.isEmpty ? alreadyShown : result.swaps)
            : unseenSwaps;
        var responseText = result.text;
        var retriedForFreshSwaps = false;
        if (reusedPreviousSwaps) {
          responseText = 'Here are the swaps I suggested earlier.';
        }

        if (swapsToDisplay.isEmpty) {
          final imageMealName = result.scan?.productName.trim().isNotEmpty == true
              ? result.scan!.productName.trim()
              : (result.meal?.items.isNotEmpty == true
                    ? result.meal!.items.join(', ')
                    : validatedSwapSourceFoodName);
          final imageSourceContext = imageMealName != null
              ? 'Current image source meal: $imageMealName'
              : result.text
                    .split(
                      RegExp(
                        r'\bRecommended Swaps\b',
                        caseSensitive: false,
                      ),
                    )
                    .first
                    .trim();
          final latestMealContext = _activeTurnHasImages
              ? (imageSourceContext.isEmpty
                    ? 'Identify the source meal from the attached image.'
                    : imageSourceContext)
              : ChatPromptContext.buildLatestMealContext(swapContextMessages);
          if (latestMealContext == null && !_activeTurnHasImages) {
            responseText =
                'Which meal or food would you like me to find a swap for?';
          } else {
            final rejectedSwaps = _activeTurnHasImages
                ? result.swaps
                : [...alreadyShown, ...result.swaps];
            final discardedNames = result.metadata['discardedSwapNames'];
            final rejectedNames = <String>{
              ...rejectedSwaps
                  .map((swap) => swap.title.trim())
                  .where((name) => name.isNotEmpty),
              if (discardedNames is List)
                for (final name in discardedNames)
                  if (name.toString().trim().isNotEmpty)
                    name.toString().trim(),
            }.toList();
            const retryInstruction = '''
SWAP RETRY: The user still wants new swaps. Your previous response did not produce any new, relevant displayable alternatives. Make one fresh attempt and return up to 4 complete alternatives for the source meal in the attached image or source context below. The current image, when present, overrides older conversation context. Do not repeat or closely recreate any item in the excluded list. Do not reject the whole meal family; vary the complete recipe, preparation, ingredients, or base while preserving the meal's role. Do not ask what the user wants changed when the source is known. If a reasonable alternative exists, return at least one. Keep the prose recommendation consistent with the returned swaps and set each `replaces` field to the source food.
''';
            final retryUserText = '''
${userText ?? 'Show me a swap'}

$retryInstruction
SOURCE MEAL:
$latestMealContext
EXCLUDED PREVIOUS OPTIONS: ${jsonEncode(rejectedNames)}
''';

            AppLogger.ai(
              'ChatComposer: retrying swap generation because no new swap cards were available',
            );
            _historyNotifier.replaceMessage(
              aiLocalId,
              currentMsg.copyWith(
                text: AppStrings.findingSwaps,
                swapData: const [],
                isSwap: false,
              ),
            );

            try {
              final retryText = StringBuffer();
              final retryStream = _sendMessageStreamUseCase(
                systemInstruction:
                    '${turnSystemInstruction ?? ''}\n\n$retryInstruction',
                history: _activeTurnHasImages ? const [] : _buildHistory(),
                userText: retryUserText,
                images: _activeTurnHasImages ? turnImages : null,
                intent: turnIntent,
                promptVersion: AiVersions.chatPromptVersion,
              );
              await for (final chunk in retryStream) {
                if (_generationCancelled || _activeAiLocalId != aiLocalId) {
                  break;
                }
                retryText.write(chunk);
              }

              if (_generationCancelled || _activeAiLocalId != aiLocalId) {
                _chunkBuffer = '';
                _fullAiText = '';
                if (_activeAiLocalId == aiLocalId) {
                  _historyNotifier.removeMessage(aiLocalId);
                  _finishTurn();
                }
                return;
              }

              final retried = _processChatTagUseCase(
                retryText.toString(),
                userText: retryUserText,
                imageUrl: _activeTurnHasImages ? resolvedImageUrl : null,
                source: currentMsg.source,
                chatMessageId: aiLocalId,
                isFinal: true,
                promptVersion:
                    _repository.lastPromptVersion ??
                    AiVersions.chatPromptVersion,
                servedModel: _repository.lastServedModel,
                sourceFoodName: validatedSwapSourceFoodName,
              );
              final freshSwaps = ChatPromptContext.unseenSwaps(
                retried.swaps,
                rejectedSwaps,
              );
              if (freshSwaps.isNotEmpty) {
                swapsToDisplay = freshSwaps;
                responseText = 'Here are some fresh options for your meal.';
                result = retried.copyWith(
                  text: responseText,
                  swaps: freshSwaps,
                  scan: retried.scan ?? result.scan,
                  meal: retried.meal ?? result.meal,
                  symptoms: retried.symptoms.isEmpty
                      ? result.symptoms
                      : retried.symptoms,
                );
                retriedForFreshSwaps = true;
              } else {
                responseText =
                    'I couldn’t find a new suitable swap right now.';
              }
            } catch (error, stackTrace) {
              AppLogger.ai(
                'ChatComposer: swap retry failed',
                error: error,
                stackTrace: stackTrace,
              );
              responseText =
                  'I couldn’t find a new suitable swap right now.';
            }
          }
        } else if ((result.metadata['discardedSwapCount'] as num? ?? 0) > 0) {
          responseText = 'Here are options that fit your meal.';
        } else if (!explicitlyRepeating &&
            !retriedForFreshSwaps &&
            (alreadyShown.isNotEmpty ||
                hadDuplicates ||
                reportedNoMoreSwaps)) {
          responseText = 'Here are a few other options for your meal.';
        }

        result = result.copyWith(text: responseText, swaps: swapsToDisplay);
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
          hasAttachedImage: _activeTurnHasImages,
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
