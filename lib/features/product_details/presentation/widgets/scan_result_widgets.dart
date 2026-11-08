import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/theme/insight_bento_theme.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/extensions.dart';
import 'package:gutgood/core/utils/gut_score_utils.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/utils/yuka_score.dart';
import 'package:gutgood/core/widgets/bento_card.dart';
import 'package:gutgood/features/product_details/presentation/utils/scan_result_utils.dart';
import 'package:gutgood/features/product_details/presentation/widgets/product_detail_header_tag.dart';
import 'package:intl/intl.dart';


part 'scan_score_gauge.dart';
part 'scan_score_header.dart';
part 'scan_score_section.dart';
part 'scan_metrics.dart';
part 'scan_working_section.dart';
part 'scan_watch_section.dart';
part 'scan_swaps_section.dart';
part 'scan_additives_section.dart';
part 'scan_ingredients_section.dart';
part 'scan_allergens_section.dart';
part 'scan_details_card.dart';
part 'scan_footer_card.dart';
part 'cycle_insight_section.dart';
part 'save_button.dart';

bool _isEstimatedTypicalServing(String? servingSize) =>
    servingSize?.trim().toLowerCase().startsWith('estimated typical serving:') ??
    false;

class _ScanSeeAllAction extends StatelessWidget {
  const _ScanSeeAllAction({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final theme = context.bentoTheme;
    final visual = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          AppStrings.seeAll,
          style: AppTextStyles.resolve(
            AppTextRole.caption,
            weight: AppTextWeight.semibold,
          ).copyWith(color: theme.textSecondary),
        ),
        Icon(AppIcons.chevronRight, size: 16.sp, color: theme.textQuaternary),
      ],
    );

    return Semantics(
      button: true,
      label: AppStrings.seeAll,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: isCupertino
            ? ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Center(child: visual),
              )
            : visual,
      ),
    );
  }
}

/// Keeps a section's title and subtitle grouped and vertically centered beside
/// the View all action's 44px touch target.
class _ScanHeaderWithSeeAll extends StatelessWidget {
  const _ScanHeaderWithSeeAll({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showAction = true,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    final theme = context.bentoTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: AppTextStyles.resolve(
                  AppTextRole.bodySmall,
                  weight: AppTextWeight.semibold,
                  height: 1.2,
                ).copyWith(color: theme.textPrimary),
              ),
              Text(
                subtitle,
                style: AppTextStyles.resolve(
                  AppTextRole.caption,
                  weight: AppTextWeight.regular,
                  height: 1.2,
                ).copyWith(color: theme.textSecondary),
              ),
            ],
          ),
        ),
        if (showAction) ...[
          Gap.w4,
          _ScanSeeAllAction(onTap: onTap),
        ],
      ],
    );
  }
}

