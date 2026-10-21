part of 'chat_composer_notifier.dart';

/// Grounded see-more-swaps workflow.

extension ChatComposerSwaps on ChatComposerNotifier {
  /// Adds new alternatives to the existing AI message; no chat or scan record
  /// is created for a pagination request.
  Future<ChatSendError?> handleSeeMoreSwaps(ChatMessage message) async {
    if (_isLoading) return ChatSendError.busy;
    if (!_connectionChecker.isInternetAvailable.value) return ChatSendError.offline;

    final scan = message.scanData;
    final existing = ChatPromptContext.swapsShownForLatestMeal(
      _historyNotifier.messages,
      throughMessageId: message.localId,
    );
    final existingNames = existing.map((swap) => swap.title).toSet();
    final existingBarcodes = existing.map((swap) => swap.barcode?.trim()).whereType<String>().where((barcode) => barcode.isNotEmpty).toSet();

    _isLoading = true;
    _loadingSwapsMessageId = message.localId;
    _notifyStateChanged();

    try {
      await _analyticsService.logEvent(name: 'see_more_swaps_clicked', parameters: {'message_id': message.localId});

      // Barcode alternatives are real product candidates. Remove choices
      // already displayed before asking the model to select new ones.
      List<ProductSwap>? groundedSwaps;
      final barcode = scan?.barcode;
      if (barcode != null && barcode.isNotEmpty) {
        try {
          final product = await _offService.getProduct(barcode);
          final category = product?.categoryTag;
          if (category != null && category.isNotEmpty) {
            final alternatives = await _offService.getBetterAlternatives(category, scan?.nutriscore ?? product?.nutriscore);
            final unseen = ChatPromptContext.unseenSwaps(
                  alternatives.map((product) => product.toSwap()),
                  existing,
                )
                // ponytail: cap the catalog context at eight candidates; it
                // is enough to select four and keeps the request payload small.
                .take(8)
                .toList();
            // The model is restricted to this list when it is supplied. A
            // shorter list cannot satisfy the UI's all-or-four card contract,
            // so fall back to general food suggestions instead of failing.
            if (unseen.length >= kSwapCardCount) groundedSwaps = unseen;
          }
        } catch (e) {
          AppLogger.ai('Fetch alternatives failed', error: e);
        }
      }

      final foodItems = [...message.mealLogs.expand((meal) => meal.items), ...message.foodMentions];
      final latestMealContext = ChatPromptContext.buildLatestMealContext(_historyNotifier.messages);
      final latestMealName = latestMealContext?.split('\n').first.replaceFirst('Latest Meal/Scan: ', '').trim();
      final foodName = scan?.productName ??
          (foodItems.isNotEmpty ? foodItems.join(', ') : null) ??
          (latestMealName?.isNotEmpty == true ? latestMealName : message.text.trim());
      final requestContext = <String, Object?>{
        'food': foodName,
        if (scan?.brand.isNotEmpty == true) 'brand': scan!.brand,
        if (scan?.category?.isNotEmpty == true) 'category': scan!.category!,
        'alreadyShown': existing.map((swap) => swap.title).toList(),
        if (groundedSwaps != null)
          'availableProducts': groundedSwaps
              .map(
                (swap) => {
                  'name': swap.title,
                  if (swap.barcode != null) 'barcode': swap.barcode,
                  if (swap.nutriscore != null) 'nutriscore': swap.nutriscore,
                  if (swap.imageUrl != null) 'imageUrl': swap.imageUrl,
                },
              )
              .toList(),
        if (_historyNotifier.userGoals.isNotEmpty) 'goals': _historyNotifier.userGoals,
        if (_historyNotifier.userSensitivities.isNotEmpty) 'sensitivities': _historyNotifier.userSensitivities,
      };

      final response = StringBuffer();
      await for (final chunk in _repository.sendMessageStream(
        systemInstruction:
            '''You recommend practical alternatives for the source food. Return ONLY a JSON array of up to 4 NEW distinct objects, with no prose or wrapper object. Exclude every item in alreadyShown, including close name variants. Return only the unseen alternatives that remain; if none remain, return []. Each object must contain non-empty foodId, name, replaces, reason, category, tag, imageKeyword, impactLevel, benefitTags, structuredBenefits, whyBetterOption, and every nutrition field; also include imageUrl, barcode, and nutriscore keys. Set replaces to the exact scanned dish or product, or an identified food in a multi-item scan. Match whole-dish type: pizza→pizza; burger/fast food→complete burger, sandwich, filled wrap, or bowl. A missing nutrient never changes type: low-protein pizza gets a protein-topped pizza, not chicken/chickpeas alone. Never use a side, ingredient, or plain wrap as a full-meal swap; don't change tacos into noodles or a snack into a meal. For packaged food, keep the same product type. If the source is vague, use close variants, not random healthy foods. Give a specific reason and source comparison with a real tradeoff. Avoid generic health claims and unsupported weight-loss, calorie, symptom-relief, or disease claims. Return exactly 3 distinct structuredBenefits, each with non-empty title, one-sentence description, and icon (leaf, dumbbell, arrow_down, or flame). Describe specific practical features such as preparation, texture, flavor, or an ingredient characteristic without unsupported health claims. Populate benefitTags with the same 3 titles. Never return empty benefit arrays or fields. Use higher/lower/fewer claims only with verified source and alternative data on the same basis. Never infer fewer additives from missing ingredients or claim easier digestion, symptom relief, or sustained energy from a food name. If a health benefit is unsupported, use neutral practical details grounded in the named alternative; never use empty benefit arrays. Nutrition requires calories, protein, totalFat, carbohydrates, fiber, sugars, saturatedFat, sodium, servingSize, and basis, with no null values. Use conservative typical-serving estimates for every nutrition value, include units, and state in basis that these are estimates for a typical serving or generic product type, not measured product-specific facts. Copy imageUrl, barcode, and nutriscore exactly from availableProducts; if a trusted value is absent, set only those metadata fields to null. Never invent identifiers or image URLs. Respect goals and sensitivities. Return up to four distinct alternatives, or [] if none remain.''',
        history: const [],
        userText: ModelUtils.safeJsonEncode(requestContext),
        intent: 'meal_swaps',
        promptVersion: AiVersions.chatPromptVersion,
      )) {
        response.write(chunk);
      }

      final json = ModelUtils.extractJson(response.toString(), isArray: true);
      if (json == null) throw const FormatException('Swap response did not contain a JSON array.');
      final decoded = jsonDecode(json);
      if (decoded is! List) throw const FormatException('Swap response was not an array.');

      final parsed = decoded
          .whereType<Map>()
          .map((item) => ProductSwap.fromMap(Map<String, dynamic>.from(item)))
          .where((swap) {
            final name = swap.title.trim().toLowerCase();
            final code = swap.barcode?.trim();
            return name.isNotEmpty && name != 'string' && swap.subtitle.trim().isNotEmpty && !existingNames.any((shown) => shown.trim().toLowerCase() == name) && (code == null || code.isEmpty || !existingBarcodes.contains(code));
          })
          .take(kSwapCardCount)
          .toList();
      final newSwaps = normalizeSwapCards(
        ChatPromptContext.unseenSwaps(parsed, existing),
        groundedSwaps ?? const [],
        sourceFoodName: foodName,
      );
      if (newSwaps.isEmpty) {
        await _appendNoMoreSwaps(message.localId);
        return null;
      }

      final currentIndex = _historyNotifier.messages.indexWhere((item) => item.localId == message.localId);
      if (currentIndex == -1 || _loadingSwapsMessageId != message.localId) return ChatSendError.failed;
      final currentMessage = _historyNotifier.messages[currentIndex];
      final combinedSwaps = [...(currentMessage.swapData ?? const <ProductSwap>[]), ...newSwaps];
      final sourceScan = currentMessage.scanData ?? currentMessage.analysisResult?.scan;
      final updatedScan = sourceScan?.copyWith(swaps: combinedSwaps);
      final updatedAnalysis = currentMessage.analysisResult?.copyWith(swaps: combinedSwaps, scan: updatedScan);
      final updatedMessage = currentMessage.copyWith(scanData: updatedScan, swapData: combinedSwaps, isSwap: true, analysisResult: updatedAnalysis);
      _historyNotifier.replaceMessage(message.localId, updatedMessage);

      // saveMessage uses the stable localId as the Firestore document ID, so
      // this updates the same chat record and cannot duplicate its scan.
      final savedMessage = await _repository.saveMessage(updatedMessage);
      _historyNotifier.replaceMessage(message.localId, savedMessage);
      final scanId = updatedScan?.scanId;
      if (scanId != null && scanId.isNotEmpty) {
        final scanUpdated = await _historyNotifier.appendScanSwaps(scanId: scanId, swaps: newSwaps);
        if (!scanUpdated) AppLogger.warning('See more swaps saved to chat, but scan history sync failed for $scanId');
      }
      return null;
    } catch (e) {
      AppLogger.ai('See more swaps failed', error: e);
      return ChatSendError.failed;
    } finally {
      _isLoading = false;
      _loadingSwapsMessageId = null;
      _notifyStateChanged();
    }
  }

  Future<void> _appendNoMoreSwaps(String messageId) async {
    const notice = 'No more swaps are available for this meal.';
    final matches = _historyNotifier.messages.where((item) => item.localId == messageId).toList();
    final current = matches.isEmpty ? null : matches.first;
    if (current == null) return;
    final visibleText = stripAiStructuredDataForDisplay(current.text).trim();
    if (visibleText.toLowerCase().contains(notice.toLowerCase())) return;
    final text = visibleText.isEmpty ? notice : '$visibleText\n\n$notice';
    final updated = current.copyWith(text: text);
    _historyNotifier.replaceMessage(messageId, updated);
    try {
      final saved = await _repository.saveMessage(updated);
      _historyNotifier.replaceMessage(messageId, saved);
    } catch (e) {
      AppLogger.ai('Could not persist no-more-swaps notice', error: e);
    }
  }
}
