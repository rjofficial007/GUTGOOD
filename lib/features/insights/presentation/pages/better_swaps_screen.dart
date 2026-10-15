import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/chat/domain/repositories/chat_repository.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/insights/presentation/pages/swap_detail_screen.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/insights/presentation/widgets/insight_feed/insight_ui_kit.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/swap_recommendation_firestore_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// Better Food Swaps — Ultra-Polished, fully dynamic & compact UI/UX matching mockup.
class BetterSwapsScreen extends StatefulWidget {
  const BetterSwapsScreen({super.key, required this.swap, this.insight});

  final FoodSwap swap;
  final AIInsight? insight;

  @override
  State<BetterSwapsScreen> createState() => _BetterSwapsScreenState();
}

class _BetterSwapsScreenState extends State<BetterSwapsScreen> {
  String _selectedCategory = 'All Swaps';
  bool _didRequestAlternatives = false;
  bool _isLoadingAlternatives = false;
  bool _alternativeRequestFailed = false;
  List<SwapAlternative> _generatedAlternatives = const [];
  String? _matchedScanHistoryIdForSync;
  ChatMessage? _matchedChatMessageForSync;

  AIInsight? _insightOf(BuildContext context) {
    try {
      return widget.insight ?? context.read<InsightsNotifier>().latestInsight;
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didRequestAlternatives) {
      _didRequestAlternatives = true;
      _isLoadingAlternatives = true;
      _loadAlternatives(_insightOf(context));
    }
  }

  Future<void> _loadAlternatives(AIInsight? insight) async {
    final sourceName = widget.swap.source.name.trim();
    try {
      final savedAlternatives = await _findSavedAlternatives(sourceName);
      if (savedAlternatives.isNotEmpty) {
        AppLogger.ai(
          'Reusing ${savedAlternatives.length} saved swaps for $sourceName',
        );
        await _syncRecommendationsToSources(savedAlternatives);
        if (mounted) {
          setState(() => _generatedAlternatives = savedAlternatives);
        }
        return;
      }

      final suppliedAlternatives = _reuseExistingAlternatives(
        widget.swap.alternatives,
        sourceName,
      );
      if (suppliedAlternatives.isNotEmpty) {
        await _syncRecommendationsToSources(suppliedAlternatives);
        if (mounted) {
          setState(() => _generatedAlternatives = suppliedAlternatives);
        }
        return;
      }

      final pattern = insight?.detectedPatterns.where((candidate) {
        final source = sourceName.toLowerCase();
        return candidate.trigger.toLowerCase().trim() == source ||
            candidate.involvedFoods.any(
              (food) => food.toLowerCase().trim() == source,
            );
      }).firstOrNull;
      UserProfile? profile;
      try {
        profile = await sl<AuthFirestoreService>().getUserMetadata();
      } catch (_) {
        // Recommendations can still use the source food and logged pattern.
      }
      final requestContext = <String, Object?>{
        'food': sourceName,
        if (_sourceFoodItems(sourceName).length > 1)
          'source_name_parts': _sourceFoodItems(sourceName),
        if (pattern != null)
          'logged_observation': {
            'response': pattern.reaction,
            'observations': pattern.frequency,
            'evidence_tier': pattern.evidenceLabel,
            'description': pattern.description,
            if (pattern.involvedFoods.isNotEmpty)
              'foods_logged_together': pattern.involvedFoods.take(6).toList(),
          },
        if (profile?.goals.isNotEmpty == true) 'user_goals': profile!.goals,
        if (profile?.sensitivities.isNotEmpty == true)
          'user_sensitivities': profile!.sensitivities,
        if (profile?.lifestyle.isNotEmpty == true)
          'user_lifestyle': profile!.lifestyle,
      };
      final swapCache = sl<SwapRecommendationFirestoreService>();
      final cached = await swapCache.getCachedSwaps(
        sourceFoodName: sourceName,
        requestContext: requestContext,
        promptVersion: AiVersions.swapPromptVersion,
      );
      final cachedAlternatives = _validAlternatives(cached ?? const [], sourceName);
      if (cachedAlternatives.isNotEmpty) {
        await _syncRecommendationsToSources(cachedAlternatives);
        if (mounted) setState(() => _generatedAlternatives = cachedAlternatives);
        return;
      }

      final repository = sl<ChatRepository>();
      final response = StringBuffer();
      await for (final chunk in repository.sendMessageStream(
        systemInstruction: _swapRecommendationInstruction,
        history: const [],
        userText: ModelUtils.safeJsonEncode(requestContext),
        intent: 'meal_swaps',
        promptVersion: AiVersions.swapPromptVersion,
      )) {
        response.write(chunk);
      }
      if (repository.lastResponseTruncated) {
        throw const FormatException('The swap response was incomplete.');
      }
      final json = ModelUtils.extractJson(response.toString(), isArray: true);
      if (json == null) {
        throw const FormatException('The swap response was not valid JSON.');
      }
      final decoded = jsonDecode(json);
      if (decoded is! List) {
        throw const FormatException('The swap response was not a list.');
      }

      final alternatives = _validAlternatives(
        decoded
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .where(_hasCompleteSwapPayload)
            .map(SwapAlternative.fromMap),
        sourceName,
      );
      if (alternatives.isEmpty) {
        throw const FormatException('No complete suitable swaps were returned.');
      }
      await swapCache.saveSwaps(
        sourceFoodName: sourceName,
        requestContext: requestContext,
        promptVersion: AiVersions.swapPromptVersion,
        alternatives: alternatives,
      );
      await _syncRecommendationsToSources(alternatives);
      if (mounted) setState(() => _generatedAlternatives = alternatives);
    } catch (error) {
      AppLogger.ai('Load better food swaps failed', error: error);
      if (mounted) setState(() => _alternativeRequestFailed = true);
    } finally {
      if (mounted) setState(() => _isLoadingAlternatives = false);
    }
  }

  Future<List<SwapAlternative>> _findSavedAlternatives(
    String sourceName,
  ) async {
    if (_normalizeFoodName(sourceName).isEmpty) return const [];

    final history = sl<HistoryFirestoreService>();
    final chatHistory = sl<ChatFirestoreService>();
    final sourceIds = {
      widget.swap.id.trim(),
      widget.swap.source.foodId.trim(),
    }.where((id) => id.isNotEmpty && !_isSyntheticSourceId(id)).toList();
    final directSets = <List<SwapAlternative>>[];
    final directChatIds = <String>{};

    // A scan-backed FoodSwap carries its history document ID or barcode. Read
    // those directly first so old scans are found without scanning the history.
    for (final id in sourceIds) {
      try {
        final scan = await history.getScanById(id);
        if (scan != null && _scanMatchesFood(scan, sourceName)) {
          _rememberScanForSync(scan);
          final chatMessageId = scan.chatMessageId?.trim();
          if (chatMessageId != null && chatMessageId.isNotEmpty) {
            directChatIds.add(chatMessageId);
          }
          final alternatives = _alternativesFromScan(scan, sourceName);
          if (alternatives.isNotEmpty) {
            directSets.add(alternatives);
          }
        }
        if (RegExp(r'^\d{8,14}$').hasMatch(id)) {
          final barcodeScan = await history.getLatestScanByBarcode(id);
          if (barcodeScan != null && _scanMatchesFood(barcodeScan, sourceName)) {
            _rememberScanForSync(barcodeScan);
            final chatMessageId = barcodeScan.chatMessageId?.trim();
            if (chatMessageId != null && chatMessageId.isNotEmpty) {
              directChatIds.add(chatMessageId);
            }
            final alternatives = _alternativesFromScan(barcodeScan, sourceName);
            if (alternatives.isNotEmpty) {
              directSets.add(alternatives);
            }
          }
        }
      } catch (error) {
        AppLogger.firestore('Could not read saved swaps for scan $id', error: error);
      }
    }

    // Insight-created FoodSwaps have no scan ID. Search exact food-name fields
    // as well as recent records so older matching recommendations are found.
    final foodNameTerms = <String>{
      sourceName,
      sourceName.toLowerCase(),
      ..._sourceFoodItems(sourceName),
      ..._sourceFoodItems(sourceName).map((food) => food.toLowerCase()),
    }.where((name) => name.trim().isNotEmpty).toList();
    final scansResults = await Future.wait([
      history.getScanHistory(limit: 100),
      history.getScansByProductNames(foodNameTerms),
    ]);
    final messagesResults = await Future.wait([
      chatHistory.getMessages(limit: 100),
      chatHistory.getMessagesMentioningFoods(foodNameTerms),
    ]);
    final scansById = <String, ScanResult>{};
    for (final scan in scansResults.expand((result) => result)) {
      final key = scan.scanId ??
          scan.barcode ??
          '${_normalizeFoodName(scan.productName)}_${scan.createdAt.toIso8601String()}';
      scansById[key] = scan;
    }
    final messagesById = <String, ChatMessage>{};
    for (final message in messagesResults.expand((result) => result)) {
      final key = message.localId.isNotEmpty
          ? message.localId
          : '${message.createdAt.toIso8601String()}_${message.role}_${message.text}';
      messagesById[key] = message;
    }

    final savedSets = <List<SwapAlternative>>[];
    for (final scan in scansById.values) {
      if (!_scanMatchesFood(scan, sourceName)) continue;
      _rememberScanForSync(scan);
      final alternatives = _alternativesFromScan(scan, sourceName);
      if (alternatives.isNotEmpty) savedSets.add(alternatives);
    }
    for (final messageId in directChatIds) {
      try {
        final message = await chatHistory.getMessageById(messageId);
        if (message == null || message.role != 'ai') continue;
        final alternatives = _alternativesFromChatMessage(message, sourceName);
        if (alternatives.isNotEmpty) {
          _matchedChatMessageForSync ??= message;
          savedSets.add(alternatives);
        } else if (_chatMessageMatchesFood(message, sourceName)) {
          _matchedChatMessageForSync ??= message;
        }
      } catch (error) {
        AppLogger.firestore(
          'Could not read saved swaps for chat message $messageId',
          error: error,
        );
      }
    }
    for (final message in messagesById.values) {
      if (message.role != 'ai') continue;
      final alternatives = _alternativesFromChatMessage(message, sourceName);
      if (alternatives.isNotEmpty) {
        _matchedChatMessageForSync ??= message;
        savedSets.add(alternatives);
      } else if (_chatMessageMatchesFood(message, sourceName)) {
        _matchedChatMessageForSync ??= message;
      }
    }
    savedSets.addAll(directSets);

    if (savedSets.isEmpty) return const [];
    // Prefer the saved set with the most distinct recommendations; ties keep
    // the first matching source record.
    var bestSet = savedSets.first;
    for (final savedSet in savedSets.skip(1)) {
      if (savedSet.length > bestSet.length) {
        bestSet = savedSet;
      }
    }
    return bestSet;
  }

  bool _isSyntheticSourceId(String id) {
    final normalized = id.toLowerCase().trim();
    return normalized == 'food_trigger' ||
        normalized.startsWith('swap_') ||
        normalized.startsWith('food_alt_');
  }

  String _normalizeFoodName(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[^a-z0-9]+'), ' ')
      .trim();

  bool _sameFoodName(String candidate, String sourceName) {
    final candidateKey = _normalizeFoodName(candidate);
    return candidateKey.isNotEmpty &&
        candidateKey == _normalizeFoodName(sourceName);
  }

  bool _scanMatchesFood(ScanResult scan, String sourceName) {
    final linkedSwap = scan.effectiveFoodSwap;
    final sourceIdKeys = {widget.swap.id, widget.swap.source.foodId}
        .where((id) => id.trim().isNotEmpty && !_isSyntheticSourceId(id))
        .map(_normalizeFoodName)
        .toSet();
    final scanIdKeys = {
      scan.scanId ?? '',
      scan.barcode ?? '',
      scan.productName,
      linkedSwap?.id ?? '',
      linkedSwap?.source.foodId ?? '',
    }
        .where((id) => id.trim().isNotEmpty)
        .map(_normalizeFoodName)
        .toSet();
    if (sourceIdKeys.intersection(scanIdKeys).isNotEmpty) return true;
    return _sameFoodName(scan.productName, sourceName) ||
        _sameFoodName(linkedSwap?.source.name ?? '', sourceName);
  }

  void _rememberScanForSync(ScanResult scan) {
    final scanId = scan.scanId?.trim();
    if (scanId != null && scanId.isNotEmpty) {
      _matchedScanHistoryIdForSync ??= scanId;
    }
  }

  List<SwapAlternative> _alternativesFromScan(
    ScanResult scan,
    String sourceName,
  ) => _reuseExistingAlternatives(
    [
      ...?scan.effectiveFoodSwap?.alternatives,
      ...scan.swaps.map((swap) => swap.toAlternative()),
    ],
    sourceName,
  );

  List<SwapAlternative> _alternativesFromChatMessage(
    ChatMessage message,
    String sourceName,
  ) {
    final scan = message.scanData ?? message.analysisResult?.scan;
    final alternatives = <SwapAlternative>[
      ...?message.swapData?.map((swap) => swap.toAlternative()),
      ...?message.analysisResult?.swaps.map((swap) => swap.toAlternative()),
      ...?scan?.effectiveFoodSwap?.alternatives,
    ];
    if (alternatives.isEmpty) return const [];

    final sourceMatches = _chatMessageMatchesFood(message, sourceName);
    final replacementsMatch = alternatives.any((alternative) {
      final replaces = alternative.replaces ?? '';
      return _sameFoodName(replaces, sourceName) ||
          _sourceFoodItems(sourceName).any(
            (food) => _sameFoodName(replaces, food),
          );
    });
    if (!sourceMatches && !replacementsMatch) return const [];
    return _reuseExistingAlternatives(alternatives, sourceName);
  }

  bool _chatMessageMatchesFood(ChatMessage message, String sourceName) {
    final scan = message.scanData ?? message.analysisResult?.scan;
    return _sameFoodName(scan?.productName ?? '', sourceName) ||
        _sameFoodName(
          scan?.effectiveFoodSwap?.source.name ?? '',
          sourceName,
        ) ||
        message.mealLogs
            .expand((meal) => meal.items)
            .any((food) => _sameFoodName(food, sourceName)) ||
        message.foodMentions.any(
          (food) => _sameFoodName(food, sourceName),
        );
  }

  Future<void> _syncRecommendationsToSources(
    List<SwapAlternative> alternatives,
  ) async {
    final additions = alternatives
        .map((alternative) => ProductSwap.fromMap(alternative.toMap()))
        .toList();
    if (additions.isEmpty) return;

    try {
      final scanId = _matchedScanHistoryIdForSync;
      if (scanId?.isNotEmpty == true) {
        await sl<HistoryFirestoreService>().appendScanSwaps(
          scanId: scanId!,
          swaps: additions,
        );
      }

      final message = _matchedChatMessageForSync;
      if (message == null || message.localId.trim().isEmpty) return;
      final scan = message.scanData ?? message.analysisResult?.scan;
      final existing = <ProductSwap>[
        ...?message.swapData,
        ...?message.analysisResult?.swaps,
        ...?scan?.swaps,
      ];
      final merged = _mergeSwapRecords(existing, additions);
      if (merged.length == _mergeSwapRecords(existing, const []).length) return;

      final updatedScan = scan?.copyWith(swaps: merged);
      final updatedAnalysis = message.analysisResult?.copyWith(
        swaps: merged,
        scan: updatedScan,
      );
      final updatedMessage = message.copyWith(
        scanData: updatedScan,
        swapData: merged,
        analysisResult: updatedAnalysis,
        isSwap: true,
      );
      await sl<ChatFirestoreService>().saveMessage(updatedMessage);
    } catch (error, stackTrace) {
      AppLogger.error(
        'Could not sync Better Food Swaps to scan/chat history',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  List<ProductSwap> _mergeSwapRecords(
    Iterable<ProductSwap> existing,
    Iterable<ProductSwap> additions,
  ) {
    final merged = <ProductSwap>[];
    final names = <String>{};
    final barcodes = <String>{};
    for (final swap in [...existing, ...additions]) {
      final name = _normalizeFoodName(swap.title);
      final barcode = swap.barcode?.trim() ?? '';
      if (name.isEmpty ||
          names.contains(name) ||
          (barcode.isNotEmpty && barcodes.contains(barcode))) {
        continue;
      }
      names.add(name);
      if (barcode.isNotEmpty) barcodes.add(barcode);
      merged.add(swap);
    }
    return merged;
  }

  List<SwapAlternative> _reuseExistingAlternatives(
    Iterable<SwapAlternative> candidates,
    String sourceName,
  ) {
    final sourceKey = _normalizeFoodName(sourceName);
    final seen = <String>{};
    return candidates.where((alternative) {
      final name = _normalizeFoodName(alternative.name);
      return name.isNotEmpty && name != sourceKey && seen.add(name);
    }).toList();
  }

  List<SwapAlternative> _validAlternatives(
    Iterable<SwapAlternative> candidates,
    String sourceName,
  ) {
    final source = sourceName.trim().toLowerCase();
    final replacementTargets = _sourceFoodItems(sourceName)
        .map((food) => food.toLowerCase())
        .toSet()
      ..add(source);
    final names = <String>{};
    final valid = normalizeSwapCards(
      candidates.map((alternative) => ProductSwap.fromMap(alternative.toMap())).toList(),
      const [],
      sourceFoodName: sourceName,
    ).map((swap) => swap.toAlternative())
        .where((alternative) {
          final name = alternative.name.trim().toLowerCase();
          return name.isNotEmpty &&
              name != source &&
              alternative.reason?.trim().isNotEmpty == true &&
              replacementTargets.contains(
                alternative.replaces?.trim().toLowerCase(),
              ) &&
              alternative.category.trim().isNotEmpty &&
              alternative.tag?.trim().isNotEmpty == true &&
              alternative.imageKeyword?.trim().isNotEmpty == true &&
              alternative.whyBetterOption?.trim().isNotEmpty == true &&
              names.add(name);
        })
        .take(4)
        .toList();
    return valid;
  }

  /// Insight summaries can group separate logged foods in one comma-separated
  /// label. Allow each swap to identify the exact food it replaces while still
  /// keeping the full label as a valid target for a composite meal.
  List<String> _sourceFoodItems(String sourceName) => sourceName
      .split(',')
      .map((food) => food.trim())
      .where((food) => food.isNotEmpty)
      .toList();

  bool _hasCompleteSwapPayload(Map<String, dynamic> item) {
    const requiredFields = [
      'name',
      'replaces',
      'reason',
      'category',
      'tag',
      'imageKeyword',
      'imageUrl',
      'barcode',
      'nutriscore',
      'impactLevel',
      'benefitTags',
      'structuredBenefits',
      'whyBetterOption',
      'nutrition',
    ];
    const nutritionFields = [
      'calories',
      'protein',
      'totalFat',
      'carbohydrates',
      'fiber',
      'sugars',
      'saturatedFat',
      'sodium',
      'servingSize',
      'basis',
    ];
    bool hasText(String key) => item[key]?.toString().trim().isNotEmpty == true;

    if (!requiredFields.every(item.containsKey) ||
        ![
          'name',
          'replaces',
          'reason',
          'category',
          'tag',
          'imageKeyword',
          'impactLevel',
          'whyBetterOption',
        ].every(hasText) ||
        item['benefitTags'] is! List ||
        item['structuredBenefits'] is! List ||
        item['nutrition'] is! Map) {
      return false;
    }
    final nutrition = Map<String, dynamic>.from(item['nutrition'] as Map);
    if (!nutritionFields.every(nutrition.containsKey)) return false;
    final benefits = item['structuredBenefits'] as List;
    return benefits.every(
      (benefit) =>
          benefit is Map &&
          const ['title', 'description', 'icon'].every(
            (field) => benefit.containsKey(field),
          ),
    );
  }

  void _retryAlternatives(AIInsight? insight) {
    setState(() {
      _alternativeRequestFailed = false;
      _isLoadingAlternatives = true;
    });
    _loadAlternatives(insight);
  }

  @override
  Widget build(BuildContext context) {
    final insight = _insightOf(context);
    final foodName = widget.swap.source.name;
    final imageUrl = widget.swap.source.imageUrl;
    final alternatives = _generatedAlternatives.isNotEmpty
        ? _generatedAlternatives
        : _validAlternatives(widget.swap.alternatives, foodName);

    // Dynamic pattern matching
    final matchingPattern = insight?.detectedPatterns
        .where(
          (p) =>
              p.involvedFoods.any(
                (f) => f.toLowerCase().trim() == foodName.toLowerCase().trim(),
              ) ||
              p.trigger.toLowerCase().trim() == foodName.toLowerCase().trim(),
        )
        .firstOrNull;

    // Dynamic trigger matching
    final matchingTrigger = insight?.triggerFoods
        .where(
          (f) => f.name.toLowerCase().trim() == foodName.toLowerCase().trim(),
        )
        .firstOrNull;

    final hasPersonalEvidence =
        matchingPattern != null || matchingTrigger != null;
    final isPositiveObservation =
        matchingPattern?.impactDirection.toLowerCase() == 'positive';
    final heroSubtitle = matchingPattern?.reaction.isNotEmpty == true
        ? 'Linked to ${matchingPattern!.reaction.toLowerCase()} in your logs.'
        : (matchingTrigger?.effect.isNotEmpty == true
              ? matchingTrigger!.effect
              : 'No personal association has been established from your logs.');

    final heroTags = <String>[
      if (matchingPattern != null && matchingPattern.frequency > 0)
        '${matchingPattern.frequency}x Observed',
      if (matchingPattern?.reaction.isNotEmpty == true)
        matchingPattern!.reaction,
      if (matchingTrigger?.effect.isNotEmpty == true) matchingTrigger!.effect,
    ];

    // Dynamic Why affect you explanation
    final whyExplanation = (matchingPattern?.description.isNotEmpty == true)
        ? matchingPattern!.description
        : (matchingTrigger?.effect.isNotEmpty == true
              ? '$foodName (${matchingTrigger!.effect}) may place additional strain on your digestive system based on your meal logs.'
              : 'This is a general food alternative. Your logs do not yet show enough evidence to explain how the source food affects you.');

    final categoryLabels = <String, String>{};
    for (final alternative in alternatives) {
      final category = alternative.category.trim();
      if (category.isNotEmpty) {
        categoryLabels.putIfAbsent(category.toLowerCase(), () => category);
      }
    }
    final categories = <String>['All Swaps', ...categoryLabels.values];

    if (!categories.contains(_selectedCategory)) {
      _selectedCategory = 'All Swaps';
    }

    final filteredAlternatives = alternatives.where((alt) {
      if (_selectedCategory == 'All Swaps') return true;
      return alt.category.toLowerCase() == _selectedCategory.toLowerCase();
    }).toList();

    final scaffoldBg = context.appColorScheme.cardBackground;

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          GutSliverAppBar(
            title: 'Better food swaps',
            centerTitle: true,
            showBrandingIcon: false,
            backgroundColor: scaffoldBg,
            backgroundOpacity: 1.0,
          ),

          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 0.w, 16.w, 24.w),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // 1. TRIGGER FOOD HERO CARD
                _buildTriggerHeroCard(
                  context,
                  foodName,
                  imageUrl,
                  heroSubtitle,
                  heroTags,
                  hasPersonalEvidence: hasPersonalEvidence,
                  isPositiveObservation: isPositiveObservation,
                ),
                Gap.h12,

                // 2. WHY THIS MAY AFFECT YOU CARD
                _buildWhyAffectYouCard(
                  context,
                  whyExplanation,
                  hasPersonalEvidence: hasPersonalEvidence,
                ),
                Gap.h12,

                // 3. CATEGORY FILTER PILLS (Removed the extra Gap.h12 here)
                if (categories.length > 1)
                  _buildCategoryFilters(context, categories),
                Gap.h12,
                // 4. ALTERNATIVES GRID (2 columns)
                if (filteredAlternatives.isNotEmpty)
                  _buildAlternativesGrid(
                    context,
                    filteredAlternatives,
                    foodName,
                  )
                else if (_isLoadingAlternatives)
                  _buildLoadingState(context)
                else
                  _buildEmptyState(
                    context,
                    onRetry: _alternativeRequestFailed
                        ? () => _retryAlternatives(insight)
                        : null,
                  ),

                Gap.h16,

                // 5. GUIDANCE BANNER
                _buildGuidanceBanner(context),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  /// 1. Trigger Food Hero Card
  Widget _buildTriggerHeroCard(
    BuildContext context,
    String foodName,
    String? imageUrl,
    String subtitle,
    List<String> tags, {
    required bool hasPersonalEvidence,
    required bool isPositiveObservation,
  }) => Container(
    height:
        180.w *
        (MediaQuery.textScalerOf(context).scale(16) / 16)
            .clamp(1.0, double.infinity)
            .toDouble(),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20.w),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.08),
          blurRadius: 8.w,
          offset: Offset(0, 3.w),
        ),
      ],
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      fit: StackFit.expand,
      children: [
        InsightUiKit.foodImage(
          foodName,
          imageUrl: imageUrl,
          fit: BoxFit.cover,
          placeholder: Container(color: const Color(0xFF1E293B)),
          errorWidget: Container(color: const Color(0xFF1E293B)),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.2),
                Colors.black.withValues(alpha: 0.88),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(14.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 8.w,
                    vertical: 4.w,
                  ),
                  decoration: BoxDecoration(
                    color: hasPersonalEvidence
                        ? (isPositiveObservation
                              ? const Color(0xFF15803D)
                              : const Color(0xFFDC2626))
                        : const Color(0xFF475569),
                    borderRadius: BorderRadius.circular(100.w),
                  ),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4.w,
                    children: [
                      Icon(
                        isPositiveObservation
                            ? LucideIcons.leaf
                            : LucideIcons.triangleAlert,
                        size: 14.w,
                        color: Colors.white,
                      ),
                      Text(
                        isPositiveObservation
                            ? 'Supportive observation'
                            : (hasPersonalEvidence
                                  ? 'Observed in your logs'
                                  : 'General alternative'),
                        softWrap: true,
                        style: AppTextStyles.resolve(
                              AppTextRole.caption,
                              display: false,
                              weight: AppTextWeight.semibold,
                              height: 1.2,
                            )
                            .copyWith(
                              color: Colors.white,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    foodName,
                    softWrap: true,
                    style: AppTextStyles.resolve(
                          AppTextRole.body18,
                          display: false,
                          weight: AppTextWeight.semibold,
                          height: 1.15,
                          letterSpacing: 0,
                        )
                        .copyWith(
                          color: Colors.white,
                        ),
                  ),
                  Gap.h2,
                  Text(
                    subtitle,
                    softWrap: true,
                    style: AppTextStyles.resolve(
                          AppTextRole.caption,
                          display: false,
                          weight: AppTextWeight.medium,
                        )
                        .copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                  ),
                  Gap.h8,
                  Wrap(
                    spacing: 5.w,
                    runSpacing: 4.w,
                    children: [
                      for (final tag in tags) _HeroTagPill(label: tag),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// 2. "Why this may affect you" Card
  Widget _buildWhyAffectYouCard(
    BuildContext context,
    String explanation, {
    required bool hasPersonalEvidence,
  }) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(16.w),
        border: Border.all(color: theme.border, width: 1.w),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32.w,
            height: 32.w,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFFD97706).withValues(alpha: 0.20)
                  : const Color(0xFFFEF3C7),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              LucideIcons.lightbulb,
              size: 16.w,
              color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
            ),
          ),
          Gap.w10,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasPersonalEvidence
                      ? 'What your logs show'
                      : 'About this alternative',
                  style: AppTextStyles.resolve(
                        AppTextRole.footnote,
                        display: false,
                        weight: AppTextWeight.bold,
                      )
                      .copyWith(
                        color: theme.textPrimary,
                      ),
                ),
                Gap.h3,
                Text(
                  explanation,
                  style: AppTextStyles.resolve(
                        AppTextRole.caption,
                        display: false,
                        weight: AppTextWeight.medium,
                        height: 1.3,
                      )
                      .copyWith(
                        color: theme.textSecondary,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 3. Category Filter Pills (Matching exact Insights tab bar style)
  Widget _buildCategoryFilters(BuildContext context, List<String> categories) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final theme = context.insightTheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) Gap.w8,
            Semantics(
              label: categories[i],
              button: true,
              selected: categories[i] == _selectedCategory,
              onTap: () => setState(() => _selectedCategory = categories[i]),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => setState(() => _selectedCategory = categories[i]),
                behavior: HitTestBehavior.opaque,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: isCupertino ? 44 : 0),
                  child: SizedBox(
                    height: isCupertino ? 44 : null,
                    child: Center(
                      heightFactor: isCupertino ? null : 1,
                      child: AnimatedContainer(
                        duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 200)),
                        curve: Curves.easeOut,
                        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.w),
                        decoration: BoxDecoration(
                          color: categories[i] == _selectedCategory
                              ? (isDark ? Colors.white : const Color(0xFF171717))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(100.w),
                          border: Border.all(
                            color: categories[i] == _selectedCategory
                                ? (isDark ? Colors.white : const Color(0xFF171717))
                                : theme.border,
                            width: 1.w,
                          ),
                          boxShadow: categories[i] == _selectedCategory
                              ? [
                                  BoxShadow(
                                    color:
                                        (isDark
                                                ? Colors.black
                                                : const Color(0xFF17171B))
                                            .withValues(alpha: 0.15),
                                    blurRadius: 4.w,
                                    offset: Offset(0, 2.w),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          categories[i],
                          style: AppTextStyles.resolve(
                                AppTextRole.caption,
                                display: false,
                                weight: categories[i] == _selectedCategory
                                ? AppTextWeight.bold
                                : AppTextWeight.semibold,
                                letterSpacing: 0,
                              )
                              .copyWith(
                                color: categories[i] == _selectedCategory
                                ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                                : theme.textSecondary,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 5. Alternatives Grid (2 columns)
  Widget _buildAlternativesGrid(
    BuildContext context,
    List<SwapAlternative> alternatives,
    String foodName,
  ) => GridView.builder(
    padding:
        EdgeInsets.zero, // Added padding zero to kill default GridView margins
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      crossAxisSpacing: 10.w,
      mainAxisSpacing: 10.w,
      childAspectRatio:
          0.74 /
          (MediaQuery.textScalerOf(context).scale(16) / 16)
              .clamp(1.0, double.infinity)
              .toDouble(),
    ),
    itemCount: alternatives.length,
    itemBuilder: (context, index) {
      final alt = alternatives[index];
      return _SwapCardItem(alt: alt, sourceFoodName: foodName);
    },
  );

  Widget _buildLoadingState(BuildContext context) => Semantics(
      label: 'Loading food swap options',
      liveRegion: true,
      child: ExcludeSemantics(
        child: GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10.w,
            mainAxisSpacing: 10.w,
            childAspectRatio: 0.74 /
                (MediaQuery.textScalerOf(context).scale(16) / 16)
                    .clamp(1.0, double.infinity)
                    .toDouble(),
          ),
          itemCount: 4,
          itemBuilder: (context, index) => const _SwapAlternativeSkeletonCard(),
        ),
      ),
    );

  Widget _buildEmptyState(BuildContext context, {VoidCallback? onRetry}) {
    final theme = context.insightTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(16.w),
        border: Border.all(color: theme.border),
      ),
      child: Column(
        children: [
          Text(
            _alternativeRequestFailed
                ? 'Couldn’t load food-matched options right now.'
                : 'No suitable alternatives were returned for this food.',
            textAlign: TextAlign.center,
            style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  display: false,
                )
                .copyWith(
                  color: theme.textSecondary,
                ),
          ),
          if (onRetry != null) ...[
            Gap.h10,
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGuidanceBanner(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(16.w),
        border: Border.all(color: theme.border),
      ),
      child: Row(
        children: [
          Container(
            width: 26.w,
            height: 26.w,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFFD97706).withValues(alpha: 0.20)
                  : const Color(0xFFFEF3C7),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              LucideIcons.lightbulb,
              size: 13.w,
              color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
            ),
          ),
          Gap.w10,
          Expanded(
            child: Text(
              'Try one swap at a time to accurately observe how your digestion responds.',
              style: AppTextStyles.resolve(
                    AppTextRole.caption2,
                    display: false,
                    height: 1.3,
                  )
                  .copyWith(
                    color: theme.textSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  static const _swapRecommendationInstruction =
      '''You suggest practical, meaningfully healthier food alternatives for the exact source food or meal in the request. Return ONLY a JSON array of exactly 4 distinct, complete alternatives; never return null, [], fewer than 4, null entries, or incomplete objects. Generate at least 8 candidates internally and choose the 4 best. source_name_parts is only the source label split at commas; first decide whether the food value names a list of separate foods or a composite dish. For a list of separate foods such as Red Wine, Dark Chocolate, set replaces to the exact listed food each suggestion replaces and keep its food type and role (for example, beverage for beverage, snack for snack). Distribute the 4 suggestions across the listed foods when useful. For a named composite dish or full meal, set replaces to the complete source and follow the complete-dish rules below; do not swap it for a component or side. The logged observation is personal context only; it is an association, not proof that the food caused a response. Never claim to treat, prevent, or relieve symptoms or disease. Do not recommend eliminating foods or infer allergies. Match the source's complete dish family, meal role, and format: a full meal gets another complete meal of the same kind, a drink gets drinks, and a packaged product keeps the same product type. For example, replace seafood paella with another complete paella or comparable rice-based main, not a standalone vegetable stir-fry, a side salad, plain rice, or vegetables as an add-on. Never swap a complete dish for a side, topping, ingredient, or add-on. Use the user's logged goals, sensitivities, and lifestyle factors when provided. Prefer practical alternatives that fit those preferences and offer a sensible nutritional upgrade; when source nutrition is unavailable, do not claim specific nutrient reductions or superiority. Set category to the alternative's actual dish type, not a generic value like meal. Every object must include foodId, name, replaces, reason, category, tag, imageKeyword, imageUrl, barcode, nutriscore, impactLevel, benefitTags, structuredBenefits, whyBetterOption, and nutrition; do not leave required strings blank. Provide exactly 3 non-empty structuredBenefits with title, one-sentence description, and icon (leaf, dumbbell, arrow_down, or flame); benefitTags must contain the same 3 titles. Keep benefits practical and specific without unsupported health claims. Nutrition must include calories, protein, totalFat, carbohydrates, fiber, sugars, saturatedFat, sodium, servingSize, and basis. Supply conservative typical-serving estimates for every nutrition value, with units and an explicit estimate basis; never present them as measured or product-specific. Only imageUrl, barcode, and nutriscore may be null when no trusted value is supplied; never invent those facts. Use a useful imageKeyword for every alternative. Do not claim lower/higher/fewer nutrient or additive values unless the source and alternative data support the comparison. Never infer symptom relief, easier digestion, or sustained energy from a food name.''';
}

class _HeroTagPill extends StatelessWidget {
  const _HeroTagPill({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.w),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(100.w),
    ),
    child: Text(
      label,
      style: AppTextStyles.resolve(
            AppTextRole.caption2,
            display: false,
            weight: AppTextWeight.semibold,
          )
          .copyWith(
            color: Colors.white,
          ),
    ),
  );
}

class _BenefitData {
  const _BenefitData({required this.label, required this.icon});
  final String label;
  final IconData icon;
}

class _SwapAlternativeSkeletonCard extends StatelessWidget {
  const _SwapAlternativeSkeletonCard();

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final placeholder = theme.cardSubtle;

    return Container(
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(16.w),
        border: Border.all(color: theme.border, width: 1.w),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: double.infinity, height: 90.w, color: placeholder),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(8.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _SwapSkeletonBar(width: 90.w, height: 12.w, color: placeholder),
                    Gap.h8,
                    _SwapSkeletonBar(width: double.infinity, height: 9.w, color: placeholder),
                    Gap.h5,
                    _SwapSkeletonBar(width: 62.w, height: 9.w, color: placeholder),
                    Gap.h8,
                    Row(children: [
                      _SwapSkeletonBar(width: 48.w, height: 18.w, color: placeholder),
                      Gap.w5,
                      _SwapSkeletonBar(width: 44.w, height: 18.w, color: placeholder),
                    ]),
                  ]),
                  _SwapSkeletonBar(width: double.infinity, height: 28.w, color: placeholder),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwapSkeletonBar extends StatelessWidget {
  const _SwapSkeletonBar({required this.width, required this.height, required this.color});

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6.w)),
  );
}

class _SwapCardItem extends StatelessWidget {
  const _SwapCardItem({required this.alt, required this.sourceFoodName});
  final SwapAlternative alt;
  final String sourceFoodName;

  IconData _parseIcon(String raw) {
    final lower = raw.toLowerCase().trim();
    if (lower.contains('dumbbell') ||
        lower.contains('protein') ||
        lower.contains('muscle')) {
      return LucideIcons.dumbbell;
    }
    if (lower.contains('sprout') ||
        lower.contains('fiber') ||
        lower.contains('motility')) {
      return LucideIcons.sprout;
    }
    if (lower.contains('flame') ||
        lower.contains('calor') ||
        lower.contains('burn')) {
      return LucideIcons.flame;
    }
    if (lower.contains('sun') ||
        lower.contains('light') ||
        lower.contains('energy')) {
      return LucideIcons.sun;
    }
    if (lower.contains('shield') ||
        lower.contains('prebiotic') ||
        lower.contains('microbiome')) {
      return LucideIcons.shield;
    }
    if (lower.contains('droplet') ||
        lower.contains('water') ||
        lower.contains('hydrat')) {
      return LucideIcons.droplet;
    }
    if (lower.contains('arrow') || lower.contains('down')) {
      return LucideIcons.arrowDown;
    }
    return LucideIcons.leaf;
  }

  List<_BenefitData> _deriveBenefits(SwapAlternative alt) {
    if (alt.benefits.isNotEmpty) {
      return [
        for (final b in alt.benefits.take(2))
          _BenefitData(label: b.title, icon: _parseIcon(b.icon)),
      ];
    }

    final benefits = <_BenefitData>[];
    final reasonLower = (alt.reason ?? '').toLowerCase();
    if (reasonLower.contains('protein')) {
      benefits.add(
        const _BenefitData(label: 'Higher protein', icon: LucideIcons.dumbbell),
      );
    }
    if (reasonLower.contains('fat') || reasonLower.contains('saturat')) {
      benefits.add(
        const _BenefitData(label: 'Lower in fat', icon: LucideIcons.leaf),
      );
    }
    if (reasonLower.contains('fiber') || reasonLower.contains('plant')) {
      benefits.add(
        const _BenefitData(label: 'High fiber', icon: LucideIcons.sprout),
      );
    }
    if (reasonLower.contains('calor') || reasonLower.contains('light')) {
      benefits.add(
        const _BenefitData(label: 'Lower calories', icon: LucideIcons.flame),
      );
    }
    if (reasonLower.contains('process') ||
        reasonLower.contains('whole') ||
        reasonLower.contains('natural')) {
      benefits.add(
        const _BenefitData(label: 'Less processed', icon: LucideIcons.sparkles),
      );
    }
    return benefits.take(2).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageUrl = alt.imageUrl;
    final benefits = _deriveBenefits(alt);

    void openDetails() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SwapDetailScreen(
            alternative: alt,
            sourceFoodName: sourceFoodName,
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Try ${alt.name} swap',
      onTap: openDetails,
      onTapHint: 'Opens swap details',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: openDetails,
        child: Container(
          decoration: BoxDecoration(
            color: theme.card,
            borderRadius: BorderRadius.circular(16.w),
            border: Border.all(color: theme.border, width: 1.w),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
                blurRadius: 4.w,
                offset: Offset(0, 2.w),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Food Image
              InsightUiKit.foodImage(
                alt.name,
                imageUrl: imageUrl,
                height: 90.w,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: Container(color: theme.cardSubtle),
                errorWidget: Container(
                  color: isDark
                      ? const Color(0xFF22C55E).withValues(alpha: 0.2)
                      : const Color(0xFFDCFCE7),
                  child: Icon(
                    LucideIcons.utensils,
                    size: 22.w,
                    color: isDark
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFF15803D),
                  ),
                ),
              ),

              // Content Area
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(8.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title
                          Text(
                            alt.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                            style: AppTextStyles.resolve(
                                  AppTextRole.caption,
                                  display: false,
                                  weight: AppTextWeight.bold,
                                  height: 1.15,
                                )
                                .copyWith(
                                  color: theme.textPrimary,
                                ),
                          ),
                          Gap.h2,
                          // Description
                          Text(
                            alt.reason?.trim().isNotEmpty == true
                                ? alt.reason!
                                : 'No comparison details are available for this alternative yet.',
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            softWrap: true,
                            style: AppTextStyles.resolve(
                                  AppTextRole.caption2,
                                  display: false,
                                  height: 1.2,
                                )
                                .copyWith(
                                  color: theme.textSecondary,
                                ),
                          ),
                          Gap.h4,
                          // Benefit pills row
                          Wrap(
                            spacing: 4.w,
                            runSpacing: 3.w,
                            children: [
                              for (final b in benefits)
                                _BenefitPill(label: b.label, icon: b.icon),
                            ],
                          ),
                        ],
                      ),

                      // One card-level action; this pill is its visual CTA, not a nested button.
                      SizedBox(
                        width: double.infinity,
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 7.w),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF059669)
                                : const Color(0xFF064E3B),
                            borderRadius: BorderRadius.circular(100.w),
                          ),
                          child: Center(
                            child: Text(
                              '+ Try This Swap',
                              style: AppTextStyles.resolve(
                                    AppTextRole.caption2,
                                    display: false,
                                    weight: AppTextWeight.bold,
                                    letterSpacing: 0,
                                  )
                                  .copyWith(
                                    color: Colors.white,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BenefitPill extends StatelessWidget {
  const _BenefitPill({required this.label, required this.icon});
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.w),
      decoration: BoxDecoration(
        color: isDark ? theme.cardSubtle : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6.w),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 12.w,
            color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
          ),
          Gap.w4,
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: true,
              style: AppTextStyles.resolve(
                    AppTextRole.caption2,
                    display: false,
                    weight: AppTextWeight.semibold,
                    height: 1.2,
                  )
                  .copyWith(
                    color: theme.textPrimary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
