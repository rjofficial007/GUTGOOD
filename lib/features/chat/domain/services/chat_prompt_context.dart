import 'dart:convert';

import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/models/chat/chat_message.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';

/// Pure prompt-context formatting used by Chat workflows.
///
/// The builder knows only about chat/domain model data. It does not perform
/// network calls, persistence, or UI work, which keeps context-window policy
/// independently testable.
abstract final class ChatPromptContext {
  const ChatPromptContext._();

  /// Image turns are answered from the attached item and the user's profile;
  /// older conversation turns can distract from the current visual evidence.
  static bool isStatelessScanMode(String? mode) =>
      ImageMode.all.contains(mode?.trim().toUpperCase());

  static const Set<String> _contextualFollowUpIntents = {
    UserIntent.mealRating,
    UserIntent.healthAssessment,
    UserIntent.swapRequest,
    UserIntent.improvementRequest,
    UserIntent.symptomAnalysis,
    UserIntent.generalWellness,
    'MEAL_SWAPS',
    'RATE_MEAL',
    'IS_HEALTHY',
  };

  /// Whether this intent evaluates a meal already present in the thread.
  static bool isContextualFollowUpIntent(String? intent) =>
      _contextualFollowUpIntents.contains(intent?.trim().toUpperCase());

  static bool isSwapIntent(String? intent) {
    final normalized = intent?.trim().toUpperCase() ?? '';
    return normalized.contains('SWAP_REQUEST') ||
        normalized.contains('MEAL_SWAPS') ||
        normalized.contains('IMPROVEMENT_REQUEST') ||
        normalized.contains('IMPROVE');
  }

  static bool isSwapRequest({String? intent, String? text}) =>
      isSwapIntent(intent) ||
      RegExp(
        r'\b(swap|swaps|alternative|alternatives|replacement|replace)\b',
        caseSensitive: false,
      ).hasMatch(text ?? '');

  /// True only when the user asks to see the same prior suggestions again.
  /// A generic "show me a swap" request still means find new options.
  static bool explicitlyRequestsSwapRepeat(String? text) {
    final value = text?.trim() ?? '';
    if (value.isEmpty) return false;
    return RegExp(
          r'\b(?:repeat|restate)\b.{0,35}\b(?:swaps?|alternatives?|options?)\b|'
          r'\b(?:swaps?|alternatives?|options?)\b.{0,20}\b(?:again|repeat)\b|'
          r'\b(?:show|list|remind me of|bring back|give me)\b.{0,45}\b(?:same|those|previous|earlier|existing|already suggested|you showed|you suggested)\b.{0,25}\b(?:swaps?|alternatives?|options?)\b|'
          r'\b(?:same|those|previous|earlier|existing)\b.{0,25}\b(?:swaps?|alternatives?|options?)\b.{0,20}\b(?:again|repeat)\b|'
          r'\bwhat\s+(?:were|are)\s+(?:the\s+)?(?:previous\s+)?(?:swaps?|alternatives?|options?)\b',
          caseSensitive: false,
        ).hasMatch(value);
  }

  /// Compact, grounded details for prompt context. Reasons help the model
  /// avoid returning a close variation of an earlier recommendation.
  static List<Map<String, Object?>> swapPromptEntries(
    Iterable<ProductSwap> swaps,
  ) => [
      for (final swap in swaps)
        if (swap.title.trim().isNotEmpty)
          {
            'name': swap.title.trim(),
            if (swap.subtitle.trim().isNotEmpty)
              'reason': swap.subtitle.trim(),
            if (swap.alternative?.replaces?.trim().isNotEmpty == true)
              'replaces': swap.alternative!.replaces!.trim(),
            if ((swap.alternative?.category ?? swap.badge)
                    ?.trim()
                    .isNotEmpty ==
                true)
              'category': (swap.alternative?.category ?? swap.badge)!.trim(),
          },
    ];

  static bool hasStructuredMealAnchor(
    Iterable<ChatMessage> messages, {
    DateTime? throughTime,
  }) => messages.any((message) {
    if (message.isHidden ||
        message.isSending ||
        message.sendFailed ||
        isPreviouslyGeneratedFollowUpRecord(message) ||
        (throughTime != null && message.createdAt.isAfter(throughTime))) {
      return false;
    }
    return (message.scanData ?? message.analysisResult?.scan) != null ||
        message.mealLogs.isNotEmpty ||
        message.analysisResult?.meal != null;
  });

  static bool isPreviouslyGeneratedFollowUpRecord(ChatMessage message) {
    if (message.role != 'ai' || message.source?.trim().toLowerCase() != 'chat') {
      return false;
    }
    // An image-backed analysis remains the authoritative source meal even if
    // the user asked for swaps in the same turn. Only text-only follow-up
    // records should be skipped as meal anchors.
    if ((message.scanData ?? message.analysisResult?.scan) != null ||
        message.mealLogs.isNotEmpty ||
        message.analysisResult?.meal != null ||
        message.imageUrls.isNotEmpty ||
        message.imageUrl?.isNotEmpty == true ||
        message.localImages?.isNotEmpty == true) {
      return false;
    }
    final intent =
        message.analysisResult?.intent ??
        message.scanData?.rawData?['intent']?.toString();
    return isContextualFollowUpIntent(intent);
  }

  /// Collects swaps already shown since the latest structured meal/scan in
  /// this thread. Older meals do not suppress options for the current meal.
  static List<ProductSwap> swapsShownForLatestMeal(
    List<ChatMessage> messages, {
    String? excludingMessageId,
    String? throughMessageId,
  }) {
    final throughMessages = messages
        .where((message) => message.localId == throughMessageId)
        .toList();
    final throughMessage = throughMessages.isEmpty
        ? null
        : throughMessages.first;
    final throughTime = throughMessage?.createdAt;
    final structuredAnchors = messages.where((message) {
      if (message.isHidden ||
          message.isSending ||
          message.sendFailed ||
          message.localId == excludingMessageId ||
          isPreviouslyGeneratedFollowUpRecord(message)) {
        return false;
      }
      if (throughTime != null && message.createdAt.isAfter(throughTime)) {
        return false;
      }
      return (message.scanData ?? message.analysisResult?.scan) != null ||
          message.mealLogs.isNotEmpty ||
          message.analysisResult?.meal != null;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    var anchors = structuredAnchors;
    if (anchors.isEmpty) {
      anchors = messages.where((message) {
        if (message.isHidden ||
            message.isSending ||
            message.sendFailed ||
            message.localId == excludingMessageId ||
            isPreviouslyGeneratedFollowUpRecord(message) ||
            message.foodMentions.isEmpty) {
          return false;
        }
        if (throughTime != null && message.createdAt.isAfter(throughTime)) {
          return false;
        }
        return true;
      }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    if (anchors.isEmpty) return const [];
    final anchorTime = anchors.first.createdAt;
    final names = <String>{};
    final barcodes = <String>{};
    final shown = <ProductSwap>[];

    void add(ProductSwap swap) {
      final name = _swapNameKey(swap);
      final barcode = swap.barcode?.trim().toLowerCase();
      if (name.isEmpty ||
          names.contains(name) ||
          (barcode?.isNotEmpty == true && barcodes.contains(barcode))) {
        return;
      }
      names.add(name);
      if (barcode?.isNotEmpty == true) barcodes.add(barcode!);
      shown.add(swap);
    }

    final relevantMessages = messages.where((message) {
      if (message.isHidden ||
          message.localId == excludingMessageId) {
        return false;
      }
      if (throughTime != null && message.createdAt.isAfter(throughTime)) {
        return false;
      }
      return !message.createdAt.isBefore(anchorTime);
    }).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    for (final message in relevantMessages) {
      for (final swap in message.swapData ?? const <ProductSwap>[]) {
        add(swap);
      }
      for (final swap in message.analysisResult?.swaps ??
          const <ProductSwap>[]) {
        add(swap);
      }
      final scan = message.scanData ?? message.analysisResult?.scan;
      for (final swap in scan?.swaps ?? const <ProductSwap>[]) {
        add(swap);
      }
    }
    return shown;
  }

  /// Removes already-shown and within-response duplicate swap cards.
  static List<ProductSwap> unseenSwaps(
    Iterable<ProductSwap> candidates,
    Iterable<ProductSwap> alreadyShown,
  ) {
    final names = alreadyShown
        .map(_swapNameKey)
        .where((name) => name.isNotEmpty)
        .toSet();
    final barcodes = alreadyShown
        .map((swap) => swap.barcode?.trim().toLowerCase())
        .whereType<String>()
        .where((barcode) => barcode.isNotEmpty)
        .toSet();
    final unseen = <ProductSwap>[];
    for (final swap in candidates) {
      final name = _swapNameKey(swap);
      final barcode = swap.barcode?.trim().toLowerCase();
      if (name.isEmpty ||
          names.contains(name) ||
          (barcode?.isNotEmpty == true && barcodes.contains(barcode))) {
        continue;
      }
      names.add(name);
      if (barcode?.isNotEmpty == true) barcodes.add(barcode!);
      unseen.add(swap);
    }
    return unseen;
  }

  static String _swapNameKey(ProductSwap swap) => swap.title
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();

  /// Formats entity names salvaged from windowed-out messages. Each category
  /// is capped so pinned context remains a fixed small cost regardless of
  /// conversation length.
  static String? buildPinnedEntities(List<ChatMessage> dropped) {
    const maxFoods = 8;
    const maxSymptoms = 6;
    const maxScans = 6;

    final foods = <String>[];
    final symptoms = <String>[];
    final scans = <String>[];
    final seen = <String>{};

    void add(List<String> bucket, int cap, String raw) {
      final name = raw.trim();
      if (name.isEmpty || bucket.length >= cap) return;
      if (seen.add(name.toLowerCase())) bucket.add(name);
    }

    for (final message in dropped) {
      if (!isPreviouslyGeneratedFollowUpRecord(message)) {
        for (final food in message.foodMentions) {
          add(foods, maxFoods, food);
        }
        for (final meal in message.mealLogs) {
          for (final item in meal.items) {
            add(foods, maxFoods, item);
          }
        }
        final product = message.scanData?.productName;
        if (product != null) add(scans, maxScans, product);
      }
      for (final symptom in message.symptomMentions) {
        add(symptoms, maxSymptoms, symptom);
      }
    }

    if (foods.isEmpty && symptoms.isEmpty && scans.isEmpty) return null;

    final lines = <String>[];
    if (foods.isNotEmpty) lines.add('foods: ${foods.join(', ')}');
    if (symptoms.isNotEmpty) lines.add('symptoms: ${symptoms.join(', ')}');
    if (scans.isNotEmpty) lines.add('scans: ${scans.join(', ')}');
    return lines.join('\n');
  }

  /// Builds the grounded "see more swaps" fragment, preserving the existing
  /// barcode/nutriscore echo instruction used by the AI prompt.
  static String swapsGroundingFragment(
    String userText,
    List<ProductSwap> grounded,
  ) {
    final items = jsonEncode(
      grounded
          .map(
            (swap) => {
              'name': swap.title,
              'barcode': swap.barcode,
              'nutriscore': swap.nutriscore,
              'imageUrl': swap.imageUrl,
            },
          )
          .toList(),
    );
    return '$userText\n\nREAL PRODUCT DATA: $items\n'
        'Return exactly 4 distinct suitable alternatives from these candidates as a non-empty JSON array. Never return null, [], fewer than 4, null entries, or incomplete objects. '
        'Return only card-level swap fields from the shared schema, including exactly 3 concise benefitTags. Do not include structuredBenefits, nutrition, or ingredients; the swap detail screen generates and caches those when opened. '
        'Copy each selected product\'s barcode, nutriscore and imageUrl exactly; use null only when those trusted facts are absent, and never invent them. '
        'Use the shared swaps schema. Grades alone do not establish allergen safety or symptom benefits.';
  }

  /// Formats the most recent meal or food scan context found in the active
  /// thread so quick-action chips ("Rate my meal", "Show me a swap", etc.)
  /// bind directly to the latest meal context without re-uploading photos.
  static String? buildLatestMealContext(List<ChatMessage> messages) {
    // Chat history is usually newest-first, but pagination and optimistic
    // updates can combine lists. Order explicitly so context selection does
    // not depend on how the active thread was assembled.
    final orderedMessages = messages.asMap().entries.toList()
      ..sort((a, b) {
        final byTime = b.value.createdAt.compareTo(a.value.createdAt);
        return byTime != 0 ? byTime : a.key.compareTo(b.key);
      });

    String? formatMealContext(
      ChatMessage message, {
      bool allowFoodMentions = false,
    }) {
      if (message.isSending ||
          message.sendFailed ||
          isPreviouslyGeneratedFollowUpRecord(message)) {
        return null;
      }

      final scan = message.scanData ?? message.analysisResult?.scan;
      final scanCategory = scan?.category?.trim().toLowerCase().replaceAll('_', '-');
      if (scanCategory == 'non-food') return null;
      final meal = message.mealLogs.isNotEmpty
          ? message.mealLogs.first
          : message.analysisResult?.meal;
      final scanName = scan?.productName.trim();
      final mealItems =
          meal?.items
              .map((item) => item.trim())
              .where((item) => item.isNotEmpty)
              .toList() ??
          const <String>[];
      final foodMentions = message.foodMentions
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
      final productName =
          (scanName?.isNotEmpty == true ? scanName : null) ??
          (mealItems.isNotEmpty ? mealItems.join(', ') : null) ??
          (allowFoodMentions && foodMentions.isNotEmpty
              ? foodMentions.join(', ')
              : null);

      if (productName == null) return null;

      final lines = <String>['Latest Meal/Scan: $productName'];

      if (scan?.scoreAvailable == true) {
        lines.add('GutGood Score: ${scan!.score}/100');
      }
      if (scan?.brand != null && scan!.brand.trim().isNotEmpty) {
        lines.add('Brand: ${scan.brand.trim()}');
      }
      if (scan?.category != null && scan!.category!.trim().isNotEmpty) {
        lines.add('Category: ${scan.category!.trim()}');
      }
      final scanItems =
          scan?.ingredients
              .map((i) => i.name.trim())
              .where((name) => name.isNotEmpty)
              .toList() ??
          const <String>[];
      final items = scanItems.isNotEmpty ? scanItems : mealItems;
      if (items.isNotEmpty) {
        lines.add('Components: ${items.join(', ')}');
      }
      final scanImpact = scan?.impact.trim();
      final mealNotes = meal?.notes?.trim();
      final impact = scanImpact?.isNotEmpty == true ? scanImpact : mealNotes;
      if (impact?.isNotEmpty == true) {
        lines.add('Summary: $impact');
      }

      return lines.join('\n');
    }

    // A structured scan or meal log is authoritative. Food mentions can also
    // come from unrelated conversation, so consult them only for legacy
    // threads that contain no structured meal/scan at all.
    for (final entry in orderedMessages) {
      final context = formatMealContext(entry.value);
      if (context != null) return context;
    }
    for (final entry in orderedMessages) {
      final context = formatMealContext(entry.value, allowFoodMentions: true);
      if (context != null) return context;
    }
    return null;
  }

  /// Extracts the canonical name from [buildLatestMealContext] for swap
  /// validation, preventing alternatives from being anchored to an older meal.
  static String? latestMealName(List<ChatMessage> messages) {
    final context = buildLatestMealContext(messages);
    if (context == null) return null;
    final firstLine = context.split('\n').first.trim();
    final match = RegExp(
      r'^Latest Meal/Scan:\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(firstLine);
    final name = match?.group(1)?.trim();
    return name == null || name.isEmpty ? null : name;
  }
}
