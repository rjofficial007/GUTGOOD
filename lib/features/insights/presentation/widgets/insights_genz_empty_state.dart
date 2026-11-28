import 'dart:ui' show ImageFilter;

import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/scanner/presentation/utils/scanner_route_handler.dart';
import 'package:material_ui/material_ui.dart';

/// Baseline state shown while Insights is waiting for useful food data.
class InsightsGenzEmptyState extends StatelessWidget {
  const InsightsGenzEmptyState({super.key, required this.recentMeals});

  final int recentMeals;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasMeal = recentMeals > 0;
    final ink = isDark ? Colors.white : const Color(0xFF0B0B12);
    final mutedInk = isDark ? Colors.white70 : ink.withValues(alpha: 0.72);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20.w, 24.w, 20.w, 28.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF211A31) : const Color(0xFFC3A8FF),
              borderRadius: BorderRadius.circular(30.w),
              border: isDark ? Border.all(color: const Color(0xFF3B2D55)) : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    width: 120.w,
                    height: 150.w,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        Transform.translate(
                          offset: Offset(1.w, 12.w),
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(sigmaX: 12.w, sigmaY: 12.w),
                            child: ColorFiltered(
                              colorFilter: const ColorFilter.mode(Color(0x8064528E), BlendMode.srcIn),
                              child: Image.asset('assets/images/a-bulb.webp', fit: BoxFit.contain),
                            ),
                          ),
                        ),
                        Image.asset('assets/images/a-bulb.webp', fit: BoxFit.contain),
                      ],
                    ),
                  ),
                ),
                Gap.h10,
                Text(
                  'unlock your\ninsights',
                  style: AppTextStyles.genzCardTitle.copyWith(color: ink, fontSize: 34.w, height: 0.98, letterSpacing: -1.5),
                  textAlign: TextAlign.center,
                ),
                Gap.h16,
                Text(
                  hasMeal
                      ? 'Your food baseline is underway. Keep logging meals; you can share how you feel in chat for extra context.'
                      : 'Log a meal to build your baseline. Log a symptom in chat to spot patterns.',
                  style: AppTextStyles.genzCardDescription.copyWith(color: mutedInk, fontSize: 16, height: 1.45, fontWeight: FontWeight.w500),
                  textAlign: TextAlign.center,
                ),
                Gap.h20,
                _EmptyStateActionButton(label: 'scan a meal', isPrimary: true, isDark: isDark, onTap: () => openScannerAndProcessResult(context, 'food')),
                Gap.h10,
                _EmptyStateActionButton(label: 'log a symptom', isPrimary: false, isDark: isDark, onTap: () => context.go(AppRoutes.chat)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStateActionButton extends StatelessWidget {
  const _EmptyStateActionButton({required this.label, required this.isPrimary, required this.isDark, required this.onTap});

  final String label;
  final bool isPrimary;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0B0B12);
    final foreground = isPrimary ? (isDark ? ink : Colors.white) : (isDark ? Colors.white : ink);
    final background = isPrimary ? (isDark ? Colors.white : ink) : Colors.transparent;

    return SizedBox(
      width: double.infinity,
      height: 58.w,
      child: Material(
        color: background,
        shape: StadiumBorder(
          side: isPrimary ? BorderSide.none : BorderSide(color: isDark ? const Color(0xFF756694) : const Color(0xFF8E79BD), width: 2.w),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: AppTextStyles.genzButtonLabel.copyWith(color: foreground, fontSize: 16, fontWeight: FontWeight.w900),
              ),
              if (isPrimary) ...[Gap.w8, Icon(AppIcons.arrowRight, color: foreground, size: 18.w)],
            ],
          ),
        ),
      ),
    );
  }
}
