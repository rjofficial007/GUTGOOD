part of 'scan_result_widgets.dart';

/// Nutrient metrics and factor presentation components.

class ScanMetricsRow extends StatelessWidget {
  const ScanMetricsRow({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final nova = scanData.effectiveNovaGroup;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final metrics = <Widget>[
      _MetricCard(icon: _impactIcon, color: _impactColor(context), value: _impactWord, label: 'Impact'),
      _MetricCard(icon: AppIcons.sparkles, color: _novaColor(context, nova), value: _novaWord(nova), label: 'NOVA ${nova.group}'),
      if (scanData.scoreAvailable) _MetricCard(icon: AppIcons.shield, color: _barrierColor(context), value: _barrierWord, label: 'Barrier'),
      if (scanData.foodType.trim().isNotEmpty)
        _MetricCard(icon: _foodTypeIcon(scanData.foodType), color: _foodTypeColor(context, scanData.foodType), value: _singleFoodType(scanData.foodType), label: 'Food Type'),
    ];
    final row = Row(
      crossAxisAlignment: isCupertino ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < metrics.length; i++) ...[if (i > 0) Gap.w6, Expanded(child: metrics[i])],
      ],
    );

    return isCupertino ? IntrinsicHeight(child: row) : row;
  }

  IconData get _impactIcon {
    switch (scanData.impactType) {
      case ImpactType.positive:
        return AppIcons.heart;
      case ImpactType.negative:
        return AppIcons.alertCircle;
      case ImpactType.neutral:
        return AppIcons.sparkles;
    }
  }

  String get _impactWord {
    switch (scanData.impactType) {
      case ImpactType.positive:
        return 'Gut Friendly';
      case ImpactType.negative:
        return 'Gut Heavy';
      case ImpactType.neutral:
        return 'Moderate';
    }
  }

  String _novaWord(NovaGroup? nova) {
    if (nova == null) return '–';
    switch (nova.group) {
      case 1:
        return 'Unprocessed';
      case 2:
        return 'Lightly Processed';
      case 3:
        return 'Processed';
      case 4:
        return 'Ultra-Processed';
      default:
        return nova.label;
    }
  }

  Color _impactColor(BuildContext context) {
    final t = context.bentoTheme;
    switch (scanData.impactType) {
      case ImpactType.positive:
        return t.positive;
      case ImpactType.negative:
        return t.negative;
      case ImpactType.neutral:
        return AppPalette.orange;
    }
  }

  Color _novaColor(BuildContext context, NovaGroup? nova) {
    final t = context.bentoTheme;
    if (nova == null) return AppPalette.orange;
    switch (nova.group) {
      case 1:
        return t.positive;
      case 2:
        return const Color(0xFF0284C7);
      case 3:
        return AppPalette.orange;
      case 4:
        return t.negative;
      default:
        return AppPalette.orange;
    }
  }

  String get _barrierWord {
    if (!scanData.scoreAvailable) return 'Unavailable';
    final s = scanData.score;
    if (s >= 80) return 'Gut Support';
    if (s >= 60) return 'Steady';
    if (s >= 50) return 'Moderate';
    if (s >= 25) return 'Sensitive';
    return 'At risk';
  }

  Color _barrierColor(BuildContext context) {
    final t = context.bentoTheme;
    if (!scanData.scoreAvailable) return t.textTertiary;
    return GutScoreUtils.getScoreColor(scanData.score);
  }

  Color _foodTypeColor(BuildContext context, String foodType) {
    final t = context.bentoTheme;
    final type = foodType.toLowerCase();

    if (type.contains('drink') || type.contains('beverage') || type.contains('water') || type.contains('tea') || type.contains('juice') || type.contains('smoothie') || type.contains('coffee')) {
      return const Color(0xFF0284C7); // Sky Blue for drinks
    }
    if (type.contains('snack') ||
        type.contains('chip') ||
        type.contains('sweet') ||
        type.contains('dessert') ||
        type.contains('candy') ||
        type.contains('cookie') ||
        type.contains('cake') ||
        type.contains('ice cream')) {
      return const Color(0xFFEC4899); // Pink / Rose for snacks & desserts
    }
    if (type.contains('veg') || type.contains('fruit') || type.contains('salad') || type.contains('green') || type.contains('produce') || type.contains('plant')) {
      return t.positive; // Emerald Green for produce
    }
    if (type.contains('grain') ||
        type.contains('bread') ||
        type.contains('pasta') ||
        type.contains('noodle') ||
        type.contains('rice') ||
        type.contains('cereal') ||
        type.contains('bakery') ||
        type.contains('wrap') ||
        type.contains('sandwich')) {
      return const Color(0xFFD97706); // Warm Amber for grains & bakery
    }
    if (type.contains('dairy') || type.contains('yogurt') || type.contains('cheese') || type.contains('milk')) {
      return const Color(0xFF6366F1); // Indigo for dairy
    }
    if (type.contains('bean') || type.contains('legume') || type.contains('lentil') || type.contains('nut') || type.contains('seed')) {
      return const Color(0xFFB45309); // Ochre / Brown for nuts & legumes
    }

    return const Color(0xFF8B5CF6); // Vibrant Purple for mains, stir-fry, meats & seafood
  }

  IconData _foodTypeIcon(String foodType) {
    final type = foodType.toLowerCase();

    if (type.contains('drink') || type.contains('beverage') || type.contains('water') || type.contains('juice') || type.contains('tea') || type.contains('coffee')) {
      return AppIcons.droplet;
    }
    if (type.contains('snack') || type.contains('sweet') || type.contains('dessert') || type.contains('candy') || type.contains('cookie')) {
      return AppIcons.cookie;
    }
    if (type.contains('veg') || type.contains('fruit') || type.contains('salad') || type.contains('green')) {
      return AppIcons.salad;
    }
    if (type.contains('grain') || type.contains('bread') || type.contains('rice') || type.contains('wheat')) {
      return AppIcons.wheat;
    }
    if (type.contains('dairy') || type.contains('milk') || type.contains('cheese') || type.contains('yogurt')) {
      return AppIcons.milk;
    }
    if (type.contains('meat') || type.contains('beef') || type.contains('chicken') || type.contains('pork')) {
      return AppIcons.beef;
    }
    if (type.contains('fish') || type.contains('seafood')) {
      return AppIcons.fish;
    }
    if (type.contains('stir') || type.contains('flame')) {
      return AppIcons.flame;
    }

    return AppIcons.utensils;
  }

  String _singleFoodType(String value) => value.split(RegExp(r'[,;|\n]')).first.trim().capitalizeFirst();
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.color, required this.value, required this.label});

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final isNumber = RegExp(r'^\d+$').hasMatch(value);
    final valueRole = isNumber ? AppTextRole.bodySmall : AppTextRole.caption;

    final bgStart = color.withValues(alpha: isDark ? 0.22 : 0.12);
    final bgEnd = color.withValues(alpha: isDark ? 0.12 : 0.04);

    return Container(
      height: isCupertino ? null : 100.h,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [bgStart, bgEnd]),
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.12 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 4.w),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: isCupertino ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: isDark ? 0.28 : 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18.sp, color: color),
          ),
          Gap.h2,
          SizedBox(
            height: isCupertino ? null : 28.h,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Text(
                value,
                style: AppTextStyles.resolve(valueRole, weight: AppTextWeight.bold, height: 1.1).copyWith(color: color),
                textAlign: TextAlign.center,
                softWrap: true,
              ),
            ),
          ),
          Gap.h2,
          Text(
            label,
            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: t.textSecondary),
            textAlign: TextAlign.center,
            softWrap: true,
          ),
        ],
      ),
    );
  }
}

class _ScanFactor {
  _ScanFactor({required this.icon, required this.iconColor, required this.title, required this.subtitle, this.valueText, this.badgeColor, this.trailing, this.onTap});

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? valueText;
  final Color? badgeColor;
  final Widget? trailing;
  final VoidCallback? onTap;
}

Widget _buildModernFactorCard(BuildContext context, _ScanFactor item, {required bool isPositive}) {
  final t = context.bentoTheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final isCupertino = AppVisualStyle.useCupertinoLook;

  final accentColor = item.badgeColor ?? item.iconColor;
  final cardShade = accentColor.withValues(alpha: isDark ? 0.16 : 0.08);
  final iconBgColor = accentColor.withValues(alpha: isDark ? 0.28 : 0.16);
  final valueBgColor = accentColor.withValues(alpha: isDark ? 0.25 : 0.14);

  final content = Row(
    children: [
      Container(
        padding: EdgeInsets.all(8.w),
        decoration: BoxDecoration(color: iconBgColor, shape: BoxShape.circle),
        child: Icon(item.icon, size: 16.sp, color: accentColor),
      ),
      Gap.w12,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.title.capitalizeFirst(),
              softWrap: true,
              style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.2).copyWith(color: t.textPrimary),
            ),
            Gap.h2,
            Text(
              item.subtitle.capitalizeFirst(),
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.regular, height: 1.3).copyWith(color: t.textSecondary),
              softWrap: true,
            ),
          ],
        ),
      ),
      if (item.valueText != null) ...[
        Gap.w8,
        Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
          decoration: BoxDecoration(color: valueBgColor, borderRadius: BorderRadius.circular(8.r)),
          child: Text(
            item.valueText!,
            style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: accentColor),
          ),
        ),
      ],
      if (item.onTap != null || item.trailing != null) ...[
        Gap.w8,
        item.trailing ??
            Container(
              padding: EdgeInsets.all(4.w),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: isDark ? 0.22 : 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(AppIcons.chevronRight, size: 14.sp, color: accentColor),
            ),
      ],
    ],
  );

  return Container(
    margin: EdgeInsets.only(bottom: 8.h),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: Container(
          constraints: BoxConstraints(minHeight: isCupertino && item.onTap != null ? 44 : 0),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h),
          decoration: BoxDecoration(color: cardShade, borderRadius: BorderRadius.circular(14.r)),
          child: content,
        ),
      ),
    ),
  );
}

/// 🌟 Section 4: "What works for you" (positive factors).
