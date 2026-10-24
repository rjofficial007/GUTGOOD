import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/ai_display_text.dart';
import 'package:gutgood/core/utils/date_formatter.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/history/domain/repositories/history_repository.dart';
import 'package:gutgood/features/product_details/presentation/utils/scan_result_utils.dart';
import 'package:gutgood/features/product_details/presentation/widgets/scan_detail_loading_skeleton.dart';
import 'package:gutgood/infrastructure/firebase/firestore/chat_firestore_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Details view for ingredient and nutrition label scans.
///
/// Label scans have no GutGood score, so this screen focuses on the saved
/// label analysis and the facts the scan actually returned.
class LabelDetailScreen extends StatefulWidget {
  const LabelDetailScreen({super.key, required this.scanData});

  final ScanResult scanData;

  @override
  State<LabelDetailScreen> createState() => _LabelDetailScreenState();
}

class _LabelDetailScreenState extends State<LabelDetailScreen> {
  late ScanResult _scanData;
  late final Future<void> _historyLoad;
  bool _isLoadingHistory = false;
  ScanResult get scanData => _scanData;
  bool get _hasLinkedChatMessage =>
      scanData.chatMessageId?.trim().isNotEmpty == true ||
      scanData.scanId?.trim().isNotEmpty == true;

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
      if (scanData.chatMessageId?.trim().isNotEmpty == true)
        scanData.chatMessageId!.trim(),
      if (scanData.scanId?.trim().isNotEmpty == true)
        scanData.scanId!.trim().replaceFirst(RegExp(r'_scan$'), ''),
    };
    if (messageIds.isEmpty) return null;

    try {
      for (final messageId in messageIds) {
        final message = await sl<ChatFirestoreService>().getMessageById(
          messageId,
        );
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

  String? _analysisText() {
    final rawData = scanData.rawData;
    for (final value in [
      rawData?['analysisText'],
      rawData?['analysis'],
      scanData.summary,
      scanData.impact,
    ]) {
      final text = value?.toString().trim();
      if (text == null ||
          text.isEmpty ||
          text.toLowerCase() == 'string' ||
          _isScoreAvailabilityText(text)) {
        continue;
      }
      return text;
    }
    return null;
  }

  bool _isScoreAvailabilityText(String value) {
    final normalized = value.toLowerCase();
    return normalized.contains('score unavailable') ||
        normalized.contains('gutgood score could not be calculated');
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingHistory) {
      return const ScanDetailLoadingSkeleton(title: 'Label details');
    }

    final theme = context.insightTheme;
    final imageUrl = scanData.displayImageUrl ?? scanData.userImageUrl;
    final analysis = _analysisText();
    final brand = scanData.brand.trim();
    final allergens = parseAllergenItems(scanData.allergens);
    final additives = scanData.additiveItems;
    final hasGrades = scanData.nutriscore != null || scanData.novaGroup != null;
    final nutrients = scanData.nutrients;
    final hasNutrition = nutrients != null &&
        [
          nutrients.calories,
          nutrients.proteins,
          nutrients.carbs,
          nutrients.sugars,
          nutrients.fiber,
          nutrients.fat,
          nutrients.saturatedFat,
          nutrients.salt,
        ].any((value) => value != null);
    final hasProductDetails =
        (brand.isNotEmpty && brand.toLowerCase() != 'gutgood') ||
        (scanData.servingSize?.trim().isNotEmpty ?? false) ||
        (scanData.barcode?.trim().isNotEmpty ?? false);
    final photoUrl = imageUrl?.trim();

    return Scaffold(
      backgroundColor: theme.scaffold,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          GutSliverAppBar(
            title: 'Label details',
            centerTitle: true,
            showBrandingIcon: false,
            backgroundColor: theme.scaffold,
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 28.w),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (photoUrl?.isNotEmpty == true) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20.w),
                    child: CachedNetworkImage(
                      imageUrl: photoUrl!,
                      height: 190.w,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        height: 190.w,
                        color: theme.cardSubtle,
                      ),
                      errorWidget: (_, _, _) => _imageFallback(theme),
                    ),
                  ),
                  Gap.h16,
                ],
                Text(
                  scanData.productName,
                  softWrap: true,
                  style: AppTextStyles.resolve(
                    AppTextRole.titleMedium,
                    weight: AppTextWeight.semibold,
                    height: 1.3,
                  ).copyWith(color: theme.textPrimary),
                ),
                Gap.h8,
                Row(
                  children: [
                    Icon(
                      LucideIcons.circleCheck,
                      size: 15.w,
                      color: AppPalette.green500,
                    ),
                    Gap.w5,
                    Text(
                      'Label analyzed',
                      style: AppTextStyles.resolve(
                        AppTextRole.bodySmall,
                        weight: AppTextWeight.bold,
                      ).copyWith(color: AppPalette.green500),
                    ),
                    Gap.w8,
                    Text(
                      '•',
                      style: AppTextStyles.inheritedStyle.copyWith(
                        color: theme.textTertiary,
                      ),
                    ),
                    Gap.w8,
                    Flexible(
                      child: Text(
                        DateFormatter.formatFull(scanData.createdAt),
                        style: AppTextStyles.resolve(
                          AppTextRole.bodySmall,
                        ).copyWith(color: theme.textSecondary),
                      ),
                    ),
                  ],
                ),
                if (hasProductDetails) ...[
                  Gap.h16,
                  _LabelDetailCard(
                    title: 'Product details',
                    icon: LucideIcons.fileText,
                    children: [
                      if (brand.isNotEmpty && brand.toLowerCase() != 'gutgood')
                        _DetailRow(
                          icon: LucideIcons.tag,
                          label: 'Brand',
                          value: brand,
                        ),
                      if (scanData.servingSize?.trim().isNotEmpty == true)
                        _DetailRow(
                          icon: LucideIcons.scale,
                          label: 'Serving',
                          value: scanData.servingSize!.trim(),
                        ),
                      if (scanData.barcode?.trim().isNotEmpty == true)
                        _DetailRow(
                          icon: LucideIcons.scan,
                          label: 'Barcode',
                          value: scanData.barcode!.trim(),
                        ),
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
                      if (savedAnalysis == null ||
                          savedAnalysis.isEmpty ||
                          _isScoreAvailabilityText(savedAnalysis)) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: EdgeInsets.only(top: 12.w),
                        child: _analysisCard(savedAnalysis),
                      );
                    },
                  ),
                ],
                if (hasGrades) ...[
                  Gap.h12,
                  _LabelDetailCard(
                    title: 'Scores & grades',
                    icon: LucideIcons.gauge,
                    children: [
                      if (scanData.nutriscore != null)
                        _DetailRow(
                          icon: LucideIcons.circleCheck,
                          label: 'Nutri-Score',
                          value: scanData.nutriscore!,
                        ),
                      if (scanData.novaGroup != null)
                        _DetailRow(
                          icon: LucideIcons.circleCheck,
                          label: 'NOVA group',
                          value: scanData.novaGroup!,
                        ),
                    ],
                  ),
                ],
                if (scanData.ingredients.isNotEmpty) ...[
                  Gap.h12,
                  _LabelDetailCard(
                    title: 'Ingredients',
                    icon: LucideIcons.leaf,
                    children: [
                      for (final ingredient in scanData.ingredients)
                        _FactRow(
                          title: ingredient.name,
                          detail: ingredient.impact,
                        ),
                    ],
                  ),
                ],
                if (additives.isNotEmpty) ...[
                  Gap.h12,
                  _LabelDetailCard(
                    title: 'Additives',
                    icon: LucideIcons.flaskConical,
                    children: [
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.w,
                        children: [
                          for (final additive in additives)
                            _FactChip(label: additive),
                        ],
                      ),
                    ],
                  ),
                ],
                if (allergens.isNotEmpty) ...[
                  Gap.h12,
                  _LabelDetailCard(
                    title: 'Allergens',
                    icon: LucideIcons.triangleAlert,
                    children: [
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.w,
                        children: [
                          for (final allergen in allergens)
                            _FactChip(label: allergen),
                        ],
                      ),
                    ],
                  ),
                ],
                if (hasNutrition) ...[
                  Gap.h12,
                  _LabelDetailCard(
                    title: 'Nutrition facts',
                    icon: LucideIcons.flame,
                    children: [_NutritionFacts(scan: scanData)],
                  ),
                ],
                if (analysis == null &&
                    !hasProductDetails &&
                    scanData.ingredients.isEmpty &&
                    !hasGrades &&
                    additives.isEmpty &&
                    allergens.isEmpty &&
                    !hasNutrition) ...[
                  Gap.h16,
                  _LabelDetailCard(
                    title: 'Label details',
                    icon: LucideIcons.fileText,
                    children: [
                      Text(
                        'No label details were saved for this scan.',
                        style: AppTextStyles.resolve(
                          AppTextRole.bodySmall,
                        ).copyWith(color: theme.textSecondary),
                      ),
                    ],
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _analysisCard(String analysis) => _LabelDetailCard(
    title: 'Label analysis',
    icon: LucideIcons.notebookPen,
    children: [_AnalysisMarkdown(data: analysis)],
  );

  static Widget _imageFallback(InsightTheme theme) => Container(
    height: 190.w,
    width: double.infinity,
    color: theme.cardSubtle,
    alignment: Alignment.center,
    child: Icon(LucideIcons.fileText, size: 32.w, color: theme.textTertiary),
  );
}

class _LabelDetailCard extends StatelessWidget {
  const _LabelDetailCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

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
          Row(
            children: [
              Icon(icon, size: 16.w, color: theme.textSecondary),
              Gap.w8,
              Text(
                title,
                style: AppTextStyles.resolve(
                  AppTextRole.body,
                  weight: AppTextWeight.semibold,
                ).copyWith(color: theme.textPrimary),
              ),
            ],
          ),
          Gap.h10,
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: 8.w),
      child: Row(
        children: [
          Icon(icon, size: 14.w, color: theme.textTertiary),
          Gap.w8,
          SizedBox(
            width: 74.w,
            child: Text(
              label,
              style: AppTextStyles.resolve(
                AppTextRole.bodySmall,
              ).copyWith(color: theme.textSecondary),
            ),
          ),
          Gap.w8,
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.resolve(
                AppTextRole.body,
                weight: AppTextWeight.semibold,
              ).copyWith(color: theme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisMarkdown extends StatelessWidget {
  const _AnalysisMarkdown({required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    final body = AppTextStyles.body.copyWith(
      color: theme.textSecondary,
      height: 1.6,
    );

    return MarkdownBody(
      data: data,
      selectable: true,
      styleSheet: MarkdownStyleSheet(
        p: body,
        strong: body.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.textPrimary,
        ),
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

class _FactRow extends StatelessWidget {
  const _FactRow({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: 12.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.dot, size: 16.w, color: theme.purple),
          Gap.w8,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.resolve(
                    AppTextRole.body,
                    weight: AppTextWeight.semibold,
                  ).copyWith(color: theme.textPrimary),
                ),
                if (detail.trim().isNotEmpty) ...[
                  Gap.h3,
                  Text(
                    detail,
                    style: AppTextStyles.resolve(
                      AppTextRole.bodySmall,
                    ).copyWith(color: theme.textSecondary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.w),
      decoration: BoxDecoration(
        color: theme.cardSubtle,
        borderRadius: BorderRadius.circular(20.w),
      ),
      child: Text(
        label,
        style: AppTextStyles.resolve(
          AppTextRole.bodySmall,
          weight: AppTextWeight.semibold,
        ).copyWith(color: theme.textSecondary),
      ),
    );
  }
}

class _NutritionFacts extends StatelessWidget {
  const _NutritionFacts({required this.scan});

  final ScanResult scan;

  @override
  Widget build(BuildContext context) {
    final data = scan.nutrients!;
    final basisLabel = scan.nutritionBasis != null
        ? scan.nutritionBasisLabel
        : scan.servingSize?.trim();
    final facts = <(String, String)>[
      if (data.calories != null)
        ('Calories', '${data.calories!.toStringAsFixed(0)} kcal'),
      if (data.proteins != null) ('Protein', '${data.proteins} g'),
      if (data.carbs != null) ('Carbohydrates', '${data.carbs} g'),
      if (data.sugars != null) ('Sugars', '${data.sugars} g'),
      if (data.fiber != null) ('Fiber', '${data.fiber} g'),
      if (data.fat != null) ('Fat', '${data.fat} g'),
      if (data.saturatedFat != null)
        ('Saturated fat', '${data.saturatedFat} g'),
      if (data.salt != null) ('Salt', '${data.salt} g'),
    ];

    return Column(
      children: [
        for (final (label, value) in facts)
          _NutritionRow(label: label, value: value),
        if (basisLabel?.isNotEmpty == true) ...[
          Gap.h8,
          Text(
            basisLabel!,
            style: AppTextStyles.resolve(
              AppTextRole.bodySmall,
            ).copyWith(color: context.insightTheme.textSecondary),
          ),
        ],
      ],
    );
  }
}

class _NutritionRow extends StatelessWidget {
  const _NutritionRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: 8.w),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.resolve(
                AppTextRole.bodySmall,
              ).copyWith(color: theme.textSecondary),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.resolve(
              AppTextRole.body,
              weight: AppTextWeight.semibold,
            ).copyWith(color: theme.textPrimary),
          ),
        ],
      ),
    );
  }
}
