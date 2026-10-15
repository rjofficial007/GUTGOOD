part of 'bento_widgets.dart';

/// Bento segmented-tab presentation component.

class BentoSegmentedTabs extends StatelessWidget {
  const BentoSegmentedTabs({super.key, required this.tabs, required this.selectedIndex, required this.onChanged, this.trailingLabel});

  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(18.w, 0, 18.w, 10.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // The strip scrolls rather than overflows, so long or numerous labels
          // can never push the trailing action off-screen.
          Expanded(
            child: SizedBox(
              height: 44,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < tabs.length; i++) ...[
                      if (i > 0) SizedBox(width: 18.w),
                      _BentoSegmentedTab(
                        label: tabs[i],
                        isSelected: i == selectedIndex,
                        onTap: () => onChanged(i),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (trailingLabel != null) SizedBox(width: 18.w),
          if (trailingLabel != null)
            Padding(
              padding: EdgeInsets.only(bottom: 6.w),
              child: Text(
                trailingLabel!,
                style: AppTextStyles.resolve(
                      AppTextRole.footnoteComfortable,
                      display: false,
                      weight: AppTextWeight.medium,
                      height: 1.2,
                    )
                    .copyWith(
                      color: t.textQuaternary,
                    ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BentoSegmentedTab extends StatelessWidget {
  const _BentoSegmentedTab({required this.label, required this.isSelected, required this.onTap});

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.bentoTheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final visual = Container(
      padding: EdgeInsets.only(bottom: 6.w),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: isSelected ? t.textPrimary : Colors.transparent, width: 2)),
      ),
      child: Text(
        label,
        style: AppTextStyles.resolve(
              AppTextRole.footnoteComfortable,
              display: false,
              weight: isSelected ? AppTextWeight.semibold : AppTextWeight.medium,
              height: 1.2,
            )
            .copyWith(
              color: isSelected ? t.textPrimary : t.textQuaternary,
            ),
      ),
    );

    return Semantics(
      button: true,
      label: label,
      selected: isSelected,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: isCupertino
            ? ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                child: Align(alignment: Alignment.bottomCenter, child: visual),
              )
            : visual,
      ),
    );
  }
}

/// One food entry inside the span-2 "Top Foods" card (`.food-tile`).
