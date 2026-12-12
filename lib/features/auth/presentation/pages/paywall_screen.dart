import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/services/config_service.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/haptic_helper.dart';
import 'package:gutgood/core/utils/network_helper.dart';
import 'package:gutgood/features/auth/presentation/providers/purchase_provider.dart';
import 'package:gutgood/infrastructure/platform/app_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Entry point to display the premium paywall screen from anywhere.
Future<void> showPaywallScreen(BuildContext context, {required VoidCallback onProceedWithLimited, VoidCallback? onClose, VoidCallback? onPurchaseSuccess}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => GutPaywallScreen(onProceedWithLimited: onProceedWithLimited, onClose: onClose, onPurchaseSuccess: onPurchaseSuccess),
      ),
    );

class GutPaywallScreen extends StatefulWidget {
  const GutPaywallScreen({super.key, required this.onProceedWithLimited, this.onClose, this.onPurchaseSuccess});

  final VoidCallback onProceedWithLimited;
  final VoidCallback? onClose;
  final VoidCallback? onPurchaseSuccess;

  @override
  State<GutPaywallScreen> createState() => _GutPaywallScreenState();
}

class _GutPaywallScreenState extends State<GutPaywallScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final purchaseProvider = context.read<PurchaseProvider>();
      if (purchaseProvider.packages.isEmpty && !purchaseProvider.isLoading) {
        purchaseProvider.fetchOfferings();
      }
    });
  }

  Future<void> _handlePurchase(BuildContext context, PurchaseProvider purchaseProvider, Package? package) async {
    if (package == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text(AppStrings.planUnavailable), backgroundColor: context.appColorScheme.error));
      return;
    }

    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;

    bool success;
    try {
      success = await purchaseProvider.purchasePackage(package);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text(AppStrings.purchaseFailed), backgroundColor: context.appColorScheme.error));
      }
      return;
    }

    if (!success) return;

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text(AppStrings.welcomeToPremium), backgroundColor: context.appColorScheme.success));
      if (widget.onPurchaseSuccess != null) {
        widget.onPurchaseSuccess!();
      } else {
        context.pop();
      }
    }
  }

  Future<void> _handleRestore(BuildContext context, PurchaseProvider purchaseProvider) async {
    if (purchaseProvider.isPurchasing) return;
    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;

    final restored = await purchaseProvider.restorePurchases();

    if (!context.mounted) return;

    if (restored) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text(AppStrings.restoreSuccess), backgroundColor: context.appColorScheme.success));
      if (widget.onPurchaseSuccess != null) {
        widget.onPurchaseSuccess!();
      } else {
        context.pop();
      }
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text(AppStrings.restoreFailed), backgroundColor: context.appColorScheme.error));
  }

  String _getTrialPeriodString(Package? package) {
    final intro = package?.storeProduct.introductoryPrice;
    if (intro != null && intro.price == 0) {
      final count = intro.periodNumberOfUnits;
      final unit = intro.periodUnit.toString().split('.').last.toLowerCase();
      return '$count-$unit${AppStrings.freeTrialSuffix}';
    }
    return '';
  }

  String _getPeriodString(Package? package) {
    final period = package?.storeProduct.subscriptionPeriod;
    if (period == null) return AppStrings.perMonth;
    if (period.contains('Y')) return AppStrings.perYear;
    if (period.contains('M')) return AppStrings.perMonth;
    if (period.contains('W')) return AppStrings.perWeek;
    return AppStrings.perPeriod;
  }

  @override
  Widget build(BuildContext context) {
    final purchaseProvider = context.watch<PurchaseProvider>();
    final packages = purchaseProvider.packages;
    final selectedId = purchaseProvider.selectedPackageIdentifier;

    final selectedPackage = packages.isEmpty ? null : packages.firstWhere((p) => p.identifier == selectedId, orElse: () => packages.first);

    final isLoaded = packages.isNotEmpty;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final legalTextStyle = AppTextStyles.footnote.copyWith(color: context.appColorScheme.textMuted);
    Widget footerAction(String label, VoidCallback onTap, {bool isLink = false, TextAlign textAlign = TextAlign.center}) => Semantics(
      button: !isLink,
      link: isLink,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                textAlign: textAlign,
                style: legalTextStyle.copyWith(
                  fontSize: AppTextRole.caption.fontSize,
                  fontWeight: isLink ? AppTextWeight.medium.fontWeight : AppTextWeight.semibold.fontWeight,
                  color: isLink ? context.appColorScheme.textMuted : context.appColorScheme.textSecondary,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final trialString = _getTrialPeriodString(selectedPackage);
    final hasTrial = trialString.isNotEmpty;
    final isBusy = purchaseProvider.isLoading || purchaseProvider.isPurchasing;
    final isRestoring = purchaseProvider.isPurchasing && purchaseProvider.actionType == PurchaseActionType.restore;

    Package? monthlyPackage;
    try {
      monthlyPackage = packages.firstWhere((p) => p.packageType == PackageType.monthly);
    } catch (_) {}

    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(AppSizes.p16, AppSizes.p8, AppSizes.p16, AppSizes.p16),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // TOP CONTENT SECTION
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _PaywallHeader(onClose: widget.onClose),
                          Gap.h12,
                          Text(AppStrings.paywallEyebrow, style: context.eyebrow.copyWith(fontWeight: AppTextWeight.semibold.fontWeight)),
                          Gap.h4,
                          Text(AppStrings.startHealingGut, style: context.displayMd.copyWith(fontSize: AppTextRole.titleLarge.fontSize, height: 1.15)),
                          Gap.h4,
                          Text(AppStrings.knowWhatHelps, style: context.bodySm.copyWith(color: context.appColorScheme.textMuted)),
                          Gap.h12,

                          // Features Row
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: _FeatureCard(
                                    background: context.appColorScheme.softSuccess,
                                    icon: AppIcons.leaf,
                                    iconColor: context.appColorScheme.success,
                                    title: AppStrings.featureFoodsHurtHeal,
                                    subtitle: AppStrings.featureFoodsHurtHealDesc,
                                  ),
                                ),
                                Gap.w8,
                                Expanded(
                                  child: _FeatureCard(
                                    background: context.appColorScheme.softWarning,
                                    icon: AppIcons.arrowRightLeft,
                                    iconColor: context.appColorScheme.warning,
                                    title: AppStrings.featureInstantSwaps,
                                    subtitle: AppStrings.featureInstantSwapsDesc,
                                  ),
                                ),
                                Gap.w8,
                                Expanded(
                                  child: _FeatureCard(
                                    background: context.appColorScheme.lavender,
                                    icon: AppIcons.barChart,
                                    iconColor: context.appColorScheme.lavenderDark,
                                    title: AppStrings.featurePersonalInsights,
                                    subtitle: AppStrings.featurePersonalInsightsDesc,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Gap.h12,

                          // Plan Selection
                          if (isLoaded)
                            Column(
                              children: [
                                for (int index = 0; index < packages.length; index++) ...[
                                  if (index > 0) Gap.h8,
                                  _PaywallPlanCard(
                                    package: packages[index],
                                    isSelected: packages[index].identifier == selectedId,
                                    periodString: _getPeriodString(packages[index]),
                                    monthlyPackage: monthlyPackage,
                                    onTap: () => purchaseProvider.selectPackage(packages[index].identifier),
                                  ),
                                ],
                              ],
                            )
                          else if (purchaseProvider.isLoading)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (purchaseProvider.errorMessage != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Center(
                                child: Column(
                                  children: [
                                    Icon(AppIcons.alertCircle, size: AppSizes.icon20, color: context.appColorScheme.error),
                                    Gap.h4,
                                    Text(
                                      purchaseProvider.errorMessage!,
                                      textAlign: TextAlign.center,
                                      style: context.bodySm.copyWith(color: context.appColorScheme.error),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Center(
                                child: Text(
                                  AppStrings.planUnavailable,
                                  textAlign: TextAlign.center,
                                  style: context.bodySm.copyWith(color: context.appColorScheme.textMuted),
                                ),
                              ),
                            ),
                        ],
                      ),

                      // BOTTOM CONTENT SECTION
                      Column(
                        children: [
                          Gap.h12,
                          _SubscribeButton(
                            label: isLoaded ? (hasTrial ? AppStrings.startFreeTrial : AppStrings.subscribeNow) : AppStrings.refreshPlans,
                            isLoading: isBusy && !isRestoring,
                            onTap: isBusy
                                ? null
                                : () {
                                    if (isLoaded) {
                                      _handlePurchase(context, purchaseProvider, selectedPackage);
                                    } else {
                                      purchaseProvider.retryFetchOfferings();
                                    }
                                  },
                          ),
                          Gap.h4,
                          Center(
                            child: TextButton(
                              onPressed: () {
                                if (widget.onClose != null) {
                                  widget.onProceedWithLimited();
                                } else {
                                  context.pop();
                                  widget.onProceedWithLimited();
                                }
                              },
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size(0, isCupertino ? 44 : 32)),
                              child: Text(
                                AppStrings.continueLimitedAccess,
                                style: context.bodySm.copyWith(color: context.appColorScheme.textMuted, fontWeight: AppTextWeight.semibold.fontWeight, decoration: TextDecoration.underline),
                              ),
                            ),
                          ),
                          Gap.h10,
                          const _TrustRow(),
                          Gap.h8,
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: AppSizes.p12),
                            child: Text(
                              AppStrings.autoRenewalDisclosure,
                              textAlign: TextAlign.center,
                              style: context.caption.copyWith(color: context.appColorScheme.textMuted.withAlpha(180), fontSize: AppTextRole.caption.fontSize * 0.9, height: 1.25),
                            ),
                          ),
                          Gap.h8,
                          Center(
                            child: isRestoring
                                ? Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: context.appColorScheme.textMuted)),
                                      Gap.w6,
                                      Text(AppStrings.restoringPurchases, style: context.caption.copyWith(color: context.appColorScheme.textMuted)),
                                    ],
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 68,
                                        child: footerAction(
                                          AppStrings.paywallTerms,
                                          () => unawaited(sl<AppService>().urlLauncher(context, sl<ConfigService>().termsConditionUrl)),
                                          isLink: true,
                                          textAlign: TextAlign.left,
                                        ),
                                      ),
                                      _FooterDot(color: context.appColorScheme.textDisabled),
                                      footerAction(AppStrings.paywallRestore, () => unawaited(_handleRestore(context, purchaseProvider)), textAlign: TextAlign.center),
                                      _FooterDot(color: context.appColorScheme.textDisabled),
                                      SizedBox(
                                        width: 68,
                                        child: footerAction(
                                          AppStrings.paywallPrivacy,
                                          () => unawaited(sl<AppService>().urlLauncher(context, sl<ConfigService>().privacyPolicyUrl)),
                                          isLink: true,
                                          textAlign: TextAlign.right,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FooterDot extends StatelessWidget {
  const _FooterDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: AppSizes.p8),
    child: Container(
      width: AppSizes.p4,
      height: AppSizes.p4,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );
}

// =============================================================================
// HEADER
// =============================================================================

class _PaywallHeader extends StatelessWidget {
  const _PaywallHeader({this.onClose});
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final closeTargetSize = isCupertino ? 44.0 : 30.0;

    void handleClose() {
      if (onClose != null) {
        onClose!();
      } else {
        context.pop();
      }
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(AppStrings.gutgoodTitle, style: context.headingLg),
        Semantics(
          button: true,
          label: AppStrings.close,
          onTap: handleClose,
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: closeTargetSize, minHeight: closeTargetSize),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: handleClose,
              child: Center(
                child: Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: isDark ? AppPalette.darkElevated : AppPalette.gray100, shape: BoxShape.circle),
                  child: Icon(AppIcons.x, size: AppSizes.icon16, color: context.appColorScheme.textPrimary),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// FEATURE CARDS
// =============================================================================

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.background, required this.icon, required this.iconColor, required this.title, required this.subtitle});

  final Color background;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(AppSizes.p8),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppSizes.r12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Color.alphaBlend(iconColor.withAlpha(40), background), shape: BoxShape.circle),
          child: Icon(icon, size: AppSizes.icon14, color: iconColor),
        ),
        Gap.h6,
        Text(title, softWrap: true, style: context.labelBold.copyWith(height: 1.25)),
        Gap.h2,
        Text(subtitle, softWrap: true, style: context.caption.copyWith(color: context.appColorScheme.textMuted, height: 1.3)),
      ],
    ),
  );
}

// =============================================================================
// PLAN CARD
// =============================================================================

class _PaywallPlanCard extends StatelessWidget {
  const _PaywallPlanCard({required this.package, required this.isSelected, required this.periodString, this.monthlyPackage, required this.onTap});
  final Package package;
  final bool isSelected;
  final String periodString;
  final Package? monthlyPackage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final storeProduct = package.storeProduct;
    final isAnnual = package.packageType == PackageType.annual;
    final intro = storeProduct.introductoryPrice;
    final hasFreeTrial = intro != null && intro.price == 0;

    int? savingsAmt;
    String? originalPriceText;
    String? monthlyEquivalentText;

    if (isAnnual && monthlyPackage != null) {
      final monthlyPrice = monthlyPackage!.storeProduct.price;
      final annualPrice = storeProduct.price;
      final fullAnnualPrice = monthlyPrice * 12;
      final s = ((fullAnnualPrice - annualPrice) / fullAnnualPrice * 100).round();
      if (s > 0) {
        final currency = monthlyPackage!.storeProduct.currencyCode == 'USD' ? r'$' : '';
        savingsAmt = s;
        originalPriceText = '$currency${fullAnnualPrice.toStringAsFixed(2)}/year';
        monthlyEquivalentText = AppStrings.lessThanPerMonth('$currency${(annualPrice / 12).toStringAsFixed(2)}');
      }
    }

    final semanticLabel = [
      if (isAnnual) AppStrings.yearly else AppStrings.monthly,
      storeProduct.priceString,
      periodString.trim(),
      if (hasFreeTrial) '${intro.periodNumberOfUnits} ${intro.periodUnit.name.toLowerCase()}${intro.periodNumberOfUnits == 1 ? '' : 's'} free trial',
      if (savingsAmt != null) AppStrings.savePercent(savingsAmt),
      ?monthlyEquivalentText,
      if (originalPriceText != null) 'Original price $originalPriceText',
    ].whereType<String>().where((detail) => detail.trim().isNotEmpty).join(', ');

    return Semantics(
      button: true,
      label: semanticLabel,
      selected: isSelected,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          constraints: BoxConstraints(minHeight: isCupertino ? 44 : 0),
          duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 200)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? scheme.successSubtle : scheme.cardBackground,
            borderRadius: BorderRadius.circular(AppSizes.r12),
            border: Border.all(color: isSelected ? scheme.success : scheme.border, width: isSelected ? 1.5 : 1.0),
          ),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: isSelected ? scheme.success : scheme.textMuted.withAlpha(102), width: 1.5),
                ),
                child: Center(
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: isSelected ? scheme.success : AppPalette.transparent),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(isAnnual ? AppStrings.yearly : AppStrings.monthly, style: context.bodyBold.copyWith(fontSize: AppTextRole.bodySmall.fontSize)),
                        if (isAnnual) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: scheme.successSubtle, borderRadius: BorderRadius.circular(100)),
                            child: Text(
                              AppStrings.bestValue,
                              style: context.captionBold.copyWith(fontSize: AppTextRole.caption.fontSize, color: scheme.success),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (hasFreeTrial)
                      Text(
                        '${intro.periodNumberOfUnits} ${intro.periodUnit.name.toLowerCase()}${intro.periodNumberOfUnits == 1 ? '' : 's'} free trial',
                        softWrap: true,
                        style: context.captionBold.copyWith(color: scheme.success),
                      ),
                    if (savingsAmt != null)
                      Text(AppStrings.savePercent(savingsAmt), style: context.captionBold.copyWith(color: scheme.success))
                    else if (!isAnnual)
                      Text(AppStrings.cancelAnytime, style: context.caption.copyWith(color: scheme.textMuted)),
                    if (monthlyEquivalentText != null) Text(monthlyEquivalentText, style: context.caption.copyWith(color: scheme.textMuted)),
                  ],
                ),
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(storeProduct.priceString, style: context.bodyBold.copyWith(fontSize: AppTextRole.bodySmall.fontSize)),
                  Text(periodString.trim(), style: context.caption.copyWith(color: scheme.textMuted)),
                  if (originalPriceText != null)
                    Text(
                      originalPriceText,
                      style: context.caption.copyWith(color: scheme.textMuted.withAlpha(153), decoration: TextDecoration.lineThrough),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// SUBSCRIBE BUTTON
// =============================================================================

class _SubscribeButton extends StatelessWidget {
  const _SubscribeButton({required this.label, required this.isLoading, required this.onTap});

  final String label;
  final bool isLoading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.appColorScheme;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final isEnabled = !isLoading && onTap != null;

    void activate() {
      if (!isEnabled) return;
      HapticHelper.light();
      onTap!.call();
    }

    return Semantics(
      button: true,
      label: label,
      enabled: isEnabled,
      onTap: isEnabled ? activate : null,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: isEnabled ? activate : null,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(minHeight: isCupertino ? 44 : 0),
          padding: EdgeInsets.symmetric(vertical: AppSizes.p12),
          decoration: BoxDecoration(color: colorScheme.textPrimary, borderRadius: BorderRadius.circular(AppSizes.r12)),
          alignment: Alignment.center,
          child: isLoading
              ? SizedBox(
                  width: AppSizes.icon18,
                  height: AppSizes.icon18,
                  child: CircularProgressIndicator(color: colorScheme.cardBackground, strokeWidth: 2),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: context.bodyBold.copyWith(fontSize: AppTextRole.bodySmall.fontSize, color: colorScheme.cardBackground),
                    ),
                    Gap.w8,
                    Icon(AppIcons.arrowRight, size: AppSizes.icon18, color: colorScheme.cardBackground),
                  ],
                ),
        ),
      ),
    );
  }
}

// =============================================================================
// TRUST ROW
// =============================================================================

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;

    Widget item(IconData icon, String label) => Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: AppSizes.p6, vertical: AppSizes.p8),
        decoration: BoxDecoration(color: scheme.surfaceSubtle, borderRadius: BorderRadius.circular(AppSizes.r12)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSizes.icon18, color: scheme.textMuted),
            Gap.h4,
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              softWrap: true,
              style: context.caption.copyWith(color: scheme.textMuted, height: 1.15),
            ),
          ],
        ),
      ),
    );

    return Row(
      children: [item(AppIcons.lock, AppStrings.trustSecurePayment), Gap.w6, item(AppIcons.shieldCheck, AppStrings.trustCancelAnytime), Gap.w6, item(AppIcons.heart, AppStrings.trustHealthierYou)],
    );
  }
}
