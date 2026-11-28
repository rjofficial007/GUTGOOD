part of 'scan_result_widgets.dart';

/// Allergen presentation component.

class ScanAllergensSection extends StatelessWidget {
  const ScanAllergensSection({super.key, required this.scanData});
  final ScanResult scanData;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final items = parseAllergenItems(scanData.allergens);
    final visible = items.take(3).toList();
    final hasItems = items.isNotEmpty;
    final hasMore = items.length > visible.length;
    final color = hasItems ? t.negative : t.positive;

    if (!hasItems) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(hasItems ? AppIcons.triangleAlert : AppIcons.checkCircle, color: color, size: 20.sp),
            Gap.w10,
            Expanded(
              child: _ScanHeaderWithSeeAll(
                title: AppStrings.allergensLabel,
                subtitle: hasItems ? 'Potential gut triggers detected' : 'No allergens declared for this product',
                showAction: hasMore,
                onTap: () => context.push(
                  AppRoutes.scanListDetail,
                  extra: ScanListDetailArgs(kind: ScanListKind.allergens, scan: scanData),
                ),
              ),
            ),
          ],
        ),
        Gap.h16,
        ...visible.map(
          (name) => _buildModernFactorCard(
            context,
            _ScanFactor(
              icon: AppIcons.warningAmber,
              iconColor: t.negative,
              title: name,
              subtitle: 'Potential gut trigger detected',
              badgeColor: t.negative,
              onTap: () => context.push(
                AppRoutes.scanListDetail,
                extra: ScanListDetailArgs(kind: ScanListKind.allergens, scan: scanData),
              ),
            ),
            isPositive: false,
          ),
        ),
      ],
    );
  }
}

/// 🌟 Section 10: Scan details (provenance footer rows).
