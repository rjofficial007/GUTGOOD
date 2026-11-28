part of 'scan_result_widgets.dart';

/// Save action presentation component.

class SaveButton extends StatelessWidget {
  const SaveButton({super.key, required this.isSaved, required this.isLoading, required this.onTap});
  final bool isSaved;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final targetSize = isCupertino ? 44.0 : 40.w;

    return Semantics(
      button: true,
      enabled: !isLoading,
      selected: isSaved,
      label: isSaved ? AppStrings.removeSavedFood : AppStrings.saveFood,
      onTap: isLoading ? null : onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isLoading ? null : onTap,
        child: Container(
          margin: EdgeInsets.only(right: 10.w),
          width: targetSize,
          height: targetSize,
          alignment: Alignment.center,
          child: SizedBox(
            width: 40.w,
            height: 40.w,
            child: isLoading
                ? const Center(
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppPalette.black)),
                  )
                : Icon(isSaved ? AppIcons.favorite : AppIcons.favoriteBorder, color: isSaved ? AppPalette.red : AppPalette.black, size: 20),
          ),
        ),
      ),
    );
  }
}
