part of 'chat_screen.dart';

/// Chat suggestion presentation component.

class _SuggestionChipsSection extends StatelessWidget {
  const _SuggestionChipsSection({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => Selector<ChatHistoryNotifier, int>(
    selector: (_, n) => n.messages.length,
    builder: (context, count, _) {
      final isCupertino = AppVisualStyle.useCupertinoLook;
      final suggestions = [
        AppStrings.suggestRateMeal,
        AppStrings.suggestBetterSwap,
        AppStrings.suggestBloatCheck,
        AppStrings.suggestIsThisHealthy,
        AppStrings.suggestMealPlan,
        AppStrings.suggestExplainIngredients,
        AppStrings.menuPhotoPrompt,
      ];

      final baseHeight = isCupertino ? 44.0 : 38.0;
      final textScale =
          (MediaQuery.textScalerOf(context).scale(16) / 16)
              .clamp(1.0, double.infinity)
              .toDouble();

      return Container(
        // Grow the horizontal suggestion row with Dynamic Type so chip labels
        // retain a comfortable minimum target without clipping vertically.
        height: baseHeight * textScale,
        margin: EdgeInsets.only(bottom: AppSizes.p12),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: AppSizes.p16),
          itemCount: suggestions.length,
          itemBuilder: (context, i) => ChatSuggestionChip(
            label: suggestions[i],
            onTap: () {
              HapticHelper.light();

              controller.text = suggestions[i];

              controller.selection = TextSelection.fromPosition(TextPosition(offset: controller.text.length));
            },
          ),
        ),
      );
    },
  );
}

// =============================================================================
// APP BAR
// =============================================================================

