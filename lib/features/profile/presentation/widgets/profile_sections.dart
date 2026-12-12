import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/constants/premium_test_config.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/services/config_service.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/app_visual_style.dart';
import 'package:gutgood/core/theme/theme_provider.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:gutgood/core/utils/bottom_sheet_helper.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/network_helper.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/profile_header.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/features/auth/data/services/usage_service.dart';
import 'package:gutgood/features/auth/presentation/pages/paywall_screen.dart';
import 'package:gutgood/features/auth/presentation/providers/auth_provider.dart';
import 'package:gutgood/features/auth/presentation/providers/purchase_provider.dart';
import 'package:gutgood/features/auth/presentation/widgets/auth_bottom_sheets.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_usecase.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/profile/data/services/debug_mock_data_service.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/providers/usage_notifier.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:gutgood/infrastructure/platform/app_service.dart';
import 'package:gutgood/infrastructure/platform/app_version_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ProfileHeaderSection extends StatelessWidget {
  const ProfileHeaderSection({super.key, required this.onImageTap, required this.onEditTap});

  final Function(ProfileNotifier) onImageTap;
  final Function(ProfileNotifier) onEditTap;

  @override
  Widget build(BuildContext context) {
    final authNotifier = context.watch<GutAuthNotifier>();
    final profileNotifier = context.read<ProfileNotifier>();

    return Selector<ProfileNotifier, (UserProfile?, int, int, bool)>(
      selector: (_, n) => (n.profile, n.avgFoodScore, n.gutScore, n.hasGutScore),
      builder: (context, data, _) {
        final p = data.$1;
        final avgFoodScore = data.$2;
        final gutScore = data.$3;

        return ProfileHeader(
          name: p?.displayName ?? (authNotifier.isAnonymous ? AppStrings.guestUser : authNotifier.user?.displayName ?? ''),
          email: p?.email ?? (authNotifier.isAnonymous ? AppStrings.signInToSyncData : authNotifier.user?.email ?? ''),
          isPremium: p?.isPremium ?? false,
          photoUrl: p?.photoUrl,
          streak: profileNotifier.streak,
          longestStreak: profileNotifier.longestStreak,
          lastActivityDate: profileNotifier.lastActivityDate,
          gutScore: gutScore,
          hasGutScore: data.$4,
          avgFoodScore: avgFoodScore,
          onGutScoreTap: () {
            final insight = context.read<InsightsNotifier>().latestInsight ?? AIInsight(gutScore: gutScore, hasGutScore: data.$4, updatedAt: DateTime.now());
            unawaited(context.push(AppRoutes.scoreBreakdown, extra: insight));
          },
          onImageTap: () {
            SemanticsService.sendAnnouncement(View.of(context), AppStrings.uploadingProfilePicture, TextDirection.ltr);
            onImageTap(profileNotifier);
          },
        );
      },
    );
  }
}

class StreakAndUsageSection extends StatelessWidget {
  const StreakAndUsageSection({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Selector<ProfileNotifier, bool>(
        selector: (_, n) => n.profile?.isPremium ?? false,
        builder: (context, isPremium, _) {
          if (isPremium) return const SizedBox.shrink();
          return const AIUsageCard();
        },
      ),
    ],
  );
}

class PersonalizationSection extends StatelessWidget {
  const PersonalizationSection({super.key});

  @override
  Widget build(BuildContext context) => Selector<ProfileNotifier, (List<String>, List<String>, List<String>)>(
    selector: (_, n) => (n.profile?.goals ?? [], n.profile?.sensitivities ?? [], n.profile?.lifestyle ?? []),
    builder: (context, data, _) {
      final goals = data.$1;
      final sensitivities = data.$2;
      final lifestyle = data.$3;

      return GutSection(
        title: AppStrings.sectionPersonalization,
        showCard: true,
        children: [
          AppTile(
            icon: AppIcons.target,
            title: AppStrings.goals,
            subtitle: '${goals.length} ${AppStrings.activeCount}',
            onTap: () => unawaited(context.push(AppRoutes.goals, extra: goals)),
          ),
          AppTile(
            icon: AppIcons.alertTriangle,
            title: AppStrings.foodSensitivities,
            subtitle: '${sensitivities.length} ${AppStrings.flaggedCount}',
            onTap: () => unawaited(context.push(AppRoutes.sensitivities, extra: sensitivities)),
          ),
          AppTile(
            icon: AppIcons.smile,
            title: AppStrings.lifestyleFactors,
            subtitle: '${lifestyle.length} ${AppStrings.selectedCount}',
            onTap: () => unawaited(context.push(AppRoutes.lifestyle, extra: lifestyle)),
            showBottomBorder: false,
          ),
        ],
      );
    },
  );
}

class AppSettingsSection extends StatelessWidget {
  const AppSettingsSection({super.key, required this.onAppearanceTap});
  final Function(ThemeNotifier) onAppearanceTap;

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.read<ThemeNotifier>();
    return GutSection(
      title: AppStrings.app,
      showCard: true,
      children: [
        AppTile(icon: AppIcons.bookmark, title: AppStrings.savedFoods, onTap: () => unawaited(context.push(AppRoutes.savedFoods))),
        AppTile(icon: AppIcons.bell, title: AppStrings.notificationPreferences, onTap: () => unawaited(context.push(AppRoutes.notifications))),

        Selector<ThemeNotifier, ThemeMode>(
          selector: (_, n) => n.themeMode,
          builder: (context, mode, _) => AppTile(
            icon: AppIcons.moon,
            title: AppStrings.appearance,
            trailing: Text(
              mode == ThemeMode.system
                  ? AppStrings.system
                  : mode == ThemeMode.dark
                  ? AppStrings.dark
                  : AppStrings.light,
              style: context.caption.copyWith(color: context.appColorScheme.textMuted, fontWeight: AppTextWeight.medium.fontWeight),
            ),
            onTap: () => onAppearanceTap(themeNotifier),
            showBottomBorder: false,
          ),
        ),
      ],
    );
  }
}

class BodyRhythmSection extends StatelessWidget {
  const BodyRhythmSection({super.key});

  @override
  Widget build(BuildContext context) {
    final profileNotifier = context.read<ProfileNotifier>();

    return Selector<ProfileNotifier, (bool, String?)>(
      selector: (_, n) => (n.profile?.cycleSyncEnabled ?? false, n.profile?.cyclePhase),
      builder: (context, data, _) {
        final enabled = data.$1;
        final phase = data.$2;

        return GutSection(
          title: AppStrings.bodyRhythm,
          showCard: true,
          children: [
            AppSwitchTile(
              icon: AppIcons.flower,
              title: AppStrings.cycleSync,
              desc: AppStrings.cycleSyncSubtitle,
              value: enabled,
              onChanged: (val) => unawaited(profileNotifier.updateCycleSync(val)),
              showBottomBorder: enabled,
            ),
            if (enabled)
              AppTile(
                icon: AppIcons.calendar,
                title: AppStrings.cyclePhase,
                subtitle: phase?.trim().isNotEmpty == true ? phase! : AppStrings.phaseMenstrual,
                onTap: () => unawaited(context.push(AppRoutes.cyclePhase, extra: phase?.trim().isNotEmpty == true ? phase! : AppStrings.phaseMenstrual)),
                showBottomBorder: false,
              ),
          ],
        );
      },
    );
  }
}

class AccountSection extends StatelessWidget {
  const AccountSection({super.key, required this.onEditTap, required this.onLogoutTap, required this.onDeleteTap});
  final Function(ProfileNotifier) onEditTap;
  final Function(GutAuthNotifier) onLogoutTap;
  final Function(GutAuthNotifier) onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final authNotifier = context.watch<GutAuthNotifier>();
    final profileNotifier = context.read<ProfileNotifier>();
    final purchaseProvider = context.read<PurchaseProvider>();

    return Selector<ProfileNotifier, bool>(
      selector: (_, n) => n.profile?.isPremium ?? false,
      builder: (context, isPremium, _) {
        final isAnon = authNotifier.isAnonymous;

        return GutSection(
          title: AppStrings.account,
          showCard: true,
          children: [
            if (isAnon)
              AppTile(
                icon: AppIcons.userPlus,
                title: AppStrings.signInToSync,
                onTap: () => unawaited(showAuthBottomSheet(context, onSuccess: profileNotifier.refresh)),
              ),
            AppTile(icon: AppIcons.user, title: AppStrings.editProfile, onTap: () => onEditTap(profileNotifier)),
            AppTile(
              icon: AppIcons.creditCard,
              title: AppStrings.premiumPlanName,
              subtitle: isPremium ? AppStrings.activeStatus : AppStrings.freeTrial,
              onTap: () {
                if (!isPremium) {
                  unawaited(showPaywallScreen(context, onProceedWithLimited: () {}));
                }
              },
            ),
            AppTile(icon: AppIcons.refreshCw, title: AppStrings.restorePurchases, onTap: () => _handleRestorePurchases(context, purchaseProvider)),
            AppTile(icon: AppIcons.logOut, title: AppStrings.logout, iconColor: context.appColorScheme.error, onTap: () => onLogoutTap(authNotifier)),
            AppTile(
              icon: AppIcons.trash2,
              title: AppStrings.deleteAccountLabel,
              iconColor: context.appColorScheme.error,
              trailing: const CautionBadge(),
              onTap: () => onDeleteTap(authNotifier),
              showBottomBorder: false,
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleRestorePurchases(BuildContext context, PurchaseProvider purchaseProvider) async {
    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
    final success = await purchaseProvider.restorePurchases();
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(success ? AppStrings.restoreSuccess : AppStrings.restoreFailed), backgroundColor: success ? context.appColorScheme.success : context.appColorScheme.error));
    }
  }
}

class SupportSection extends StatelessWidget {
  const SupportSection({super.key});

  @override
  Widget build(BuildContext context) => GutSection(
    title: AppStrings.helpAndSupport,
    showCard: true,
    children: [
      AppTile(icon: AppIcons.share, title: AppStrings.shareWithFriends, onTap: () => sl<AppService>().shareWithFriends(context)),
      AppTile(
        icon: AppIcons.messageSquare,
        title: AppStrings.contactUs,
        onTap: () => unawaited(sl<AppService>().sendingMails(mailContent: AppStrings.labelFeedbackSubject, isFromReview: false)),
      ),
      AppTile(icon: AppIcons.star, title: AppStrings.rateApp, onTap: () => unawaited(sl<AppService>().requestReview())),
      AppTile(icon: AppIcons.helpCircle, title: AppStrings.aboutUs, onTap: () => unawaited(sl<AppService>().urlLauncher(context, sl<ConfigService>().aboutUsUrl))),
      AppTile(icon: AppIcons.clipboardList, title: AppStrings.termsAndConditions, onTap: () => unawaited(sl<AppService>().urlLauncher(context, sl<ConfigService>().termsConditionUrl))),
      AppTile(icon: AppIcons.shieldCheck, title: AppStrings.privacy, onTap: () => unawaited(sl<AppService>().urlLauncher(context, sl<ConfigService>().privacyPolicyUrl))),
      AppTile(icon: AppIcons.shield, title: AppStrings.medicalDisclaimer, onTap: () => unawaited(BottomSheetHelper.showMedicalDisclaimer(context)), showBottomBorder: false),
    ],
  );
}

class DebugToolsSection extends StatelessWidget {
  const DebugToolsSection({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode && !PremiumTestConfig.isEnabled) {
      return const SizedBox.shrink();
    }

    final profileNotifier = context.read<ProfileNotifier>();
    final purchaseProvider = context.read<PurchaseProvider>();

    return Selector<ProfileNotifier, bool>(
      selector: (_, n) => n.profile?.isPremium ?? false,
      builder: (context, isPremium, _) => GutSection(
        title: AppStrings.sectionDebugTools,
        showCard: true,
        children: [
          if (PremiumTestConfig.isEnabled) ...[
            // TODO(release): Remove switch and clear test-granted Firestore Premium flags.
            AppSwitchTile(
              icon: AppIcons.shieldCheck,
              title: AppStrings.premiumStatusDebug,
              desc: AppStrings.premiumStatusDebug,
              value: isPremium,
              onChanged: (val) async {
                await purchaseProvider.setPremiumForDebug(val);
                await sl<UsageService>().setPremiumForTesting(val);
                unawaited(profileNotifier.refresh());
              },
            ),
          ],
          // TODO(release): Uncomment kDebugMode.
          // if (kDebugMode)
          FutureBuilder<void>(
            future: loadImageSourcePreference(),
            builder: (context, _) => ValueListenableBuilder<bool>(
              valueListenable: usePexelsFoodImages,
              builder: (context, usePexels, _) =>
                  AppSwitchTile(icon: AppIcons.image, title: AppStrings.pexelsImagesDebug, desc: AppStrings.pexelsImagesDebugDescription, value: usePexels, onChanged: setUsePexelsFoodImages),
            ),
          ),
          if (kDebugMode)
            FutureBuilder<void>(
              future: loadImageSourcePreference(),
              builder: (context, _) => ValueListenableBuilder<bool>(
                valueListenable: useTheMealDbIngredientImages,
                builder: (context, useMealDb, _) => AppSwitchTile(
                  icon: AppIcons.leaf,
                  title: 'TheMealDB Ingredient Images',
                  desc: 'Load transparent PNG ingredient thumbnails from TheMealDB',
                  value: useMealDb,
                  onChanged: setUseTheMealDbIngredientImages,
                ),
              ),
            ),
          if (kDebugMode)
            AppTile(
              icon: AppIcons.bell,
              title: AppStrings.testPushNotification,
              onTap: () async {
                await sl<NotificationService>().testNotification();
              },
            ),

          if (kDebugMode)
            AppTile(
              icon: AppIcons.copy,
              title: AppStrings.copyFcmToken,
              subtitle: AppStrings.copyFcmTokenSubtitle,
              onTap: () async {
                try {
                  final token = await sl<NotificationService>().getFcmToken();
                  if (token != null && token.isNotEmpty) {
                    await Clipboard.setData(ClipboardData(text: token));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.fcmTokenCopied)));
                    }
                  }
                } catch (error, stackTrace) {
                  AppLogger.warning('Could not retrieve FCM token', error: error, stackTrace: stackTrace);
                }
              },
            ),
          if (kDebugMode) const _RefreshInsightsDebugTile(),
          if (kDebugMode) const _GenerateMockDataTile(),
          if (kDebugMode) const _DebugTextScaleTile(),
        ],
      ),
    );
  }
}

class _RefreshInsightsDebugTile extends StatefulWidget {
  const _RefreshInsightsDebugTile();

  @override
  State<_RefreshInsightsDebugTile> createState() => _RefreshInsightsDebugTileState();
}

class _RefreshInsightsDebugTileState extends State<_RefreshInsightsDebugTile> {
  bool _isRefreshing = false;

  Future<void> _refresh() async {
    if (_isRefreshing) return;
    if (!NetworkHelper.checkInternetOrShowSnackBar(context)) return;
    setState(() => _isRefreshing = true);
    try {
      final useCase = sl<GenerateInsightUseCase>();
      await useCase.execute(force: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.insightsRefreshed)));
      }
    } catch (error, stackTrace) {
      AppLogger.error('Could not refresh Insights', error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorRefreshInsights)));
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppTile(
    icon: AppIcons.refreshIcon,
    title: 'Refresh Insights now',
    subtitle: _isRefreshing ? 'Refreshing Insights…' : 'Rebuild the baseline from current journal data',
    trailing: _isRefreshing
        ? SizedBox(
            width: 18.w,
            height: 18.w,
            child: CircularProgressIndicator(strokeWidth: 2.w),
          )
        : Icon(AppIcons.chevronRight, size: 16.w, color: context.appColorScheme.textMuted),
    onTap: _refresh,
  );
}

class _GenerateMockDataTile extends StatefulWidget {
  const _GenerateMockDataTile();

  @override
  State<_GenerateMockDataTile> createState() => _GenerateMockDataTileState();
}

class _GenerateMockDataTileState extends State<_GenerateMockDataTile> {
  bool _isGenerating = false;

  Future<void> _generate() async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      await sl<DebugMockDataService>().generateThirtyDaysData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.mockDataGenerated)));
      }
    } catch (error, stackTrace) {
      AppLogger.error('Debug mock data generation failed', error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.mockDataGenerationFailed)));
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppTile(
    icon: AppIcons.dataArray,
    title: AppStrings.generateMockData,
    subtitle: _isGenerating ? AppStrings.mockDataGenerating : AppStrings.generateMockDataSubtitle,
    trailing: _isGenerating
        ? SizedBox(
            width: 18.w,
            height: 18.w,
            child: CircularProgressIndicator(strokeWidth: 2.w),
          )
        : Icon(AppIcons.chevronRight, size: 16.w, color: context.appColorScheme.textMuted),
    onTap: _generate,
  );
}

class _DebugTextScaleTile extends StatelessWidget {
  const _DebugTextScaleTile();

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();
    final currentScale = themeNotifier.customTextScaleFactor;
    final subtitleText = currentScale == null ? 'System Default (Clamped 0.85x–1.25x)' : '${(currentScale * 100).toStringAsFixed(0)}% Scale (${currentScale}x)';

    return AppTile(
      icon: AppIcons.textFields,
      title: 'Debug Font / Text Scale',
      subtitle: subtitleText,
      trailing: Icon(AppIcons.chevronRight, size: 16.w, color: context.appColorScheme.textMuted),
      onTap: () => _showScalePickerSheet(context, themeNotifier, currentScale),
      showBottomBorder: false,
    );
  }

  void _showScalePickerSheet(BuildContext context, ThemeNotifier themeNotifier, double? currentScale) {
    final scheme = context.appColorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.w))),
      builder: (sheetContext) {
        final options = <({String label, double? value})>[
          (label: 'System Default (Auto Clamped)', value: null),
          (label: '85% (0.85x - Compact)', value: 0.85),
          (label: '90% (0.90x - Small)', value: 0.90),
          (label: '95% (0.95x - Comfortable)', value: 0.95),
          (label: '100% (1.00x - Standard)', value: 1.00),
          (label: '110% (1.10x - Medium)', value: 1.10),
          (label: '120% (1.20x - Large)', value: 1.20),
          (label: '125% (1.25x - Extra Large)', value: 1.25),
          (label: '135% (1.35x - Maximum)', value: 1.35),
        ];

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DEBUG: TEST TEXT SCALE',
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold, letterSpacing: 1.2).copyWith(color: scheme.textMuted),
                ),
                Gap.h4,
                Text(
                  'Select a font scale to test UI fit on your device',
                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.regular).copyWith(color: scheme.textSecondary),
                ),
                Gap.h16,
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: options.length,
                    separatorBuilder: (_, _) => Divider(height: 1.w, color: scheme.borderSubtle),
                    itemBuilder: (ctx, index) {
                      final opt = options[index];
                      final isSelected = currentScale == opt.value;
                      return ListTile(
                        dense: true,
                        title: Text(
                          opt.label,
                          style: AppTextStyles.resolve(
                            AppTextRole.body,
                            weight: isSelected ? AppTextWeight.bold : AppTextWeight.regular,
                          ).copyWith(color: isSelected ? scheme.success : scheme.textPrimary),
                        ),
                        trailing: isSelected ? Icon(AppIcons.checkCircleRounded, color: scheme.success, size: 20.w) : null,
                        onTap: () {
                          themeNotifier.setTextScaleFactor(opt.value);
                          Navigator.of(sheetContext).pop();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class AppVersionInfo extends StatelessWidget {
  const AppVersionInfo({super.key});

  @override
  Widget build(BuildContext context) => GutSection(
    showCard: true,
    topPadding: AppSizes.p20,
    children: [
      Padding(
        padding: EdgeInsets.symmetric(vertical: AppSizes.p18),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.r12),
              child: Image.asset(AppAssets.appIcon, width: AppSizes.icon44, height: AppSizes.icon44),
            ),
            Gap.w16,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(AppStrings.appName, style: AppTextStyles.bodyBold),
                  Text('v${sl<AppVersionService>().appVersion} (${sl<AppVersionService>().buildVersion})', style: context.captionBold.copyWith(color: context.appColorScheme.textMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class AIUsageCard extends StatelessWidget {
  const AIUsageCard({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final textColor = scheme.textPrimary;
    final borderColor = scheme.borderSubtle;

    final usageNotifier = context.watch<UsageNotifier>();
    final usage = usageNotifier.usage;
    final maxChats = usageNotifier.maxChats;
    final maxScans = usageNotifier.maxScans;
    final isAnon = context.select<GutAuthNotifier, bool>((n) => n.isAnonymous);

    final chatCount = usage?.chatCount ?? 0;
    final scanCount = usage?.scanCount ?? 0;
    final isCupertino = AppVisualStyle.useCupertinoLook;
    final upgradePill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(color: textColor, borderRadius: BorderRadius.circular(100)),
      child: Text(AppStrings.upgrade, style: context.captionBold.copyWith(color: scheme.cardBackground)),
    );

    return Container(
      margin: EdgeInsets.only(top: AppSizes.p16),
      padding: EdgeInsets.all(AppSizes.p20),
      decoration: BoxDecoration(
        color: scheme.elevatedSurface,
        borderRadius: BorderRadius.circular(AppSizes.r28),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.limits, style: context.captionBold.copyWith(color: textColor.withAlpha(153))),
                    Text(isAnon ? AppStrings.guestAccount : AppStrings.freePlan, style: context.bodyBold.copyWith(color: textColor), softWrap: true),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: AppStrings.upgrade,
                onTap: () => unawaited(showPaywallScreen(context, onProceedWithLimited: () {})),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => unawaited(showPaywallScreen(context, onProceedWithLimited: () {})),
                  child: isCupertino ? SizedBox(height: 44, child: Center(child: upgradePill)) : upgradePill,
                ),
              ),
            ],
          ),
          Gap.h24,
          UsageRow(label: AppStrings.aiChats, current: chatCount, total: maxChats, color: textColor),
          Gap.h16,
          UsageRow(label: AppStrings.productScans, current: scanCount, total: maxScans, color: textColor),
        ],
      ),
    );
  }
}

class UsageRow extends StatelessWidget {
  const UsageRow({super.key, required this.label, required this.current, required this.total, required this.color});
  final String label;
  final int current;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final progress = (current / total).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(label, softWrap: true, style: context.caption.copyWith(color: context.appColorScheme.textSecondary)),
            ),
            Text('$current / $total', style: context.captionBold.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
          ],
        ),
        Gap.h6,
        ClipRRect(
          borderRadius: BorderRadius.circular(100),
          child: LinearProgressIndicator(value: progress, backgroundColor: context.appColorScheme.borderSubtle, valueColor: AlwaysStoppedAnimation<Color>(color), minHeight: 5),
        ),
      ],
    );
  }
}

class AppearanceOption extends StatelessWidget {
  const AppearanceOption({super.key, required this.icon, required this.title, required this.isSelected, required this.onTap});
  final IconData icon;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${AppStrings.semanticsAppearancePrefix}$title${AppStrings.semanticsAppearanceSuffix}',
    button: true,
    selected: isSelected,
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AccessibilityMotion.duration(context, const Duration(milliseconds: 200)),
        margin: EdgeInsets.only(bottom: AppSizes.p12),
        padding: EdgeInsets.all(AppSizes.p16),
        decoration: BoxDecoration(
          color: isSelected ? context.appColorScheme.textPrimary : context.appColorScheme.elevatedSurface,
          borderRadius: BorderRadius.circular(AppSizes.r16),
          border: Border.all(color: isSelected ? context.appColorScheme.textPrimary : context.appColorScheme.border, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(AppSizes.p8),
              decoration: BoxDecoration(color: isSelected ? context.appColorScheme.cardBackground.withAlpha(38) : context.appColorScheme.cardBackground, shape: BoxShape.circle),
              child: Icon(icon, color: isSelected ? context.appColorScheme.cardBackground : context.appColorScheme.textPrimary, size: AppSizes.icon20),
            ),
            Gap.w16,
            Text(title, style: context.labelBold.copyWith(color: isSelected ? context.appColorScheme.cardBackground : context.appColorScheme.textPrimary)),
            const Spacer(),
            if (isSelected) Icon(AppIcons.checkCircle2, color: context.appColorScheme.cardBackground, size: AppSizes.icon20),
          ],
        ),
      ),
    ),
  );
}
