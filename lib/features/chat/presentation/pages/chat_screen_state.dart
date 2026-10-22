part of 'chat_screen.dart';

/// Chat screen state and turn coordination.

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => ChatScreenState();
}

class ChatScreenState extends State<ChatScreen> {
  static const String _draftKey = 'chat_draft';

  /// Number of frames to wait for the newly-sent user message to enter the
  /// widget tree before attempting the one-time send scroll.
  static const int _maxAnchorAttempts = 12;

  /// Keep the latest sent turn tall enough to align its prompt at the top,
  /// including after a short response completes.
  String? _latestUserMsgId;

  /// Stable key attached to the current turn's user message so the send
  /// scroll can locate the actual widget instead of guessing its offset.
  final GlobalKey _latestUserMsgKey = GlobalKey();

  bool _sendScrollCancelled = false;

  /// Distance from the newest content (in logical pixels) beyond which the
  /// manual jump control appears. Very large on purpose: the button must
  /// stay rare and appear only when the user is deep in history reading.
  static const double _showJumpToLatestThreshold = 1000;

  /// Distance back within which a visible jump control hides again.
  /// Lower than the show threshold (hysteresis) so the button never
  /// flickers when the user hovers around the boundary.
  static const double _hideJumpToLatestThreshold = 100;

  /// Whether the manual "Jump to latest" control is currently visible.
  /// Purely a navigation affordance — it never moves the viewport by
  /// itself; only an explicit user tap scrolls.
  bool _showJumpToLatest = false;

  final TextEditingController _controller = TextEditingController();

  final ScrollController _scroll = ScrollController();

  final ImagePicker _picker = ImagePicker();

  bool _hasScrolledToBottomInitially = false;
  bool _initialScrollScheduled = false;
  bool _initialScrollCancelled = false;
  bool _isLoadingOlderMessages = false;
  bool _jumpButtonSyncScheduled = false;
  bool _isUserScrollingChat = false;
  double _userScrollOffsetDelta = 0;
  Completer<void>? _userScrollIdleCompleter;
  String? _paginationAnchorId;
  final GlobalKey _paginationAnchorKey = GlobalKey();

  ChatHistoryNotifier? _historyNotifier;

  Timer? _draftDebounce;

  @override
  void initState() {
    super.initState();

    _scroll.addListener(_onScroll);

    _restoreDraft();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _historyNotifier = context.read<ChatHistoryNotifier>();
      _historyNotifier?.addListener(_handleHistoryLoaded);

      _handleHistoryLoaded();

      // The jump control is scroll-driven only (see _onScroll): content
      // growth underneath a stationary viewport — e.g. AI streaming —
      // must NOT summon it. This call just establishes the initial state.
      _syncJumpButtonVisibility();
    });
  }

  @override
  void dispose() {
    _historyNotifier?.removeListener(_handleHistoryLoaded);

    final idleCompleter = _userScrollIdleCompleter;
    if (idleCompleter != null && !idleCompleter.isCompleted) {
      idleCompleter.complete();
    }

    _draftDebounce?.cancel();

    _scroll.removeListener(_onScroll);

    _controller.dispose();
    _scroll.dispose();

    super.dispose();
  }

  // ===========================================================================
  // HISTORY
  // ===========================================================================

  void _handleHistoryLoaded() {
    final notifier = _historyNotifier;

    if (notifier == null) return;

    if (!notifier.historyLoading && !_hasScrolledToBottomInitially && !_initialScrollScheduled && !_initialScrollCancelled && notifier.messages.isNotEmpty) {
      // If we are currently in a turn (user just sent a message), the
      // send-scroll anchor handles the positioning. A jump-to-bottom
      // here would fight with it and push the new message away from view.
      if (_latestUserMsgId != null) {
        _hasScrolledToBottomInitially = true;
        return;
      }

      _initialScrollScheduled = true;
      unawaited(_scrollToBottomInitially());
    }

    if (_hasScrolledToBottomInitially) {
      _scheduleJumpButtonSync();
    }
  }

  void _scheduleJumpButtonSync() {
    if (_jumpButtonSyncScheduled) return;
    _jumpButtonSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _jumpButtonSyncScheduled = false;
      if (mounted) _syncJumpButtonVisibility();
    });
  }

  // ===========================================================================
  // SCROLL
  // ===========================================================================

  /// The latest turn fills at least one viewport, rather than adding a whole
  /// empty viewport after the messages.
  double get _effectiveMaxScrollExtent {
    if (!_scroll.hasClients) return 0.0;
    return _scroll.position.maxScrollExtent;
  }

  bool _handleUserScroll(UserScrollNotification notification) {
    _isUserScrollingChat = notification.direction != ScrollDirection.idle;
    if (_isUserScrollingChat) {
      _userScrollIdleCompleter ??= Completer<void>();
    } else {
      final idleCompleter = _userScrollIdleCompleter;
      _userScrollIdleCompleter = null;
      if (idleCompleter != null && !idleCompleter.isCompleted) {
        idleCompleter.complete();
      }
    }
    if (notification.direction != ScrollDirection.idle) {
      _sendScrollCancelled = true;
      if (!_hasScrolledToBottomInitially) _initialScrollCancelled = true;
    }
    return false;
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;

    if (notification is UserScrollNotification) {
      _handleUserScroll(notification);
    } else if (notification is ScrollUpdateNotification && (_isUserScrollingChat || notification.dragDetails != null)) {
      // UserScrollNotification only fires when direction changes; retain the
      // full user delta so pagination can compensate without undoing a drag.
      _userScrollOffsetDelta += notification.scrollDelta ?? 0.0;
    }
    return false;
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;

    // Trigger pagination when within 250px of the current top edge (minScrollExtent).
    // Works seamlessly across negative scroll offsets as the upward sliver grows.
    if (_scroll.position.hasContentDimensions && _scroll.position.extentBefore <= 250) {
      unawaited(_loadMorePreservingViewport());
    }

    _syncJumpButtonVisibility();
  }

  Future<void> _loadMorePreservingViewport() async {
    if (_isLoadingOlderMessages || !_scroll.hasClients) return;

    final historyNotifier = context.read<ChatHistoryNotifier>();
    if (!historyNotifier.hasMoreMessages || historyNotifier.isPaginationLoading) {
      return;
    }

    _isLoadingOlderMessages = true;
    try {
      await historyNotifier.loadMore();
    } finally {
      _isLoadingOlderMessages = false;
    }
  }

  double? _paginationAnchorGlobalY() {
    final renderObject = _paginationAnchorKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    return renderObject.localToGlobal(Offset.zero).dy;
  }

  Future<void> _waitForUserScrollToFinish() async {
    if (!_isUserScrollingChat) return;
    final idleCompleter = _userScrollIdleCompleter ??= Completer<void>();
    await idleCompleter.future;
  }

  /// Positions the conversation at the newest content after the initial
  /// history load. Waits for the history list to replace its loading view and
  /// attach its scroll position before marking the initial scroll complete.
  Future<void> _scrollToBottomInitially() async {
    try {
      // ponytail: bounded frame retries cover the loading-view/list swap and
      // lazy sliver layout; a post-frame callback alone can run before attach.
      for (var attempt = 0; attempt < 12; attempt++) {
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || _initialScrollCancelled || _latestUserMsgId != null) return;
        if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) continue;

        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || _initialScrollCancelled || _latestUserMsgId != null) return;
        if (!_scroll.hasClients || !_scroll.position.hasContentDimensions) continue;

        _scroll.jumpTo(_scroll.position.maxScrollExtent);
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted || _initialScrollCancelled || _latestUserMsgId != null) return;
        if (_scroll.hasClients && _scroll.position.extentAfter <= 1) {
          _hasScrolledToBottomInitially = true;
          return;
        }
      }
    } finally {
      _initialScrollScheduled = false;
    }
  }

  // ===========================================================================
  // JUMP TO LATEST (MANUAL CONTROL)
  // ===========================================================================
  //
  // ChatGPT-style: when the user has intentionally scrolled away from the
  // newest content, a small floating arrow offers to take them back. It is
  // purely manual — it NEVER fires on its own. Content updates may reveal the
  // control if newer content moved below the viewport, but only a user tap
  // moves the viewport.

  /// Shows the jump control once the viewport sits more than
  /// [_showJumpToLatestThreshold] above the newest content; hides it again
  /// once back within [_hideJumpToLatestThreshold] (hysteresis — no
  /// flicker around the boundary). Requires newer content to actually
  /// exist below; never shows for short/unscrollable conversations.
  /// Never moves the viewport itself.
  void _syncJumpButtonVisibility() {
    if (!mounted) return;

    if (!_scroll.hasClients) {
      if (_showJumpToLatest) {
        setState(() {
          _showJumpToLatest = false;
        });
      }

      return;
    }

    final position = _scroll.position;

    final maxExtent = _effectiveMaxScrollExtent;

    final hasNewerContent = maxExtent > 0;

    final distanceFromBottom = maxExtent - position.pixels;

    final threshold = _showJumpToLatest ? _hideJumpToLatestThreshold : _showJumpToLatestThreshold;

    final shouldShow = hasNewerContent && distanceFromBottom > threshold;

    if (shouldShow != _showJumpToLatest) {
      setState(() {
        _showJumpToLatest = shouldShow;
      });
    }
  }

  /// Runs ONLY from an explicit user tap: glides to the newest content,
  /// then hides the control.
  Future<void> _jumpToLatest() async {
    if (!_scroll.hasClients) return;

    await _scroll.animateTo(_effectiveMaxScrollExtent, duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 250)), curve: Curves.easeOutCubic);

    if (!mounted) return;

    _syncJumpButtonVisibility();
  }

  // ===========================================================================
  // TURN-ANCHORED SEND SCROLL
  // ===========================================================================
  //
  // Reveal the sent prompt once. Streaming only grows the turn below it.

  Future<void> _anchorToLatestUserMessage() async {
    final requestedId = _latestUserMsgId;
    if (requestedId == null) return;

    for (var i = 0; i < _maxAnchorAttempts; i++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _latestUserMsgId != requestedId || _sendScrollCancelled) return;
      if (_latestUserMsgKey.currentContext != null) break;
      if (_historyNotifier?.messages.any((message) => message.localId == requestedId) != true) return;

      // Bring a new turn sent from older history into the sliver's built range.
      if (_scroll.hasClients) _scroll.jumpTo(_effectiveMaxScrollExtent);
    }

    // A second bounded pass absorbs keyboard/composer resizing and lazy-list
    // measurement during the first animation. User gestures cancel both passes.
    for (var pass = 0; pass < 2; pass++) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _latestUserMsgId != requestedId || _sendScrollCancelled) return;
      final messageContext = _latestUserMsgKey.currentContext;
      if (messageContext == null || !messageContext.mounted) return;
      await Scrollable.ensureVisible(
        messageContext,
        alignment: 0,
        duration: AccessibilityMotion.duration(context, Duration(milliseconds: pass == 0 ? 350 : 120)),
        curve: Curves.easeOutCubic,
      );
    }
  }

  // ===========================================================================
  // DRAFT
  // ===========================================================================

  void _restoreDraft() {
    final draft = sl<SharedPreferences>().getString(_draftKey);

    if (draft != null && draft.isNotEmpty) {
      _controller.text = draft;
    }
  }

  void _scheduleDraftSave() {
    _draftDebounce?.cancel();

    _draftDebounce = Timer(const Duration(milliseconds: 400), () {
      final text = _controller.text;

      final prefs = sl<SharedPreferences>();

      if (text.trim().isEmpty) {
        prefs.remove(_draftKey);
      } else {
        prefs.setString(_draftKey, text);
      }
    });
  }

  void _clearDraft() {
    _draftDebounce?.cancel();

    sl<SharedPreferences>().remove(_draftKey);
  }

  // ===========================================================================
  // CAMERA
  // ===========================================================================

  Future<void> handleCamera(ChatHistoryNotifier historyNotifier, ChatComposerNotifier composerNotifier, GutAuthNotifier authNotifier, {ScannerMode? mode}) async {
    if (composerNotifier.isLoading) {
      return;
    }

    if (!await QuotaGuard.check(context, type: QuotaType.scan, onAuthSuccess: historyNotifier.refreshHistory)) {
      return;
    }

    if (!mounted) return;

    final path = mode != null ? AppRoutes.scannerPath(mode.name) : '/scanner';
    AppLogger.scanner('[MealSnapTrace] Chat opening scanner: mode=${mode?.name ?? 'default'}, path=$path');

    final captureRequest = ScannerCaptureResultBridge.register();
    final launchUri = Uri(path: path, queryParameters: {'requestId': captureRequest.id});
    Object? result;
    try {
      captureRequest.observeNavigation(context.push<Object?>(launchUri.toString()));
    } catch (error, stackTrace) {
      ScannerCaptureResultBridge.completeError(captureRequest.id, error, stackTrace);
    }
    try {
      result = await captureRequest.result;
    } finally {
      captureRequest.dispose();
    }
    final returnedBytes = result is Map ? result['bytes'] : null;
    AppLogger.scanner(
      '[MealSnapTrace] Chat received scanner result: resultType=${result.runtimeType}, '
      'keys=${result is Map ? result.keys.toList() : 'n/a'}, '
      'bytesType=${returnedBytes.runtimeType}, '
      'bytes=${returnedBytes is Uint8List ? returnedBytes.lengthInBytes : 'n/a'}, mounted=$mounted',
    );

    if (result is! Map || !result.containsKey('bytes')) {
      AppLogger.scanner('[MealSnapTrace] Chat ignored scanner result: missing or unexpected result map.');
      return;
    }

    final returnedImage = result['bytes'];
    if (returnedImage is! Uint8List || returnedImage.isEmpty) {
      AppLogger.scanner('[MealSnapTrace] Chat ignored scanner result: bytes are empty or not Uint8List.');
      return;
    }
    final bytes = returnedImage;

    final type = result['type'] as String? ?? (mode?.name ?? 'food');
    AppLogger.scanner('[MealSnapTrace] Chat adding image attachment: type=$type, bytes=${bytes.lengthInBytes}.');

    final added = await composerNotifier.handleImageAttachment(bytes, type: type);
    AppLogger.scanner(
      '[MealSnapTrace] Chat attachment result: added=$added, '
      'pendingAttachments=${composerNotifier.pendingAttachments.length}',
    );

    if (!added) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.maxAttachmentsMessage), behavior: SnackBarBehavior.floating));
      }

      return;
    }

    if (!mounted) return;
    setState(() {
      _controller.text = composerNotifier.getPromptForType(type);
    });
  }

  // ===========================================================================
  // GALLERY
  // ===========================================================================

  Future<void> _pickImages(ChatHistoryNotifier historyNotifier, ChatComposerNotifier composerNotifier, GutAuthNotifier authNotifier) async {
    if (composerNotifier.isLoading) {
      return;
    }

    if (!await QuotaGuard.check(context, type: QuotaType.scan, onAuthSuccess: historyNotifier.refreshHistory)) {
      return;
    }

    try {
      final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);

      if (image == null) {
        return;
      }

      final bytes = await image.readAsBytes();

      final added = await composerNotifier.handleImageAttachment(bytes, type: 'gallery');

      if (added) {
        setState(() {
          _controller.text = composerNotifier.getPromptForType('gallery');
        });
      }
    } catch (e, st) {
      AppLogger.error('ChatScreen: Image pick failed', error: e, stackTrace: st);
    }
  }

  // ===========================================================================
  // SEND
  // ===========================================================================

  Future<void> _send(ChatHistoryNotifier historyNotifier, ChatComposerNotifier composerNotifier, GutAuthNotifier authNotifier, [String? quickText]) async {
    if (composerNotifier.isLoading) {
      return;
    }

    final hasImages = composerNotifier.pendingAttachments.isNotEmpty;

    final msg = (quickText ?? _controller.text).trim();

    if (msg.isEmpty && !hasImages) {
      return;
    }

    /*
     * Close keyboard before measuring viewport.
     */
    FocusManager.instance.primaryFocus?.unfocus();

    if (!await QuotaGuard.check(context, type: hasImages ? QuotaType.scan : QuotaType.chat, onAuthSuccess: historyNotifier.refreshHistory)) {
      return;
    }

    if (!mounted) return;

    final userMsgId = const Uuid().v4();

    setState(() {
      _latestUserMsgId = userMsgId;
      _hasScrolledToBottomInitially = true;
      _sendScrollCancelled = false;
    });

    // ========================================================================
    // SEND
    // ========================================================================

    final sendFuture = composerNotifier.send(
      text: msg,
      hiddenContext: hasImages ? composerNotifier.pendingHiddenContext : null,
      source: hasImages ? composerNotifier.pendingHiddenContext : 'chat',
      providedUserMsgId: userMsgId,
    );

    /*
     * Scroll ONCE to the new user message, then stop. Everything after
     * this (thinking, streaming, cards) must not move the viewport.
     */
    await _anchorToLatestUserMessage();

    final error = await sendFuture;

    if (!mounted) return;

    if (error == null) {
      _controller.clear();

      _clearDraft();

      composerNotifier.clearPendingHiddenContext();

      return;
    }

    switch (error) {
      case ChatSendError.offline:
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.offlineMessage), behavior: SnackBarBehavior.floating));
        }

      case ChatSendError.uploadFailed:
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.connectionError), behavior: SnackBarBehavior.floating));
        }

      case ChatSendError.queued:
        // Accepted into the outbox: clear the composer like a send. The
        // queued bubble (same localId as the turn anchor) is already visible.
        _controller.clear();
        _clearDraft();
        composerNotifier.clearPendingHiddenContext();

      case ChatSendError.busy:
      case ChatSendError.empty:
        break;

      case ChatSendError.failed:
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorGeneral), behavior: SnackBarBehavior.floating));
        }
    }
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) => UpgradeAlert(
    dialogStyle: AppVisualStyle.useCupertinoLook ? UpgradeDialogStyle.cupertino : UpgradeDialogStyle.material,
    barrierDismissible: !RemoteConfigService.instance.isForceUpdateApp,
    showReleaseNotes: !kReleaseMode,
    showIgnore: !RemoteConfigService.instance.isForceUpdateApp,
    showLater: !RemoteConfigService.instance.isForceUpdateApp,
    shouldPopScope: () => !RemoteConfigService.instance.isForceUpdateApp,
    onIgnore: () => true,
    onLater: () => true,
    onUpdate: () => true,
    upgrader: Upgrader(
      durationUntilAlertAgain: RemoteConfigService.instance.isForceUpdateApp ? Duration.zero : const Duration(days: 3),
      debugLogging: !kReleaseMode,
      debugDisplayAlways: false,
      messages: UpgraderMessages(),
    ),
    child: Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      appBar: const _ChatAppBar(),
      body: SafeArea(
        // CupertinoTabBar includes the system bottom inset on both platforms.
        // Do not add a second safe-area gap above the chat composer.
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  NotificationListener<ScrollNotification>(onNotification: _handleScrollNotification, child: _MessageListView()),
                  if (_showJumpToLatest)
                    Positioned(
                      right: AppSizes.p16,
                      bottom: AppSizes.p12,
                      child: _JumpToLatestButton(onTap: _jumpToLatest),
                    ),
                ],
              ),
            ),
            _ChatComposer(controller: _controller, onChanged: _scheduleDraftSave, onCamera: handleCamera, onGallery: _pickImages, onSend: _send),
          ],
        ),
      ),
    ),
  );
}

// =============================================================================
// SUGGESTION CHIPS
// =============================================================================
