import 'dart:async';

import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/infrastructure/platform/internet_connection_checker.dart';
import 'package:material_ui/material_ui.dart';

class OfflineBanner extends StatefulWidget {
  const OfflineBanner({super.key});

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  bool _wasOffline = false;
  bool _showBackOnline = false;
  Timer? _hideRestoredTimer;

  @override
  void initState() {
    super.initState();
    sl<InternetConnectionChecker>().isInternetAvailable.addListener(_onConnectionChanged);
  }

  @override
  void dispose() {
    _hideRestoredTimer?.cancel();
    sl<InternetConnectionChecker>().isInternetAvailable.removeListener(_onConnectionChanged);
    super.dispose();
  }

  void _onConnectionChanged() {
    final isAvailable = sl<InternetConnectionChecker>().isInternetAvailable.value;
    if (!isAvailable) {
      _hideRestoredTimer?.cancel();
      if (mounted) {
        setState(() {
          _wasOffline = true;
          _showBackOnline = false;
        });
      }
    } else if (_wasOffline) {
      if (mounted) {
        setState(() {
          _wasOffline = false;
          _showBackOnline = true;
        });
      }
      _hideRestoredTimer?.cancel();
      _hideRestoredTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _showBackOnline = false;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAvailable = sl<InternetConnectionChecker>().isInternetAvailable.value;

    if (isAvailable && !_showBackOnline) {
      return const SizedBox.shrink();
    }

    final isRestored = isAvailable && _showBackOnline;
    final backgroundColor = isRestored ? context.appColorScheme.success : context.appColorScheme.error;
    final icon = isRestored ? AppIcons.wifi : AppIcons.wifiOff;
    final message = isRestored ? 'Back online — syncing data' : AppStrings.noInternetConnection;

    return Material(
      color: AppPalette.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        color: backgroundColor,
        padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top - AppSizes.p8, bottom: AppSizes.p8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppPalette.white, size: AppSizes.icon14),
            Gap.w8,

            Text(
              message,
              textAlign: TextAlign.center,
              softWrap: true,
              style: AppTextStyles.captionBold.copyWith(color: AppPalette.white, decoration: TextDecoration.none),
            ),
          ],
        ),
      ),
    );
  }
}
