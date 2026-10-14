part of 'insights_feed.dart';

class _EmptyPatternsState extends StatelessWidget {
  const _EmptyPatternsState();

  @override
  Widget build(BuildContext context) => const GuidedEmptyState(
    headline: 'Your meals.\nYour reactions.\nYour patterns.',
    description: 'Keep logging your food scans and symptoms to discover recurring body patterns and tailored triggers.',
    footerTitle: 'Patterns get smarter over time',
    footerDescription:
        'The more you log, the more personalized your insights become. Keep tracking to unlock deeper insights!',
    fillAvailableHeight: true,
  );
}
