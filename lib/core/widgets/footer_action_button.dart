import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:material_ui/material_ui.dart';

class FooterActionButton extends StatelessWidget {
  const FooterActionButton({super.key, required this.label, this.onTap, this.isEmbedded = false, this.icon, this.isLoading = false});

  final String label;
  final VoidCallback? onTap;
  final bool isEmbedded;
  final IconData? icon;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    if (onTap == null && !isLoading) return const SizedBox.shrink();
    final colorScheme = context.appColorScheme;

    return Padding(
      padding: EdgeInsets.all(isEmbedded ? 0 : AppSizes.p20),
      child: Column(
        children: [
          if (isEmbedded) Gap.h12,
          Semantics(
            button: true,
            label: label,
            enabled: !isLoading && onTap != null,
            onTap: isLoading ? null : onTap,
            excludeSemantics: true,
            child: Material(
              color: AppPalette.transparent,
              child: InkWell(
                onTap: isLoading ? null : onTap,
                borderRadius: BorderRadius.circular(AppSizes.r24),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSizes.r24),
                    border: Border.all(color: colorScheme.border, width: 1),
                    color: isEmbedded ? colorScheme.elevatedSurface.withAlpha(77) : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (isLoading)
                        SizedBox(
                          width: isEmbedded ? 14.sp : 14,
                          height: isEmbedded ? 14.sp : 14,
                          child: CircularProgressIndicator(strokeWidth: 1.5, color: colorScheme.textPrimary),
                        )
                      else
                        Icon(icon ?? AppIcons.arrowRight, size: isEmbedded ? 14.sp : 14, color: colorScheme.textPrimary),
                      Gap.w8,
                      Flexible(
                        child: Text(label, softWrap: true, style: AppTextStyles.buttonSmall.copyWith(color: colorScheme.textPrimary)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Gap.h12,
        ],
      ),
    );
  }
}
