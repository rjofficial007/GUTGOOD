part of 'chat_screen.dart';

/// Chat app-bar presentation component.

class _ChatAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ChatAppBar();

  @override
  Widget build(BuildContext context) => Selector<ProfileNotifier, int?>(
    selector: (_, profileNotifier) => profileNotifier.profile?.streak,
    builder: (context, data, _) {
      final isCupertino = AppVisualStyle.useCupertinoLook;

      return GutAppBar(
        title: AppStrings.gutgood,
        streak: data,
        actions: [
          Padding(
            padding: EdgeInsets.only(right: AppSizes.p16),
            child: Semantics(
              button: true,
              label: AppStrings.viewPremiumBenefits,
              onTap: () => showPaywallScreen(context, onProceedWithLimited: () {}),
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showPaywallScreen(context, onProceedWithLimited: () {}),
                child: Tooltip(
                  message: AppStrings.viewPremiumBenefits,
                  child: isCupertino ? const SizedBox(height: 44, child: Center(child: PremiumBadge())) : const PremiumBadge(),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

// =============================================================================
// MESSAGE LIST
// =============================================================================
