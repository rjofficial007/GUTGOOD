import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/profile/presentation/data/cycle_sync_data.dart';
import 'package:material_ui/material_ui.dart';

/// Compact, phase-aware Cycle Sync card shared by Insights and Chat.
class CycleSyncSummaryCard extends StatelessWidget {
  const CycleSyncSummaryCard({super.key, required this.phase, required this.onTap});

  final String? phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final phaseLabel = phase?.trim() ?? '';
    final hasPhase = phaseLabel.isNotEmpty;
    final guidance = cycleGuidanceFor(hasPhase ? cyclePhaseIndex(phaseLabel) : -1);
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pinkAccent = isDark ? const Color(0xFFFF80AB) : const Color(0xFFE95088);
    final borderRadius = BorderRadius.circular(21.w);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: Ink(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.w),
          decoration: BoxDecoration(
            color: isDark ? colors.elevatedSurface : const Color(0xFFFFEFF4),
            borderRadius: borderRadius,
            border: isDark ? Border.all(color: colors.border) : null,
          ),
          child: Row(
            children: [
              Container(
                width: 44.w,
                height: 44.w,
                decoration: BoxDecoration(color: isDark ? const Color(0xFF47253A) : const Color(0xFFFFDCE8), shape: BoxShape.circle),
                child: Icon(AppIcons.flower, size: 23.w, color: pinkAccent),
              ),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(AppStrings.cycleSyncTitle, style: AppTextStyles.genzSubheading.copyWith(color: colors.textPrimary, fontSize: 15)),
                    Text(
                      hasPhase ? guidance.phase : 'Choose your cycle phase',
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold).copyWith(color: isDark ? pinkAccent : const Color(0xFFB13D68)),
                    ),
                    Text(
                      'Your food guidance for today',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.genzCardDescription.copyWith(color: colors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Gap.w8,
              Icon(AppIcons.chevronRight, size: 19.w, color: colors.textPrimary),
            ],
          ),
        ),
      ),
    );
  }
}
