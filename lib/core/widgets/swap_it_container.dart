import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/widgets/widgets.dart';

class SwapItContainer extends StatefulWidget {
  const SwapItContainer({super.key, required this.swaps, this.onSeeMore, this.isEmbedded = false, this.isLoading = false});
  final List<ProductSwap> swaps;
  final VoidCallback? onSeeMore;
  final bool isEmbedded;
  final bool isLoading;

  @override
  State<SwapItContainer> createState() => _SwapItContainerState();
}

class _SwapItContainerState extends State<SwapItContainer> {
  final ScrollController _swapsScroll = ScrollController();

  @override
  void didUpdateWidget(covariant SwapItContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.swaps.length > oldWidget.swaps.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_swapsScroll.hasClients) {
          _swapsScroll.animateTo(_swapsScroll.position.maxScrollExtent, duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 350)), curve: Curves.easeOutCubic);
        }
      });
    }
  }

  void _handleShowMore() {
    if (widget.isLoading) return;
    widget.onSeeMore?.call();
  }

  @override
  void dispose() {
    _swapsScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final swaps = widget.swaps;
    final isEmbedded = widget.isEmbedded;
    final colorScheme = context.appColorScheme;

    return Container(
      margin: isEmbedded ? EdgeInsets.zero : EdgeInsets.only(bottom: AppSizes.p24, right: AppSizes.p16),
      decoration: BoxDecoration(
        color: isEmbedded ? AppPalette.transparent : colorScheme.cardBackground,
        borderRadius: isEmbedded
            ? null
            : BorderRadius.only(topLeft: const Radius.circular(4), topRight: Radius.circular(AppSizes.r32), bottomLeft: Radius.circular(AppSizes.r32), bottomRight: Radius.circular(AppSizes.r32)),
        border: isEmbedded ? null : Border.all(color: colorScheme.borderSubtle),
        boxShadow: isEmbedded ? null : [BoxShadow(color: colorScheme.surfaceSubtle, blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: isEmbedded ? EdgeInsets.only(bottom: AppSizes.p16) : EdgeInsets.all(AppSizes.p20),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(AppSizes.p10),
                  decoration: BoxDecoration(color: colorScheme.textPrimary, borderRadius: BorderRadius.circular(AppSizes.r12)),
                  child: Icon(AppIcons.salad, size: AppSizes.icon32, color: colorScheme.cardBackground),
                ),
                Gap.w10,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppStrings.swapItFeelBetter, style: context.title.copyWith(color: colorScheme.textPrimary)),
                      Text(AppStrings.easySwapsDesc, softWrap: true, style: context.label.copyWith(color: colorScheme.textMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (!isEmbedded)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSizes.p20),
              child: Divider(color: colorScheme.borderSubtle, height: 1),
            ),

          // Swaps Scroll
          Padding(
            padding: isEmbedded ? EdgeInsets.symmetric(vertical: AppSizes.p8) : EdgeInsets.all(AppSizes.p20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isOnlyEmbeddedSwap = isEmbedded && swaps.length == 1;
                return SingleChildScrollView(
                  controller: _swapsScroll,
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: swaps.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final swap = entry.value;
                      final benefitTags = <String>[
                        ...swap.benefits,
                        if (swap.alternative != null)
                          ...swap.alternative!.benefitTags,
                        if (swap.alternative != null)
                          ...swap.alternative!.benefits.map(
                            (benefit) => benefit.title,
                          ),
                      ]
                          .map((benefit) => benefit.trim())
                          .where(
                            (benefit) =>
                                benefit.isNotEmpty &&
                                benefit.toLowerCase() != 'string',
                          )
                          .toSet()
                          .take(3)
                          .toList();
                      return Padding(
                        padding: EdgeInsets.only(right: idx == swaps.length - 1 ? 0 : AppSizes.p12),
                        child: InkWell(
                          onTap: () => context.push(AppRoutes.swapDetail, extra: swap),
                          child: SwapCard(
                            title: swap.title,
                            subtitle: swap.subtitle,
                            imageKeyword: swap.imageKeyword,
                            imageUrl: swap.imageUrl,
                            tag: swap.tag,
                            benefitTags: benefitTags,
                            badge: swap.badge,
                            width: isOnlyEmbeddedSwap
                                ? constraints.maxWidth
                                : (isEmbedded ? 200 : 140),
                            imageHeight: isOnlyEmbeddedSwap
                                ? 148
                                : (isEmbedded ? 120 : null),
                            cardHeight: isOnlyEmbeddedSwap ? 250 : 230,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),

          FooterActionButton(
            label: AppStrings.seeMoreSwaps,
            onTap: widget.onSeeMore == null ? null : _handleShowMore,
            isEmbedded: isEmbedded,
            icon: AppIcons.refreshCcw,
            isLoading: widget.isLoading,
          ),
        ],
      ),
    );
  }
}
