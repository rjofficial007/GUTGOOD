part of 'chat_screen.dart';

/// Chat suggestion presentation component.

class _SuggestionChipsSection extends StatelessWidget {
  const _SuggestionChipsSection({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final isCycleSyncEnabled = context.watch<ProfileNotifier>().profile?.cycleSyncEnabled == true ||
        context.watch<ChatHistoryNotifier>().cycleSyncEnabled;

    final suggestions = [
      AppStrings.suggestWhyBloated,
      AppStrings.suggestGoodForGut,
      AppStrings.suggestWhatToEatNext,
      AppStrings.suggestGoodForSkin,
      if (isCycleSyncEnabled) AppStrings.suggestWhatToEatOnPeriod,
    ];

    return Container(
      margin: EdgeInsets.only(bottom: AppSizes.p12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: AppSizes.p16),
        physics: const BouncingScrollPhysics(),
        clipBehavior: Clip.none,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < suggestions.length; i++) ...[
              if (i > 0) SizedBox(width: 6.w),
              ChatSuggestionChip(
                label: suggestions[i],
                onTap: () {
                  HapticHelper.light();

                  controller.text = suggestions[i];

                  controller.selection = TextSelection.fromPosition(TextPosition(offset: controller.text.length));
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// APP BAR
// =============================================================================
