import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/ai_display_text.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/chat/image_preview_dialog.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/history/domain/repositories/history_repository.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_detail_loading_skeleton.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_result_widgets.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Restaurant menu analysis details, styled consistently with meal and label
/// detail screens while preserving menu-specific recommendations and facts.
class MenuDetailScreen extends StatefulWidget {
  const MenuDetailScreen({super.key, required this.scanData});

  final ScanResult scanData;

  @override
  State<MenuDetailScreen> createState() => _MenuDetailScreenState();
}

class _MenuDetailScreenState extends State<MenuDetailScreen> {
  late ScanResult _scanData;
  late final Future<void> _historyLoad;
  bool _isLoadingHistory = false;
  ScanResult get scanData => _scanData;
  bool get _hasLinkedChatMessage => scanData.chatMessageId?.trim().isNotEmpty == true || scanData.scanId?.trim().isNotEmpty == true;

  late final Future<String?> _savedChatAnalysis = _loadSavedChatAnalysis();

  @override
  void initState() {
    super.initState();
    _scanData = widget.scanData;
    _isLoadingHistory = _scanData.scanId?.trim().isNotEmpty == true;
    _historyLoad = _loadHistoryRecord();
  }

  Future<void> _loadHistoryRecord() async {
    final scanId = scanData.scanId?.trim();
    if (scanId == null || scanId.isEmpty) return;
    try {
      final saved = await sl<HistoryRepository>().getScanById(scanId);
      if (saved != null && mounted) {
        _scanData = saved.copyWith(
          userImageUrl: saved.userImageUrl ?? _scanData.userImageUrl,
          chatMessageId: saved.chatMessageId ?? _scanData.chatMessageId,
          rawData: _scanData.rawData ?? saved.rawData,
        );
      }
    } catch (_) {
      // Chat already carries a usable scan snapshot; retain it if History is
      // temporarily unavailable.
    } finally {
      if (mounted) setState(() => _isLoadingHistory = false);
    }
  }

  Future<String?> _loadSavedChatAnalysis() async {
    await _historyLoad;
    if (_analysisText() != null) return null;
    final messageIds = <String>{
      if (scanData.chatMessageId?.trim().isNotEmpty == true) scanData.chatMessageId!.trim(),
      if (scanData.scanId?.trim().isNotEmpty == true) scanData.scanId!.trim().replaceFirst(RegExp(r'_scan$'), ''),
    };
    if (messageIds.isEmpty) return null;

    try {
      for (final messageId in messageIds) {
        final message = await sl<ChatFirestoreService>().getMessageById(messageId);
        final text = message?.text.trim();
        if (text == null || text.isEmpty) continue;
        final displayText = stripAiStructuredDataForDisplay(text);
        if (displayText.isNotEmpty) return displayText;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  MenuScanResult _menuResult() {
    if (scanData.menuDetails != null) return scanData.menuDetails!;
    final rawData = scanData.rawData ?? const <String, dynamic>{};
    final nestedMenu = rawData['menu'];
    final menuData = nestedMenu is Map ? Map<String, dynamic>.from(nestedMenu) : rawData;
    try {
      return MenuScanResult.fromMap(menuData);
    } catch (_) {
      return const MenuScanResult();
    }
  }

  String? _analysisText() {
    final rawData = scanData.rawData;
    for (final value in [rawData?['analysisText'], rawData?['analysis'], scanData.summary, scanData.impact]) {
      final text = value?.toString().trim();
      if (text == null || text.isEmpty || text.toLowerCase() == 'string' || _isScoreAvailabilityText(text)) {
        continue;
      }
      return text;
    }
    return null;
  }

  bool _isScoreAvailabilityText(String value) {
    final normalized = value.toLowerCase();
    return normalized.contains('score unavailable') || normalized.contains('gutgood score could not be calculated');
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingHistory) {
      return const ScanDetailLoadingSkeleton(title: 'Menu details');
    }

    final theme = context.insightTheme;
    final menu = _menuResult();
    final analysis = _analysisText();
    final restaurantName = _usable(menu.restaurantName) ? menu.restaurantName!.trim() : scanData.productName;
    final photoUrl = (scanData.displayImageUrl ?? scanData.userImageUrl)?.trim() ?? '';
    final categories = menu.categories.map((value) => value.trim()).where((value) => value.isNotEmpty && value.toLowerCase() != 'string').toSet().toList();
    final location = _usable(menu.location) ? menu.location!.trim() : null;
    final detectedText = _usable(menu.detectedText) ? menu.detectedText!.trim() : null;
    final hasRestaurantDetails = location != null || categories.isNotEmpty;

    final profile = Provider.of<ProfileNotifier?>(context)?.profile;
    final cycleSyncEnabled = profile?.cycleSyncEnabled ?? false;
    final cycleInsight = scanData.cycleInsight;
    final hasCycle = cycleSyncEnabled && (cycleInsight?.hasUsableContent ?? false);

    return Scaffold(
      backgroundColor: theme.scaffold,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          GutSliverAppBar(title: 'Menu details', centerTitle: true, showBrandingIcon: false, backgroundColor: theme.scaffold),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 28.w),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (photoUrl.isNotEmpty) ...[
                  Semantics(
                    button: true,
                    label: AppStrings.openImagePreview,
                    onTap: () => showFullScreenImagePreview(context, imageUrls: [photoUrl]),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showFullScreenImagePreview(context, imageUrls: [photoUrl]),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20.w),
                        child: CachedNetworkImage(
                          imageUrl: photoUrl,
                          height: 190.w,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => Container(height: 190.w, color: theme.cardSubtle),
                          errorWidget: (_, _, _) => _imageFallback(theme),
                        ),
                      ),
                    ),
                  ),
                  Gap.h16,
                ],
                Text(
                  restaurantName,
                  softWrap: true,
                  style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.semibold, height: 1.3).copyWith(color: theme.textPrimary),
                ),
                Gap.h8,
                Row(
                  children: [
                    Icon(AppIcons.circleCheck, size: 15.w, color: AppPalette.green500),
                    Gap.w5,
                    Text(
                      'Menu analyzed',
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: AppPalette.green500),
                    ),
                    Gap.w8,
                    Text('•', style: AppTextStyles.inheritedStyle.copyWith(color: theme.textTertiary)),
                    Gap.w8,
                    Flexible(
                      child: Text(DateFormatter.formatFull(scanData.createdAt), style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: theme.textSecondary)),
                    ),
                  ],
                ),
                if (hasCycle) ...[Gap.h16, CycleInsightSection(insight: cycleInsight!)],
                if (hasRestaurantDetails) ...[
                  Gap.h16,
                  _MenuDetailCard(
                    title: 'Restaurant details',
                    icon: AppIcons.mapPin,
                    children: [
                      if (location != null) _MenuDetailRow(icon: AppIcons.mapPin, label: 'Location', value: location),
                      if (categories.isNotEmpty) ...[
                        if (location != null) Gap.h4,
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.w,
                          children: [for (final category in categories) _MenuChip(label: category)],
                        ),
                      ],
                    ],
                  ),
                ],
                if (analysis != null) ...[
                  Gap.h12,
                  _analysisCard(analysis),
                ] else if (_hasLinkedChatMessage) ...[
                  FutureBuilder<String?>(
                    future: _savedChatAnalysis,
                    builder: (context, snapshot) {
                      final savedAnalysis = snapshot.data?.trim();
                      if (savedAnalysis == null || savedAnalysis.isEmpty || _isScoreAvailabilityText(savedAnalysis)) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: EdgeInsets.only(top: 12.w),
                        child: _analysisCard(savedAnalysis),
                      );
                    },
                  ),
                ],
                if (menu.menuItems.isNotEmpty) ...[
                  Gap.h12,
                  _MenuDetailCard(
                    title: 'Menu items',
                    icon: AppIcons.utensils,
                    children: [
                      for (var index = 0; index < menu.menuItems.length; index++) ...[
                        if (index > 0) ...[Gap.h10, Divider(height: 1, color: theme.borderSubtle), Gap.h10],
                        _MenuItemDetails(item: menu.menuItems[index]),
                      ],
                    ],
                  ),
                ],
                if (detectedText != null) ...[
                  Gap.h12,
                  _MenuDetailCard(
                    title: 'Menu text',
                    icon: AppIcons.fileText,
                    children: [Text(detectedText, style: AppTextStyles.body.copyWith(color: theme.textSecondary, height: 1.6))],
                  ),
                ],
                if (analysis == null && menu.menuItems.isEmpty && !hasRestaurantDetails && detectedText == null) ...[
                  Gap.h16,
                  _MenuDetailCard(
                    title: 'Menu details',
                    icon: AppIcons.bookOpen,
                    children: [Text(AppStrings.noMenuDetailsSaved, style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: theme.textSecondary))],
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _analysisCard(String analysis) => _MenuDetailCard(
    title: 'Gut-friendly picks',
    icon: AppIcons.sparkles,
    showHeader: false,
    children: [_MenuAnalysisMarkdown(data: analysis)],
  );

  static bool _usable(String? value) => value?.trim().isNotEmpty == true && value!.trim().toLowerCase() != 'string';

  static Widget _imageFallback(InsightTheme theme) => Container(
    height: 190.w,
    width: double.infinity,
    color: theme.cardSubtle,
    alignment: Alignment.center,
    child: Icon(AppIcons.bookOpen, size: 32.w, color: theme.textTertiary),
  );
}

class _MenuDetailCard extends StatelessWidget {
  const _MenuDetailCard({required this.title, required this.icon, required this.children, this.showHeader = true});

  final String title;
  final IconData icon;
  final List<Widget> children;
  final bool showHeader;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: theme.card,
        borderRadius: BorderRadius.circular(18.w),
        border: Border.all(color: theme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeader) ...[
            Row(
              children: [
                Icon(icon, size: 16.w, color: theme.textSecondary),
                Gap.w8,
                Text(
                  title,
                  style: AppTextStyles.resolve(AppTextRole.footnote, weight: AppTextWeight.semibold).copyWith(color: theme.textPrimary),
                ),
              ],
            ),
            Gap.h10,
          ],
          ...children,
        ],
      ),
    );
  }
}

class _MenuDetailRow extends StatelessWidget {
  const _MenuDetailRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Row(
      children: [
        Icon(icon, size: 14.w, color: theme.textTertiary),
        Gap.w8,
        SizedBox(
          width: 74.w,
          child: Text(label, style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: theme.textSecondary)),
        ),
        Gap.w8,
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: theme.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _MenuAnalysisMarkdown extends StatelessWidget {
  const _MenuAnalysisMarkdown({required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final body = AppTextStyles.body.copyWith(color: theme.textSecondary, height: 1.6);
    return MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: MarkdownStyleSheet(
        p: body,
        strong: body.copyWith(fontWeight: FontWeight.w700, color: theme.textPrimary),
        em: body.copyWith(fontStyle: FontStyle.italic),
        h1: AppTextStyles.headingSm.copyWith(color: theme.textPrimary),
        h2: AppTextStyles.title.copyWith(color: theme.textPrimary),
        h3: AppTextStyles.bodyBold.copyWith(color: theme.textPrimary),
        listBullet: body,
        blockquote: body.copyWith(color: theme.textSecondary),
        blockquoteDecoration: BoxDecoration(
          color: theme.cardSubtle,
          border: Border(left: BorderSide(color: theme.purple, width: 2)),
        ),
      ),
    );
  }
}

class _MenuItemDetails extends StatelessWidget {
  const _MenuItemDetails({required this.item});

  final MenuItemResult item;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final tags = item.dietaryTags.map((tag) => tag.trim()).where((tag) => tag.isNotEmpty && tag.toLowerCase() != 'string').toList();
    final ingredients = item.ingredients.map((ingredient) => ingredient.trim()).where((ingredient) => ingredient.isNotEmpty).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(item.name, style: AppTextStyles.resolve(AppTextRole.bodyEmphasis).copyWith(color: theme.textPrimary)),
            ),
            if (_usable(item.price)) ...[
              Gap.w10,
              Text(
                item.price!.trim(),
                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: theme.textPrimary),
              ),
            ],
          ],
        ),
        if (_usable(item.category)) ...[Gap.h3, Text(item.category!.trim(), style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: theme.textTertiary))],
        if (_usable(item.description)) ...[Gap.h8, Text(item.description.trim(), style: AppTextStyles.body.copyWith(color: theme.textSecondary, height: 1.6))],
        if (_usable(item.gutImpact)) ...[Gap.h8, Text(item.gutImpact!.trim(), style: AppTextStyles.body.copyWith(color: theme.textSecondary, height: 1.6))],
        if (ingredients.isNotEmpty) ...[Gap.h8, Text('Ingredients: ${ingredients.join(', ')}', style: AppTextStyles.body.copyWith(color: theme.textSecondary, height: 1.6))],
        if (tags.isNotEmpty) ...[
          Gap.h8,
          Wrap(
            spacing: 8.w,
            runSpacing: 8.w,
            children: [for (final tag in tags) _MenuChip(label: tag)],
          ),
        ],
      ],
    );
  }

  static bool _usable(String? value) => value?.trim().isNotEmpty == true && value!.trim().toLowerCase() != 'string';
}

class _MenuChip extends StatelessWidget {
  const _MenuChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.w),
      decoration: BoxDecoration(color: theme.cardSubtle, borderRadius: BorderRadius.circular(20.w)),
      child: Text(
        label,
        style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: theme.textSecondary),
      ),
    );
  }
}
