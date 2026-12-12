import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/utils/haptic_helper.dart';
import 'package:gutgood/infrastructure/platform/internet_connection_checker.dart';
import 'package:material_ui/material_ui.dart';

/// Helper utility for UI network connectivity checks.
class NetworkHelper {
  const NetworkHelper._();

  /// Returns `true` if internet is available.
  ///
  /// If offline, triggers haptic feedback, displays a floating SnackBar
  /// with [AppStrings.noInternetConnection], and returns `false`.
  static bool checkInternetOrShowSnackBar(BuildContext context, {String? customMessage}) {
    final isOnline = sl<InternetConnectionChecker>().isInternetAvailable.value;
    if (!isOnline) {
      HapticHelper.light();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(customMessage ?? AppStrings.noInternetConnection), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 3)));
      return false;
    }
    return true;
  }
}
