import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

/// Informational dialogs share one iOS-inspired surface on every platform,
/// while the Android branch retains Flutter's Material dialog route behavior.
class DialogHelper {
  const DialogHelper._();

  static Future<void> showInfoDialog({
    required BuildContext context,
    required String title,
    required String message,
    String actionLabel = 'Got it',
  }) {
    Widget buildDialog(BuildContext dialogContext) => cupertino.CupertinoAlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        cupertino.CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(actionLabel),
        ),
      ],
    );

    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return cupertino.showCupertinoDialog<void>(
        context: context,
        builder: buildDialog,
      );
    }

    return showDialog<void>(context: context, builder: buildDialog);
  }
}
