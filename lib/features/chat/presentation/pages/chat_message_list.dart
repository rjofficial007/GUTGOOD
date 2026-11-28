part of 'chat_screen.dart';

/// Chat message-list presentation components.

class _MessageListView extends StatelessWidget {
  const _MessageListView();

  static const ValueKey<String> _centerSliverKey = ValueKey<String>(
    'chat_center_sliver',
  );

  @override
  Widget build(BuildContext context) {
    final chatScreenState = context.findAncestorStateOfType<ChatScreenState>()!;

    final scrollController = chatScreenState._scroll;

    return Selector<ChatHistoryNotifier, (bool, int, bool, bool, bool)>(
      selector: (_, n) => (
        n.historyLoading,
        n.messages.length,
        n.historyLoadFailed,
        n.isPaginationLoading,
        n.paginationLoadFailed,
      ),
      builder: (context, state, _) {
        final historyLoading = state.$1;

        if (historyLoading) {
          return const ChatShimmerLoading();
        }

        if (state.$3 && state.$2 == 0) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(AppSizes.p24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    AppStrings.connectionError,
                    textAlign: TextAlign.center,
                  ),
                  Gap.h12,
                  TextButton.icon(
                    onPressed: context
                        .read<ChatHistoryNotifier>()
                        .refreshHistory,
                    icon: const Icon(AppIcons.refreshIcon),
                    label: const Text(AppStrings.retry),
                  ),
                ],
              ),
            ),
          );
        }

        return Stack(
          children: [
            CustomScrollView(
              scrollCacheExtent: const ScrollCacheExtent.pixels(600), controller: scrollController,
              reverse: false,
              center: _centerSliverKey,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: AppSizes.p16),
                  sliver: const _MessageSliverList(isOlderHistory: true),
                ),
                SliverPadding(
                  key: _centerSliverKey,
                  padding: EdgeInsets.fromLTRB(
                    AppSizes.p16,
                    0,
                    AppSizes.p16,
                    AppSizes.p16,
                  ),
                  sliver: const _MessageSliverList(isOlderHistory: false),
                ),
              ],
            ),
            if (state.$4)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
            if (state.$5)
              Positioned(
                top: AppSizes.p8,
                left: 0,
                right: 0,
                child: Center(
                  child: Material(
                    color: Theme.of(context).colorScheme.surface,
                    elevation: 2,
                    borderRadius: BorderRadius.circular(AppSizes.r20),
                    child: TextButton.icon(
                      onPressed: () => unawaited(
                        chatScreenState._loadMorePreservingViewport(),
                      ),
                      icon: const Icon(AppIcons.refreshIcon, size: 16),
                      label: const Text(AppStrings.retry),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// MESSAGE SLIVER
// =============================================================================

class _MessageSliverList extends StatefulWidget {
  const _MessageSliverList({required this.isOlderHistory});

  final bool isOlderHistory;

  @override
  State<_MessageSliverList> createState() => _MessageSliverListState();
}

class _MessageSliverListState extends State<_MessageSliverList> {
  @override
  Widget build(BuildContext context) {
    final historyNotifier = context.read<ChatHistoryNotifier>();
    final composerNotifier = context.read<ChatComposerNotifier>();
    final authNotifier = context.read<GutAuthNotifier>();
    final screenState = context.findAncestorStateOfType<ChatScreenState>()!;

    final allMessages = context.select<ChatHistoryNotifier, List<ChatMessage>>(
      (n) => n.messages,
    );
    final paginatedIds = context.select<ChatHistoryNotifier, Set<String>>(
      (n) => n.paginatedMessageIds,
    );
    final resolvingConsumptionIds = context
        .select<ChatHistoryNotifier, Set<String>>(
          (n) => n.resolvingScanConsumptionIds,
        );

    /*
     * IMPORTANT:
     *
     * KEEP YOUR ORIGINAL ORDERING.
     *
     * Do not change this unless ChatHistoryNotifier itself changes.
     */
    final messages = allMessages
        .where((m) => !m.isHidden)
        .toList()
        .reversed
        .toList();

    // Split index between older paginated messages (rendered in the upward-growing
    // sliver before `center`) and session/live messages (rendered from `center` downward).
    var firstSessionIndex = messages.indexWhere(
      (m) => !paginatedIds.contains(m.localId),
    );
    if (firstSessionIndex < 0) {
      firstSessionIndex = messages.length;
    }

    if (widget.isOlderHistory && firstSessionIndex == 0) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    final isStreaming = context.select<ChatComposerNotifier, bool>(
      (n) => n.isStreaming,
    );
    final isLoading = context.select<ChatComposerNotifier, bool>(
      (n) => n.isLoading,
    );
    final loadingSwapsMessageId = context.select<ChatComposerNotifier, String?>(
      (n) => n.loadingSwapsMessageId,
    );

    final latestAiIndex = _latestAiIndex(messages);
    final anchorIndex = messages.indexWhere(
      (message) => message.localId == screenState._latestUserMsgId,
    );

    bool startsDay(int index) =>
        index == 0 ||
        !DateUtils.isSameDay(
          messages[index - 1].createdAt,
          messages[index].createdAt,
        );

    Widget buildMessageByGlobalIndex(BuildContext ctx, int i) {
      final msg = messages[i];
      final isResolvingConsumption = resolvingConsumptionIds.contains(
        msg.localId,
      );

      final prevMsg = i > 0 ? messages[i - 1] : null;
      final showDateHeader = i != anchorIndex && startsDay(i);
      final showAvatar =
          msg.role == 'ai' &&
          (prevMsg == null || prevMsg.role != 'ai' || showDateHeader);

      final isLatestAi = i == latestAiIndex;
      final isLatestUser = i == anchorIndex;
      final isPaginatedItem = paginatedIds.contains(msg.localId);
      final isFindingSwaps = msg.text == AppStrings.findingSwaps;

      final messageWidget = AnimatedChatItem(
        // Disable entrance animations on older paginated history so items lay out
        // at their exact final height immediately without shifting scroll metrics.
        animate: !isLatestUser && !isPaginatedItem,
        child: Padding(
          padding: EdgeInsets.only(bottom: AppSizes.p12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showDateHeader) DateHeader(date: msg.createdAt),
              ChatBubble(
                text: msg.text,
                isUser: msg.role == 'user',
                createdAt: msg.createdAt,
                isLoading:
                    msg.role == 'ai' &&
                    msg.errorKind == ChatErrorKind.none &&
                    (isFindingSwaps ||
                        (((isLatestAi && isLoading && !isStreaming) ||
                                msg.text.isEmpty) &&
                            msg.scanData == null &&
                            msg.swapData == null)),
                loadingLabel: isFindingSwaps ? AppStrings.findingSwaps : null,
                loadingFollowupLabel: isFindingSwaps
                    ? AppStrings.comparingSwapOptions
                    : null,
                imageUrls: msg.imageUrls,
                imageHashes: msg.imageHashes,
                localImages: msg.localImages,
                isSending: msg.isSending,
                sendFailed: msg.sendFailed,
                isQueued: msg.isQueued,
                isStreaming: isStreaming && isLatestAi,
                errorKind: msg.errorKind,
                wasTruncated: msg.wasTruncated,
                screenWidth: MediaQuery.sizeOf(context).width,
                showAvatar: showAvatar,
                showActions: isLatestAi && msg.text.isNotEmpty && !isLoading,
                onRegenerate: composerNotifier.canRegenerate
                    ? () async {
                        HapticHelper.light();

                        final messenger = ScaffoldMessenger.of(context);
                        final error = await composerNotifier
                            .regenerateLastResponse();
                        if (error == ChatSendError.offline && context.mounted) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(AppStrings.offlineMessage),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    : null,
                onRetry: msg.isQueued
                    ? () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final error = await composerNotifier.flushOutbox();
                        if (error == ChatSendError.offline && context.mounted) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text(AppStrings.offlineMessage),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      }
                    : (msg.sendFailed
                          ? () => unawaited(composerNotifier.retryMessage(msg))
                          : (msg.errorKind == ChatErrorKind.connection
                                ? () async {
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    final error = await composerNotifier
                                        .regenerateLastResponse();
                                    if (error == ChatSendError.offline &&
                                        context.mounted) {
                                      messenger.showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            AppStrings.offlineMessage,
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  }
                                : null)),
                onQuotaPressed: () => unawaited(
                  showPaywallScreen(context, onProceedWithLimited: () {}),
                ),
                showFeedback:
                    isLatestAi &&
                    !isStreaming &&
                    msg.text.isNotEmpty &&
                    msg.scanData == null &&
                    msg.swapData == null &&
                    msg.errorKind == ChatErrorKind.none,
                feedback: msg.feedback,
                onFeedback: (type) async {
                  if (msg.feedback != null &&
                      type != AppStrings.labelTellMeMore) {
                    return;
                  }

                  if (type == AppStrings.labelHelpful ||
                      type == AppStrings.labelNotHelpful) {
                    unawaited(historyNotifier.handleFeedback(msg, type));

                    HapticHelper.light();

                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(
                          content: Text(AppStrings.thanksFeedback),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  } else if (type == AppStrings.labelTellMeMore) {
                    HapticHelper.light();

                    final screenState = context
                        .findAncestorStateOfType<ChatScreenState>();

                    unawaited(
                      screenState?._send(
                        historyNotifier,
                        composerNotifier,
                        authNotifier,
                        AppStrings.tellMeMorePrompt,
                      ),
                    );
                  }
                },
                scanData: msg.scanData,
                isResolvingConsumption: isResolvingConsumption,
                isLoadingSwaps: msg.localId == loadingSwapsMessageId,
                onScanConsumptionResolved: (consumed) async {
                  DateTime? occurredAt;
                  if (consumed) {
                    final choice = await showJournalEventSheet(
                      ctx,
                      title: 'When did you eat this?',
                    );
                    if (choice == null) return false;
                    occurredAt = choice.occurredAt;
                  }
                  final didSave = await historyNotifier.resolveScanConsumption(
                    msg,
                    consumed: consumed,
                    occurredAt: occurredAt,
                  );
                  if (!didSave && ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(AppStrings.errorGeneral),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                  return didSave;
                },
                symptomTimePrompts:
                    msg.role == 'ai' && !isLoading && !isStreaming
                    ? msg.symptomLogs
                          .where((symptom) => symptom.symptom.trim().isNotEmpty)
                          .toList()
                    : const [],
                onSymptomDetailsPressed: (symptom) {
                  ctx.push(AppRoutes.symptomDetail, extra: symptom);
                },
                onSymptomTimePressed: (symptom) async {
                  try {
                    final meals = await historyNotifier.recentConfirmedMeals();
                    if (!ctx.mounted) return;
                    final choice = await showJournalEventSheet(
                      ctx,
                      title: 'When did you feel this?',
                      initialTime: symptom.eventTime,
                      meals: meals,
                      initialMealId: symptom.lastMealFirestoreId,
                    );
                    if (choice == null) return;
                    final saved = await historyNotifier.confirmJournalTiming(
                      msg,
                      symptom: symptom,
                      occurredAt: choice.occurredAt,
                      linkedMealId: choice.mealId,
                    );
                    if (!saved && ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text(AppStrings.errorGeneral)),
                      );
                    }
                  } catch (_) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text(AppStrings.errorGeneral)),
                      );
                    }
                  }
                },
                swapData: msg.swapData,
                onSeeMoreSwaps: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final error = await composerNotifier.handleSeeMoreSwaps(msg);
                  if (error == ChatSendError.offline && context.mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(AppStrings.offlineMessage),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  } else if (error == ChatSendError.failed && context.mounted) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text(AppStrings.errorGeneral),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                onViewFullReport: msg.scanData != null
                    ? () {
                        // Every scan type renders in the unified result screen.
                        unawaited(
                          context.push(
                            AppRoutes.scanResult,
                            extra: ScanResultArgs(scanData: msg.scanData!),
                          ),
                        );
                      }
                    : null,
                onScannerModeSelected: (mode) {
                  final screenState = context
                      .findAncestorStateOfType<ChatScreenState>();
                  if (screenState != null) {
                    unawaited(
                      screenState.handleCamera(
                        historyNotifier,
                        composerNotifier,
                        authNotifier,
                        mode: mode,
                      ),
                    );
                  }
                },
                source: msg.source,
              ),
              if (msg.role == 'ai' && !isLoading && !isStreaming) ...[
                for (final meal in msg.mealLogs.where(
                  (meal) => meal.firestoreId != null,
                ))
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(AppIcons.schedule, size: 16),
                      label: Text(
                        meal.occurredAtProvenance == OccurrenceProvenance.user
                            ? 'Meal time · ${MaterialLocalizations.of(ctx).formatMediumDate(meal.eventTime.toLocal())}${TimeOfDay.fromDateTime(meal.eventTime.toLocal()).format(ctx)}'
                            : 'Confirm meal time · ${meal.items.firstOrNull ?? "Meal"}',
                      ),
                      onPressed: () async {
                        final choice = await showJournalEventSheet(
                          ctx,
                          title: 'When did you eat this?',
                          initialTime: meal.eventTime,
                        );
                        if (choice == null) return;
                        final saved = await historyNotifier
                            .confirmJournalTiming(
                              msg,
                              meal: meal,
                              occurredAt: choice.occurredAt,
                            );
                        if (!saved && ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                              content: Text(AppStrings.errorGeneral),
                            ),
                          );
                        }
                      },
                    ),
                  ),
              ],
            ],
          ),
        ),
      );

      return KeyedSubtree(key: ValueKey(msg.localId), child: messageWidget);
    }

    // 1. TOP SLIVER: Older paginated messages growing upward from the center anchor.
    // Slivers before `center` lay out from bottom-to-top (child 0 is closest to `center`).
    if (widget.isOlderHistory) {
      final olderCount = firstSessionIndex;
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (ctx, sliverIndex) {
            final globalIndex = olderCount - 1 - sliverIndex;
            return buildMessageByGlobalIndex(ctx, globalIndex);
          },
          childCount: olderCount,
          findChildIndexCallback: (key) {
            if (key is! ValueKey<String>) return null;
            final globalIndex = messages.indexWhere(
              (message) => message.localId == key.value,
            );
            if (globalIndex < 0 || globalIndex >= olderCount) return null;
            return olderCount - 1 - globalIndex;
          },
        ),
      );
    }

    // 2. BOTTOM SLIVER (anchored at `center`): Initial session messages + live turns.
    final effectiveEnd = anchorIndex < 0 ? messages.length : anchorIndex;
    final sessionHistoryCount = (effectiveEnd - firstSessionIndex).clamp(
      0,
      messages.length,
    );

    final history = SliverList(
      delegate: SliverChildBuilderDelegate(
        (ctx, sliverIndex) =>
            buildMessageByGlobalIndex(ctx, firstSessionIndex + sliverIndex),
        childCount: sessionHistoryCount,
        findChildIndexCallback: (key) {
          if (key is! ValueKey<String>) return null;
          final globalIndex = messages.indexWhere(
            (message) => message.localId == key.value,
          );
          final sliverIndex = globalIndex - firstSessionIndex;
          return sliverIndex >= 0 && sliverIndex < sessionHistoryCount
              ? sliverIndex
              : null;
        },
      ),
    );

    if (anchorIndex < 0) return history;

    return SliverMainAxisGroup(
      slivers: [
        history,
        // Keep a new day's heading above the scroll target, so the prompt
        // itself lands directly beneath the App Bar.
        if (startsDay(anchorIndex))
          SliverToBoxAdapter(
            child: DateHeader(date: messages[anchorIndex].createdAt),
          ),
        ChatTurnSliver(
          anchorKey: screenState._latestUserMsgKey,
          children: [
            for (var i = anchorIndex; i < messages.length; i++)
              buildMessageByGlobalIndex(context, i),
          ],
        ),
      ],
    );
  }

  int _latestAiIndex(List<ChatMessage> messages) {
    for (var i = messages.length - 1; i >= 0; i--) {
      if (messages[i].role == 'ai') {
        return i;
      }
    }

    return -1;
  }
}
