import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/insight_theme.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:shimmer/shimmer.dart';

/// Loading state shared by menu and label detail screens while the saved scan
/// record is being hydrated from History.
class ScanDetailLoadingSkeleton extends StatelessWidget {
  const ScanDetailLoadingSkeleton({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = context.insightTheme;

    return Scaffold(
      backgroundColor: theme.scaffold,
      body: CustomScrollView(
        physics: const NeverScrollableScrollPhysics(),
        slivers: [
          GutSliverAppBar(
            title: title,
            centerTitle: true,
            showBrandingIcon: false,
            backgroundColor: theme.scaffold,
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 4.w, 16.w, 28.w),
            sliver: SliverToBoxAdapter(
              child: Shimmer.fromColors(
                baseColor: AppPalette.shimmerBase(context),
                highlightColor: AppPalette.shimmerHighlight(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _block(
                      color: theme.cardSubtle,
                      height: 190.w,
                      radius: 20.w,
                    ),
                    SizedBox(height: 20.w),
                    _block(color: theme.cardSubtle, width: 220.w, height: 24.w),
                    SizedBox(height: 12.w),
                    _block(color: theme.cardSubtle, width: 170.w, height: 14.w),
                    SizedBox(height: 22.w),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(AppSizes.p16),
                      decoration: BoxDecoration(
                        color: theme.cardSubtle,
                        borderRadius: BorderRadius.circular(20.w),
                        border: Border.all(color: theme.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _block(
                            color: theme.card,
                            width: 155.w,
                            height: 16.w,
                          ),
                          SizedBox(height: 18.w),
                          _block(color: theme.card, height: 14.w),
                          SizedBox(height: 10.w),
                          _block(color: theme.card, height: 14.w),
                          SizedBox(height: 10.w),
                          _block(color: theme.card, width: 245.w, height: 14.w),
                        ],
                      ),
                    ),
                    SizedBox(height: 16.w),
                    Container(
                      width: double.infinity,
                      height: 82.w,
                      decoration: BoxDecoration(
                        color: theme.cardSubtle,
                        borderRadius: BorderRadius.circular(18.w),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _block({
    required Color color,
    double? width,
    required double height,
    double? radius,
  }) =>
      Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius ?? 8.w),
        ),
      );
}
