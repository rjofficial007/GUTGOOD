import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/chat/chat_message.dart';
import 'package:gutgood/core/models/journal/symptom_log.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/core/models/scans/scanner_mode.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/ai_display_text.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/utils/haptic_helper.dart';
import 'package:gutgood/core/utils/insight_pattern_visuals.dart';
import 'package:gutgood/core/utils/narrative_text.dart';
import 'package:gutgood/core/utils/network_helper.dart';
import 'package:gutgood/core/widgets/chat/image_preview_dialog.dart';
import 'package:gutgood/core/widgets/chat/registry_food_image.dart';
import 'package:gutgood/core/widgets/chat/thinking_indicator.dart';
import 'package:gutgood/core/widgets/gut_chip.dart';
import 'package:gutgood/core/widgets/scan_result_inline_card.dart';
import 'package:gutgood/core/widgets/swap_it_container.dart';
import 'package:gutgood/features/chat/presentation/widgets/cycle_sync_chat_card.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.text,
    required this.isUser,
    required this.createdAt,
    this.isLoading = false,
    this.imageUrls = const [],
    this.imageHashes = const [],
    this.localImages,
    this.isSending = false,
    this.sendFailed = false,
    this.isQueued = false,
    this.isStreaming = false,
    this.errorKind = ChatErrorKind.none,
    this.wasTruncated = false,
    required this.screenWidth,
    this.showFeedback = false,
    this.feedback,
    this.onFeedback,
    this.showAvatar = true,
    this.showActions = false,
    this.onRegenerate,
    this.onRetry,
    this.onQuotaPressed,
    this.scanData,
    this.swapData,
    this.isLoadingSwaps = false,
    this.onSeeMoreSwaps,
    this.onViewFullReport,
    this.onScannerModeSelected,
    this.onScanConsumptionResolved,
    this.isResolvingConsumption = false,
    this.symptomTimePrompts = const [],
    this.onSymptomTimePressed,
    this.onSymptomDetailsPressed,
    this.source,
    this.loadingLabel,
    this.loadingFollowupLabel,
    this.loadingLabels,
  });

  final String text;
  final bool isUser;
  final DateTime createdAt;
  final bool isLoading;
  final List<String> imageUrls;

  /// Registry hashes parallel to [imageUrls] (§E thumb lookups). Empty for
  /// legacy turns — the strip then renders full URLs as before.
  final List<String> imageHashes;
  final List<Uint8List>? localImages;
  final bool isSending;
  final bool sendFailed;
  final bool isQueued;
  final bool isStreaming;
  final ChatErrorKind errorKind;
  final bool wasTruncated;
  final double screenWidth;
  final bool showFeedback;
  final String? feedback;
  final Function(String)? onFeedback;

  final bool showAvatar;
  final bool showActions;
  final VoidCallback? onRegenerate;
  final VoidCallback? onRetry;
  final VoidCallback? onQuotaPressed;
  final ScanResult? scanData;
  final List<ProductSwap>? swapData;
  final bool isLoadingSwaps;
  final VoidCallback? onSeeMoreSwaps;
  final VoidCallback? onViewFullReport;
  final void Function(ScannerMode)? onScannerModeSelected;
  final Future<bool> Function(bool consumed)? onScanConsumptionResolved;
  final bool isResolvingConsumption;
  final List<SymptomLog> symptomTimePrompts;
  final Future<void> Function(SymptomLog symptom)? onSymptomTimePressed;
  final ValueChanged<SymptomLog>? onSymptomDetailsPressed;
  final String? source;
  final String? loadingLabel;
  final String? loadingFollowupLabel;
  final List<String>? loadingLabels;

  String get _displayText => isUser ? text : stripAiStructuredDataForDisplay(text);

  bool get _isInitialGreeting => !isUser && (_displayText == AppStrings.chatInitialGreeting || _displayText.startsWith('What’s good') || _displayText.startsWith("What's good"));

  void _copyToClipboard(BuildContext context) {
    final copiedText = _displayText;
    if (copiedText.isEmpty) return;
    Clipboard.setData(ClipboardData(text: copiedText));
    HapticHelper.medium();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.messageCopied), behavior: SnackBarBehavior.floating, duration: Duration(seconds: 2)));
  }

  bool get _hasImages => (localImages != null && localImages!.isNotEmpty) || imageUrls.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (isLoading) return _buildLoadingState(context);

    final formattedTime = DateFormatter.formatTime(createdAt);

    if (isUser) return _buildUserMessage(context, formattedTime);

    if (text.isEmpty && errorKind != ChatErrorKind.none) {
      return _buildAssistantErrorCard(context);
    }

    return _buildAiMessage(context, formattedTime);
  }

  Widget _buildLoadingState(BuildContext context) {
    final colorScheme = context.appColorScheme;
    final normalizedSource = source?.trim().toUpperCase() ?? '';
    final defaultStageSequences = switch (normalizedSource) {
      'RESTAURANT_MENU' || 'MENU' => const [
        ['Peeping the menu real quick…', 'Scanning the food options…', 'Cooking up recommendations…', 'Picking the top slays for your gut…'],
        ['Reading the menu vibe…', 'Browsing the dish list…', 'Finding what hits fr…', 'Selecting the best picks for your gut…'],
        ['Checking the menu specs…', 'Evaluating the options…', 'Matching with your profile…', 'Serving up the recommendations…'],
      ],
      'INGREDIENTS_LABEL' || 'NUTRITION_LABEL' || 'PACKAGED_PRODUCT' || 'LABEL' => const [
        ['Scanning the label specs…', 'Reading the fine print…', 'Decoding the ingredients real quick…', 'Getting the full breakdown for you…'],
        ['Checking the receipts (label)…', 'Inspecting the nutrition panel…', 'Analyzing the tea on this food…', 'Calculating the gut score…'],
        ['Reading the label real quick…', 'Checking all ingredients…', 'Filtering sneaky additives…', 'Wrapping up the analysis…'],
      ],
      'PRODUCT_BARCODE' || 'BARCODE' => const [
        ['Checking the barcode real quick…', 'Scanning the product code…', 'Fetching the deets…', 'Unlocking your product insights…'],
        ['Beeping the barcode…', 'Looking up item details…', 'Checking ingredient safety…', 'Gathering the lowdown for you…'],
        ['Locating barcode data…', 'Reading item specs…', 'Comparing against your sensitivities…', 'Preparing personalized insights…'],
      ],
      'FOOD' => const [
        ['Inspecting the plate…', 'Evaluating your meal vibes…', 'Calculating the gut health score…', 'Wrapping up your gut summary…'],
        ['Peeping your food setup…', 'Checking ingredient portions…', 'Analyzing meal compatibility…', 'Cooking up your gut summary…'],
        ['Analyzing the plate real quick…', 'Checking macros & ingredients…', 'Evaluating gut impact…', 'Getting your final score ready…'],
      ],
      'GALLERY' || 'UNKNOWN' => const [
        ['Checking out your pic…', 'Analyzing the upload real quick…', 'Reading the image vibes…', 'Cooking up your response…'],
        ['Peeping your photo…', 'Scanning image details…', 'Processing the visual tea…', 'Serving up your answer…'],
        ['Inspecting the upload…', 'Extracting relevant text & items…', 'Connecting the dots…', 'Putting your response together…'],
      ],
      _ => const [
        ['Hold up, let me cook…', 'Thinking real quick…', 'Putting it all together fr…', 'Serving your response…'],
        ['Brainstorming for you…', 'Processing your request…', 'Assembling the facts…', 'Delivering the goods…'],
        ['Let me analyze this real quick…', 'Synthesizing the details…', 'Refining the response…', 'Almost ready for you…'],
      ],
    };

    final sequenceIndex = createdAt.millisecondsSinceEpoch.abs() % defaultStageSequences.length;
    final selectedSequence = defaultStageSequences[sequenceIndex];

    final List<String> labels;
    if (loadingLabels != null) {
      labels = loadingLabels!;
    } else if (loadingLabel != null) {
      labels = [
        loadingLabel!,
        ...loadingFollowupLabel == null ? const <String>[] : [loadingFollowupLabel!],
      ];
    } else {
      labels = selectedSequence;
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.only(bottom: AppSizes.p16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: colorScheme.cardBackground,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(4),
              topRight: Radius.circular(AppSizes.r24),
              bottomLeft: Radius.circular(AppSizes.r24),
              bottomRight: Radius.circular(AppSizes.r24),
            ),
            border: Border.all(color: colorScheme.borderSubtle),
          ),
          child: ThinkingIndicator(labels: labels),
        ),
      ),
    );
  }

  Widget _buildUserMessage(BuildContext context, String formattedTime) => Semantics(
    label: 'User message: $text',
    customSemanticsActions: _displayText.isEmpty ? null : <CustomSemanticsAction, VoidCallback>{const CustomSemanticsAction(label: AppStrings.copyMessage): () => _copyToClipboard(context)},
    child: Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GestureDetector(
            onLongPress: () => _copyToClipboard(context),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: screenWidth * 0.85),
              child: Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.appColorScheme.textPrimary,
                  borderRadius: const BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24), bottomLeft: Radius.circular(24), bottomRight: Radius.circular(6)),
                  border: sendFailed ? Border.all(color: context.appColorScheme.error, width: 1.5) : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (_hasImages) _buildImageStrip(context, dark: true),
                    if (_hasImages) Gap.h8,
                    if (text.isNotEmpty)
                      Text(
                        text,
                        style: context.body.copyWith(color: context.appColorScheme.cardBackground, fontWeight: AppTextWeight.medium.fontWeight),
                      ),
                    Gap.h4,
                    _buildUserStatusRow(context, formattedTime),
                  ],
                ),
              ),
            ),
          ),
          if ((sendFailed || isQueued) && onRetry != null) _buildRetryButton(context, isQueued ? AppStrings.tapToSendNow : AppStrings.tapToRetry),
        ],
      ),
    ),
  );

  Widget _buildUserStatusRow(BuildContext context, String formattedTime) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (isSending)
        Padding(
          padding: const EdgeInsets.only(right: 4.0),
          child: SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5, color: context.appColorScheme.cardBackground.withAlpha(178))),
        )
      else if (sendFailed)
        Padding(
          padding: const EdgeInsets.only(right: 4.0),
          child: Icon(AppIcons.alertCircle, size: 11, color: context.appColorScheme.cardBackground),
        )
      else if (isQueued)
        Padding(
          padding: const EdgeInsets.only(right: 4.0),
          child: Icon(AppIcons.clock, size: 11, color: context.appColorScheme.cardBackground),
        ),
      Text(
        isSending ? AppStrings.labelSending : (sendFailed ? AppStrings.labelFailed : (isQueued ? AppStrings.labelQueued : '$formattedTime ✓✓')),
        style: context.captionTiny.copyWith(color: context.appColorScheme.cardBackground.withAlpha(138), fontWeight: AppTextWeight.medium.fontWeight),
      ),
    ],
  );

  Widget _buildRetryButton(BuildContext context, String label) {
    final retryVisual = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.rotateCcw, size: 13, color: context.appColorScheme.error),
        Gap.w4,
        Text(
          label,
          style: context.caption.copyWith(color: context.appColorScheme.error, fontWeight: AppTextWeight.bold.fontWeight),
        ),
      ],
    );

    return Padding(
      padding: EdgeInsets.only(bottom: AppSizes.p12),
      child: Semantics(
        container: true,
        button: true,
        label: label,
        onTap: onRetry,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onRetry,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(child: retryVisual),
          ),
        ),
      ),
    );
  }

  Widget _buildAiMessage(BuildContext context, String formattedTime) {
    final colorScheme = context.appColorScheme;
    final displayText = _displayText;
    final cycleInsight = scanData?.cycleInsight;
    final showCycleSync = _shouldShowCycleSync(context, cycleInsight);

    return Semantics(
      label: 'Message: $displayText',
      customSemanticsActions: displayText.isEmpty ? null : <CustomSemanticsAction, VoidCallback>{const CustomSemanticsAction(label: AppStrings.copyMessage): () => _copyToClipboard(context)},
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: GestureDetector(
                  onLongPress: () => _copyToClipboard(context),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8, right: 16),
                    decoration: BoxDecoration(
                      color: colorScheme.cardBackground,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(4),
                        topRight: Radius.circular(AppSizes.r32),
                        bottomLeft: Radius.circular(AppSizes.r32),
                        bottomRight: Radius.circular(AppSizes.r32),
                      ),
                      border: Border.all(color: colorScheme.borderSubtle),
                      boxShadow: [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 15, offset: const Offset(0, 5))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_isInitialGreeting) _buildGreetingHeader(context) else _buildMarkdownContent(context, displayText),
                              if (_isInitialGreeting) ...[Gap.h12, _buildGreetingActionCards(context)],
                              if (showCycleSync) ...[Gap.h12, Divider(color: colorScheme.borderSubtle, height: 1), Gap.h16, CycleSyncChatCard(insight: cycleInsight!)],
                              if (swapData != null && swapData!.isNotEmpty) ...[
                                Gap.h12,
                                Divider(color: colorScheme.borderSubtle, height: 1),
                                Gap.h16,
                                SwapItContainer(swaps: swapData!, isEmbedded: true, onSeeMore: onSeeMoreSwaps, isLoading: isLoadingSwaps),
                              ],
                              if (scanData != null && ScanResultInlineCard.shouldShowTile(scanData!)) ...[
                                Gap.h12,
                                Divider(color: colorScheme.borderSubtle, height: 1),
                                Gap.h16,
                                ScanResultInlineCard(scanData: scanData!, isEmbedded: true, onViewFullReport: onViewFullReport),
                                if (scanData!.needsConsumptionConfirmation && scanData!.consumed == null) ...[Gap.h10, _buildConsumptionQuestion(context)],
                              ],
                              for (final symptom in symptomTimePrompts) ...[Gap.h12, _buildSymptomTimePrompt(context, symptom)],

                              if (wasTruncated) ...[Gap.h12, _buildTrimmedRow(context)],
                              Gap.h12,
                              Row(
                                children: [
                                  Icon(AppIcons.clock, size: 10, color: colorScheme.textMuted),
                                  Gap.w4,
                                  Text(formattedTime, style: context.captionTiny.copyWith(color: colorScheme.textMuted)),
                                  const Spacer(),
                                  _IntelligenceStamp(),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (errorKind == ChatErrorKind.connection && !isStreaming)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            decoration: BoxDecoration(
                              color: colorScheme.warning.withAlpha(13),
                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
                            ),
                            child: _buildInterruptedRow(context),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (showFeedback && onFeedback != null) _buildFeedbackRow(context),
        ],
      ),
    );
  }

  Widget _buildConsumptionQuestion(BuildContext context) {
    final colors = context.appColorScheme;
    final isEnabled = onScanConsumptionResolved != null && !isResolvingConsumption;
    const actionTextStyle = AppTextStyles.buttonSmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          AppStrings.didYouEatThis,
          textAlign: TextAlign.center,
          style: context.bodySm.copyWith(fontWeight: FontWeight.w700),
        ),
        Gap.h10,
        SizedBox(
          height: 44,
          child: FilledButton(
            onPressed: isEnabled
                ? () {
                    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
                    onScanConsumptionResolved!(true);
                  }
                : null,
            style: FilledButton.styleFrom(
              backgroundColor: colors.textPrimary,
              foregroundColor: colors.cardBackground,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            child: isResolvingConsumption
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: colors.cardBackground)),
                      Gap.w10,
                      const Text(AppStrings.loggingMeal, style: actionTextStyle),
                    ],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(color: colors.cardBackground, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: Icon(AppIcons.check, size: 15, color: colors.textPrimary),
                      ),
                      Gap.w12,
                      const Text(AppStrings.yesIAteIt, style: actionTextStyle),
                    ],
                  ),
          ),
        ),
        Gap.h8,
        SizedBox(
          height: 44,
          child: OutlinedButton(
            onPressed: isEnabled
                ? () {
                    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
                    onScanConsumptionResolved!(false);
                  }
                : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textPrimary,
              side: BorderSide(color: colors.border, width: 1.4),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(AppIcons.eye, size: 20, color: colors.textPrimary),
                Gap.w12,
                const Text(AppStrings.justChecking, style: actionTextStyle),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSymptomTimePrompt(BuildContext context, SymptomLog symptom) {
    final colors = context.appColorScheme;
    final wasConfirmedByUser = symptom.occurredAtProvenance == OccurrenceProvenance.user;
    final symptomName = symptom.symptom.trim();
    final titleName = symptomName.isEmpty ? 'symptom' : symptomName.toLowerCase();
    final patternVisual = insightPatternVisual(symptom.symptom);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconBackground = isDark ? Color.alphaBlend(patternVisual.accent.withValues(alpha: 0.18), colors.cardBackground) : patternVisual.background;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Felt $titleName. ${AppStrings.bodySignal}',
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.cardBackground,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.borderSubtle),
            ),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(color: iconBackground, borderRadius: BorderRadius.circular(14)),
                  alignment: Alignment.center,
                  child: Image.asset(patternVisual.iconAsset, width: 42, height: 42, fit: BoxFit.contain),
                ),
                Gap.w12,
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Felt $titleName',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.bodySm.copyWith(color: colors.textPrimary, fontWeight: FontWeight.w600),
                      ),
                      Gap.h2,
                      Text(
                        AppStrings.bodySignal,
                        style: context.captionTiny.copyWith(color: patternVisual.accent, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
                Gap.w8,
                Semantics(
                  button: true,
                  label: 'View symptom details',
                  child: SizedBox.square(
                    dimension: 58,
                    child: Material(
                      color: colors.textPrimary,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        onTap: onSymptomDetailsPressed == null ? null : () => onSymptomDetailsPressed!(symptom),
                        borderRadius: BorderRadius.circular(14),
                        child: Center(child: Icon(AppIcons.arrowRight, size: 18, color: colors.cardBackground)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Gap.h8,
        _SymptomTimePromptButton(symptom: symptom, wasConfirmedByUser: wasConfirmedByUser, onPressed: onSymptomTimePressed),
      ],
    );
  }

  Widget _buildMarkdownContent(BuildContext context, String displayText) {
    final colorScheme = context.appColorScheme;
    final chatBodyStyle = context.body;
    return MarkdownBody(
      data: NarrativeText.emphasizeScanLead(displayText),
      selectable: true,
      styleSheet: MarkdownStyleSheet(
        p: chatBodyStyle.copyWith(height: 1.6),
        strong: context.bodyBold.copyWith(fontSize: chatBodyStyle.fontSize, color: colorScheme.textPrimary),
        em: chatBodyStyle.copyWith(fontStyle: FontStyle.italic, color: colorScheme.textPrimary),
        h1: context.headingSm,
        h2: context.title,
        listBullet: chatBodyStyle,
        code: context.label.copyWith(fontFamily: 'monospace', backgroundColor: colorScheme.elevatedSurface, color: colorScheme.textPrimary),
        codeblockPadding: const EdgeInsets.all(12),
        codeblockDecoration: BoxDecoration(
          color: colorScheme.elevatedSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.borderSubtle),
        ),
        tableHead: context.bodyBold.copyWith(fontSize: chatBodyStyle.fontSize),
        tableBody: chatBodyStyle,
        tableBorder: TableBorder.all(color: colorScheme.borderSubtle, width: 0.5),
        blockquote: chatBodyStyle.copyWith(color: colorScheme.textSecondary, fontStyle: FontStyle.italic),
        blockquoteDecoration: BoxDecoration(
          border: Border(left: BorderSide(color: colorScheme.textPrimary, width: 2)),
          color: colorScheme.surfaceSubtle,
        ),
        horizontalRuleDecoration: BoxDecoration(
          border: Border(top: BorderSide(color: colorScheme.borderSubtle, width: 0.5)),
        ),
      ),
    );
  }

  Widget _buildFeedbackRow(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 16, right: 10),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        GutChip(icon: AppIcons.thumbsUp, label: AppStrings.helpful, onTap: () => onFeedback!(AppStrings.labelHelpful), isSelected: feedback == AppStrings.labelHelpful),
        GutChip(icon: AppIcons.thumbsDown, label: AppStrings.notHelpful, onTap: () => onFeedback!(AppStrings.labelNotHelpful), isSelected: feedback == AppStrings.labelNotHelpful),
        GutChip(icon: AppIcons.refreshCcw, label: AppStrings.tellMeMore, onTap: () => onFeedback!(AppStrings.labelTellMeMore), isSelected: false),
      ],
    ),
  );

  Widget _buildImageStrip(BuildContext context, {required bool dark}) {
    final local = localImages;
    final count = (local != null && local.isNotEmpty) ? local.length : imageUrls.length;
    const size = 80.0;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(count, (i) {
        final borderRadius = BorderRadius.circular(16);
        final heroTag = 'chat_image_${local != null ? "local" : "url"}_${i}_${createdAt.millisecondsSinceEpoch}';

        final image = (local != null && local.isNotEmpty)
            ? Image.memory(local[i], height: size, width: size, fit: BoxFit.cover, gaplessPlayback: true)
            : RegistryFoodImage(fullUrl: imageUrls[i], size: size, dark: dark);

        return Semantics(
          button: true,
          label: AppStrings.openImagePreview,
          onTap: () => _showFullScreenImage(context, i, heroTag),
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => _showFullScreenImage(context, i, heroTag),
            child: Hero(
              tag: heroTag,
              child: ClipRRect(borderRadius: borderRadius, child: image),
            ),
          ),
        );
      }),
    );
  }

  void _showFullScreenImage(BuildContext context, int index, String heroTag) {
    final reduceMotion = AccessibilityMotion.shouldReduceMotion(context);
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: AppPalette.black.withAlpha(26),
        transitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
        reverseTransitionDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 300),
        pageBuilder: (context, _, _) => ImagePreviewDialog(imageUrls: imageUrls, localImages: localImages, initialIndex: index, heroTag: heroTag),
        transitionsBuilder: (context, animation, secondaryAnimation, child) => reduceMotion ? child : FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  Widget _buildInterruptedRow(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(AppIcons.alertTriangle, size: 13, color: context.appColorScheme.warning),
      Gap.w8,
      Text(
        AppStrings.responseInterrupted,
        style: context.caption.copyWith(color: context.appColorScheme.warning, fontWeight: AppTextWeight.semibold.fontWeight),
      ),
    ],
  );

  Widget _buildTrimmedRow(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(AppIcons.alertTriangle, size: 13, color: context.appColorScheme.warning),
      Gap.w8,
      Flexible(
        child: Text(
          AppStrings.responseTrimmedNotice,
          style: context.caption.copyWith(color: context.appColorScheme.warning, fontWeight: AppTextWeight.semibold.fontWeight),
        ),
      ),
    ],
  );

  Widget _buildAssistantErrorCard(BuildContext context) {
    final isQuota = errorKind == ChatErrorKind.quota;
    final colorScheme = context.appColorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: AppSizes.p16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colorScheme.cardBackground,
          border: Border.all(color: (isQuota ? colorScheme.warning : colorScheme.error).withAlpha(77)),
          borderRadius: BorderRadius.circular(AppSizes.r24),
          boxShadow: [BoxShadow(color: (isQuota ? colorScheme.warning : colorScheme.error).withAlpha(13), blurRadius: 10)],
        ),
        child: Row(
          children: [
            Icon(AppIcons.alertCircle, size: 20, color: isQuota ? colorScheme.warning : colorScheme.error),
            Gap.w12,
            Expanded(
              child: Text(isQuota ? AppStrings.dailyLimitMessage : AppStrings.connectionError, style: context.bodySm.copyWith(color: colorScheme.textPrimary, height: 1.4)),
            ),
            if (isQuota && onQuotaPressed != null)
              TextButton(
                onPressed: onQuotaPressed,
                child: Text(AppStrings.upgrade, style: AppTextStyles.captionBold.copyWith(color: colorScheme.textPrimary)),
              )
            else if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: Text(AppStrings.retry, style: AppTextStyles.captionBold.copyWith(color: colorScheme.textPrimary)),
              ),
          ],
        ),
      ),
    );
  }

  bool _shouldShowCycleSync(BuildContext context, CycleInsight? cycleInsight) {
    if (cycleInsight == null || !cycleInsight.hasUsableContent) return false;
    final profile = Provider.of<ProfileNotifier?>(context, listen: false)?.profile;
    return profile == null || profile.cycleSyncEnabled != false;
  }

  Widget _buildGreetingHeader(BuildContext context) {
    final colorScheme = context.appColorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.whatsGoodGreeting, style: context.headingSm.copyWith(color: colorScheme.textPrimary)),
        Gap.h4,
        Text(AppStrings.snapMealOrCheckLabelSubtitle, style: context.bodySm.copyWith(color: colorScheme.textMuted)),
      ],
    );
  }

  Widget _buildGreetingActionCards(BuildContext context) {
    final colorScheme = context.appColorScheme;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    const cards = [
      _GreetingActionCardData(mode: ScannerMode.food, icon: AppIcons.camera, title: AppStrings.snapFoodTitle, isDarkCard: true),
      _GreetingActionCardData(mode: ScannerMode.label, icon: AppIcons.fileText, title: AppStrings.ingredientsLabelTitle, isDarkCard: false),
      _GreetingActionCardData(mode: ScannerMode.menu, icon: AppIcons.bookOpen, title: AppStrings.restaurantMenuLabel, isDarkCard: false),
    ];

    Widget buildCard(_GreetingActionCardData card) {
      final isHighlighted = card.isDarkCard;
      final cardBg = isHighlighted ? (isDarkMode ? colorScheme.textPrimary : AppPalette.black) : (isDarkMode ? colorScheme.elevatedSurface : AppPalette.white);
      final borderColor = isHighlighted ? cardBg : (isDarkMode ? colorScheme.border : colorScheme.borderSubtle);
      final iconColor = isHighlighted && !isDarkMode ? AppPalette.white : (isHighlighted ? AppPalette.black : colorScheme.textPrimary);
      final titleColor = iconColor;

      return Expanded(
        child: AspectRatio(
          aspectRatio: 1,
          child: Material(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: () {
                HapticHelper.light();
                onScannerModeSelected?.call(card.mode);
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(card.icon, size: 22, color: iconColor),
                    Gap.h6,
                    Text(
                      card.title.replaceFirst(' ', '\n'),
                      style: context.captionBold.copyWith(color: titleColor),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.visible,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        for (var index = 0; index < cards.length; index++) ...[if (index > 0) const SizedBox(width: 6), buildCard(cards[index])],
      ],
    );
  }
}

class _GreetingActionCardData {
  const _GreetingActionCardData({required this.mode, required this.icon, required this.title, required this.isDarkCard});

  final ScannerMode mode;
  final IconData icon;
  final String title;
  final bool isDarkCard;
}

class _IntelligenceStamp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appColorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: colorScheme.textPrimary, borderRadius: BorderRadius.circular(50)),
      child: Text(
        AppStrings.appName,
        style: context.captionMicro.copyWith(color: colorScheme.cardBackground, fontWeight: AppTextWeight.semibold.fontWeight),
      ),
    );
  }
}

class _SymptomTimePromptButton extends StatefulWidget {
  const _SymptomTimePromptButton({required this.symptom, required this.wasConfirmedByUser, this.onPressed});

  final SymptomLog symptom;
  final bool wasConfirmedByUser;
  final Future<void> Function(SymptomLog symptom)? onPressed;

  @override
  State<_SymptomTimePromptButton> createState() => _SymptomTimePromptButtonState();
}

class _SymptomTimePromptButtonState extends State<_SymptomTimePromptButton> {
  bool _isLoading = false;

  Future<void> _handlePressed() async {
    if (widget.onPressed == null || _isLoading) return;
    setState(() => _isLoading = true);
    try {
      await widget.onPressed!(widget.symptom);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;

    return SizedBox(
      height: 58,
      child: FilledButton(
        onPressed: widget.onPressed == null || _isLoading ? null : _handlePressed,
        style: FilledButton.styleFrom(
          backgroundColor: colors.textPrimary,
          foregroundColor: colors.cardBackground,
          disabledBackgroundColor: colors.textPrimary.withValues(alpha: 0.7),
          disabledForegroundColor: colors.cardBackground,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: _isLoading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: colors.cardBackground)),
                  Gap.w12,
                  Text(AppStrings.updatingStatus, style: AppTextStyles.buttonSmall.copyWith(color: colors.cardBackground)),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(color: colors.cardBackground, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Icon(AppIcons.clock, size: 14, color: colors.textPrimary),
                  ),
                  Gap.w12,
                  Text(widget.wasConfirmedByUser ? 'Edit time' : 'When did you feel this?', style: AppTextStyles.buttonSmall),
                ],
              ),
      ),
    );
  }
}
