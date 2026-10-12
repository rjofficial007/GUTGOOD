part of 'insights_feed.dart';

/// Reusable centered empty state and learning banner for Insights tabs that
/// do not yet have enough evidence to render a trustworthy chart or pattern card.
class _InsightsEmptyState extends StatelessWidget {
  const _InsightsEmptyState({required this.headline, required this.description, required this.banner});

  final String headline;
  final String description;
  final Widget banner;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isDark ? Colors.white : Colors.black;

    final centeredCopy = Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 335.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                headline,
                style: AppTextStyles.resolve(
                      AppTextRole.metric30,
                      display: true,
                      weight: AppTextWeight.bold,
                      height: 1.12,
                      letterSpacing: 0,
                    )
                    .copyWith(
                      color: foreground,
                    ),
                textAlign: TextAlign.center,
              ),
              Gap.h12,
              Text(
                description,
                style: AppTextStyles.resolve(
                      AppTextRole.footnote,
                      display: false,
                      weight: AppTextWeight.regular,
                      height: 1.4,
                    )
                    .copyWith(
                      color: foreground,
                    ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: centeredCopy),
        Gap.h20,
        banner,
      ],
    );
  }
}

class _EmptyPatternsState extends StatelessWidget {
  const _EmptyPatternsState();

  @override
  Widget build(BuildContext context) => const _InsightsEmptyState(
    headline: 'Your meals.\nYour reactions.\nYour patterns.',
    description: 'Keep logging your food scans and symptoms to discover recurring body patterns and tailored triggers.',
    banner: _PatternsSmarterBannerCard(),
  );
}
