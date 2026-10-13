import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/infrastructure/platform/internet_connection_checker.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: sl<InternetConnectionChecker>().isInternetAvailable,
    builder: (context, isAvailable, child) {
      if (isAvailable) return const SizedBox.shrink();

      return Material(
        color: AppPalette.transparent,
        child: Container(
          width: double.infinity,
          color: context.appColorScheme.error,
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + AppSizes.p4,
            bottom: AppSizes.p4,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.wifi_off_rounded,
                color: AppPalette.white,
                size: AppSizes.icon14,
              ),
              Gap.w8,
              Expanded(
                child: Text(
                  AppStrings.noInternetConnection,
                  textAlign: TextAlign.center,
                  softWrap: true,
                  style: AppTextStyles.captionBold.copyWith(
                    color: AppPalette.white,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
