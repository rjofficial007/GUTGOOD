import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter_localizations/flutter_localizations.dart' as flutter_loc;
import 'package:gutgood/app/router/app_router.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/theme_provider.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/offline_banner.dart';
import 'package:gutgood/core/widgets/verification_overlay.dart';
import 'package:gutgood/features/auth/presentation/providers/auth_provider.dart';
import 'package:gutgood/features/auth/presentation/providers/purchase_provider.dart';
import 'package:gutgood/features/chat/presentation/providers/chat_composer_notifier.dart';
import 'package:gutgood/features/chat/presentation/providers/chat_history_notifier.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/history/presentation/providers/saved_foods_provider.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/providers/usage_notifier.dart';
import 'package:gutgood/features/scanner/presentation/providers/scanner_notifier.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:gutgood/infrastructure/platform/internet_connection_checker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The application composition root.
///
/// Provider wiring lives here rather than in [main], keeping process startup
/// separate from the widget tree while preserving the existing singleton
/// lifetimes and provider order.
class GutGoodApp extends StatelessWidget {
  const GutGoodApp({super.key});

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => sl<ThemeNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<GutAuthNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<ProfileNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<UsageNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<ChatHistoryNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<ChatComposerNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<InsightsNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<ScannerNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<PurchaseProvider>()),
      ChangeNotifierProvider(create: (_) => sl<HistoryNotifier>()),
      ChangeNotifierProvider(create: (_) => sl<SavedFoodsProvider>()),
    ],
    child: const _GutGoodShell(),
  );
}

class _GutGoodShell extends StatefulWidget {
  const _GutGoodShell();

  @override
  State<_GutGoodShell> createState() => _GutGoodShellState();
}

class _GutGoodShellState extends State<_GutGoodShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Firestore handles connectivity restoration automatically.
    sl<InternetConnectionChecker>().startListening();
  }

  @override
  void dispose() {
    sl<InternetConnectionChecker>().stopListening();
    unawaited(sl<NotificationService>().dispose());
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final connectionChecker = sl<InternetConnectionChecker>();

    switch (state) {
      case AppLifecycleState.resumed:
        // Reattach polling and probe immediately after the network stack has
        // had a chance to recover from background suspension.
        connectionChecker.startListening();
        unawaited(connectionChecker.checkConnection());
        unawaited(sl<HistoryFirestoreService>().refreshGutScore());
        sl<AppStateService>().notifyChatUpdated();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        connectionChecker.pauseListening();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();

    return MaterialApp.router(
      routerConfig: AppRouter.router,
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeNotifier.themeMode,
      localizationsDelegates: const [
        // ignore: deprecated_member_use
        flutter_loc.GlobalMaterialLocalizations.delegate,
        // ignore: deprecated_member_use
        flutter_loc.GlobalCupertinoLocalizations.delegate,
        flutter_loc.GlobalWidgetsLocalizations.delegate,
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        cupertino.DefaultCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en', 'US'), Locale('en')],
      builder: (context, child) {
        Responsive.init(context);
        final mediaQueryData = MediaQuery.of(context);
        final customScale = themeNotifier.customTextScaleFactor;

        final textScaler = customScale != null ? TextScaler.linear(customScale) : mediaQueryData.textScaler.clamp(minScaleFactor: 0.85, maxScaleFactor: 1.25);

        final adjustedMediaQuery = mediaQueryData.copyWith(textScaler: textScaler);
        final materialTheme = Theme.of(context);
        final appContent = MediaQuery(
          data: adjustedMediaQuery,
          child: GestureDetector(
            // This is only a background keyboard-dismiss gesture, not an app action.
            excludeFromSemantics: true,
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            child: Stack(
              children: [
                child ?? const SizedBox.shrink(),
                const Positioned(top: 0, left: 0, right: 0, child: OfflineBanner()),
                const Positioned.fill(child: VerificationOverlay()),
              ],
            ),
          ),
        );

        final colors = context.appColorScheme;
        return cupertino.CupertinoTheme(
          data: cupertino.CupertinoThemeData(
            brightness: materialTheme.brightness,
            primaryColor: colors.success,
            primaryContrastingColor: colors.cardBackground,
            barBackgroundColor: colors.cardBackground.withValues(alpha: 0.94),
            scaffoldBackgroundColor: colors.screenBackground,
            selectionHandleColor: colors.success,
            textTheme: cupertino.CupertinoTextThemeData(
              textStyle: AppTextStyles.body.copyWith(color: colors.textPrimary),
              actionTextStyle: AppTextStyles.button.copyWith(color: colors.success),
              actionSmallTextStyle: AppTextStyles.buttonSmall.copyWith(color: colors.success),
              tabLabelTextStyle: AppTextStyles.tabLabel.copyWith(color: colors.textSecondary),
              navTitleTextStyle: AppTextStyles.title.copyWith(color: colors.textPrimary),
              navLargeTitleTextStyle: AppTextStyles.largeTitle.copyWith(color: colors.textPrimary),
              navActionTextStyle: AppTextStyles.button.copyWith(color: colors.success),
            ),
          ),
          child: appContent,
        );
      },
    );
  }
}
