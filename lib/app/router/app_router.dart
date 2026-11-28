import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/constants/storage_keys.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/router/route_codec.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/widgets/gut_button.dart';
import 'package:gutgood/features/auth/presentation/pages/email_login_screen.dart';
import 'package:gutgood/features/auth/presentation/providers/auth_provider.dart';
import 'package:gutgood/features/chat/presentation/pages/chat_screen.dart';
import 'package:gutgood/features/chat/presentation/pages/notification_archive_screen.dart';
import 'package:gutgood/features/history/presentation/pages/all_scans_screen.dart';
import 'package:gutgood/features/history/presentation/pages/meal_detail_screen.dart';
import 'package:gutgood/features/history/presentation/pages/saved_foods_screen.dart';
import 'package:gutgood/features/history/presentation/pages/scan_history_screen.dart';
import 'package:gutgood/features/home/presentation/pages/main_shell.dart';
import 'package:gutgood/features/insights/presentation/pages/highlight_detail_screen.dart';
import 'package:gutgood/features/insights/presentation/pages/insight_details_screen.dart';
import 'package:gutgood/features/insights/presentation/pages/insights_screen.dart';
import 'package:gutgood/features/insights/presentation/pages/score_breakdown_screen.dart';
import 'package:gutgood/features/insights/presentation/providers/insights_notifier.dart';
import 'package:gutgood/features/onboarding/presentation/pages/onboarding_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/additive_detail_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/additives_list_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/label_detail_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/menu_detail_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/product_not_found_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/scan_list_detail_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/scan_result_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/swap_detail_screen.dart';
import 'package:gutgood/features/product_details/presentation/pages/symptom_detail_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/cycle_phase_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/cycle_sync_details_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/goals_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/lifestyle_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/notifications_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/profile_screen.dart';
import 'package:gutgood/features/profile/presentation/pages/sensitivities_screen.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/scanner/presentation/pages/scanning_animation_screen.dart';
import 'package:gutgood/features/scanner/presentation/pages/super_scanner_screen.dart';
import 'package:gutgood/features/splash/presentation/pages/splash_screen.dart';
import 'package:gutgood/features/welcome/presentation/pages/welcome_screen.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<NavigatorState> _shellNavigatorChatKey = GlobalKey<NavigatorState>(debugLabel: 'chat');
final GlobalKey<NavigatorState> _shellNavigatorInsightsKey = GlobalKey<NavigatorState>(debugLabel: 'insights');
final GlobalKey<NavigatorState> _shellNavigatorHistoryKey = GlobalKey<NavigatorState>(debugLabel: 'history');
final GlobalKey<NavigatorState> _shellNavigatorProfileKey = GlobalKey<NavigatorState>(debugLabel: 'profile');

Widget _scanDetailsPage(ScanResult scanData, {String? heroTag}) {
  final isLabel = (scanData.category ?? '').toLowerCase().contains('label') || (scanData.source ?? '').toLowerCase().contains('label');
  if (isLabel) {
    return LabelDetailScreen(scanData: scanData);
  }
  final isMenu = (scanData.category ?? '').toLowerCase().contains('menu') || (scanData.source ?? '').toLowerCase().contains('menu');
  if (isMenu) {
    return MenuDetailScreen(scanData: scanData);
  }
  return ScanResultScreen(scanData: scanData, heroTag: heroTag);
}

class AppRouter {
  static final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: kDebugMode,
    extraCodec: const RouteCodec(),
    observers: [sl<AnalyticsService>().getObserver()],
    refreshListenable: Listenable.merge([sl<GutAuthNotifier>(), sl<ProfileNotifier>()]),
    redirect: (context, state) async {
      final authNotifier = context.read<GutAuthNotifier>();
      final profileNotifier = context.read<ProfileNotifier>();
      final appState = sl<AppStateService>();
      final prefs = sl<SharedPreferences>();

      // 🟢 Fix: Hold redirects while a merge is pending resolution OR logout is in progress.
      if (appState.pendingMergeConflict.value != null || authNotifier.isMerging || appState.isLoggingOut.value) {
        AppLogger.auth('ROUTER: Holding redirect (merge conflict / logging out)');
        return null;
      }

      final loggedIn = authNotifier.isAuthenticated;
      final currentLoc = state.matchedLocation;
      final currentUid = authNotifier.user?.uid;
      final profile = profileNotifier.profile;
      final profileMatchesUser = loggedIn && profile?.uid == currentUid;
      final localOnboarded = currentUid != null &&
          prefs.getString(StorageKeys.onboardedUid) == currentUid &&
          prefs.getBool(StorageKeys.onboarded) == true;
      final isInit = profileNotifier.isInitialized;
      final profileUid = profile?.uid;
      final profileOnboarded = profileMatchesUser ? profile?.onboarded : null;

      AppLogger.auth('ROUTER: check -> location=$currentLoc, loggedIn=$loggedIn, isInit=$isInit, profileUid=$profileUid, profileOnboarded=$profileOnboarded, localOnboarded=$localOnboarded');

      // Never route using a profile from a different auth UID. The profile
      // stream is restarted on auth changes and will publish the new account.
      if (loggedIn && (!isInit || (profile != null && !profileMatchesUser))) {
        AppLogger.auth('ROUTER: Holding redirect at $currentLoc (profile uninitialized/loading)');
        return null;
      }

      final onboarded = profileMatchesUser ? profileOnboarded == true : localOnboarded;

      final isSplash = currentLoc == AppRoutes.splash;
      final isWelcome = currentLoc == AppRoutes.welcome;
      final isOnboarding = currentLoc == AppRoutes.onboarding;
      final isLogin = currentLoc == AppRoutes.login;

      // Don't redirect during splash initialization
      if (isSplash) return null;

      if (!loggedIn) {
        if (isWelcome || isLogin) return null;
        AppLogger.auth('ROUTER: Redirecting from $currentLoc to /welcome (not logged in)');
        return AppRoutes.welcome;
      }

      if (!onboarded) {
        if (isOnboarding) return null;
        AppLogger.auth('ROUTER: Redirecting from $currentLoc to /onboarding (onboarded=false)');
        return AppRoutes.onboarding;
      }

      // 🟡 Professional Flow: Redirect onboarded users to Chat.
      if (loggedIn && onboarded) {
        if (isWelcome || isOnboarding) {
          AppLogger.auth('ROUTER: Redirecting from $currentLoc to /chat (onboarded=true)');
          return AppRoutes.chat;
        }
        if (isLogin && !authNotifier.isAnonymous) {
          AppLogger.auth('ROUTER: Redirecting from /login to /chat (onboarded=true)');
          return AppRoutes.chat;
        }
      }

      // 🔵 Fix: Magic Link / Deep Link routing.
      // If the location contains Firebase Auth internal markers, ignore the URL
      // and return null so it stays on the current screen (Splash/Welcome)
      // while the LinkService handles the background login.
      if (state.uri.toString().contains('__/auth/') || state.uri.toString().contains('firebaseapp.com')) {
        // If we've ALREADY logged in while on this technical URL, go home!
        if (loggedIn) {
          return onboarded ? AppRoutes.chat : AppRoutes.onboarding;
        }
        return null;
      }

      return null;
    },
    errorBuilder: (context, state) {
      // 🟡 Professional Fallback: If we hit an unknown route, stay on the current screen
      // while checking if we should be at home. This handles technical deep links gracefully.
      final auth = context.read<GutAuthNotifier>();
      final profile = context.read<ProfileNotifier>();

      if (auth.isAuthenticated && profile.isInitialized) {
        return const ChatScreen();
      }

      return _UnknownRouteScreen(location: state.uri.toString());
    },
    routes: [
      GoRoute(path: AppRoutes.splash, builder: (context, state) => const SplashScreen()),
      GoRoute(path: AppRoutes.welcome, builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: AppRoutes.onboarding, builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: AppRoutes.login, builder: (context, state) => const EmailLoginScreen()),

      // Main Application Shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellNavigatorChatKey,
            routes: [GoRoute(path: AppRoutes.chat, builder: (context, state) => const ChatScreen())],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorInsightsKey,
            routes: [
              GoRoute(path: AppRoutes.insights, builder: (context, state) => const InsightsScreen()),
              GoRoute(
                path: AppRoutes.scoreBreakdown,
                builder: (context, state) => ScoreBreakdownScreen(insight: state.extra is AIInsight ? state.extra as AIInsight : context.read<InsightsNotifier>().latestInsight),
              ),
              GoRoute(
                path: AppRoutes.insightDetails,
                builder: (context, state) {
                  if (state.extra is NoticingDetailArgs) {
                    final args = state.extra as NoticingDetailArgs;
                    return InsightDetailsScreen(insight: args.summary, selectedPattern: args.pattern, selectedFoodImpact: args.foodImpact);
                  }
                  final encodedNotificationDetails = state.uri.queryParameters[AppRoutes.insightDetailsNotificationParameter];
                  if (encodedNotificationDetails != null) {
                    try {
                      final normalized = base64Url.normalize(encodedNotificationDetails);
                      final decoded = jsonDecode(utf8.decode(base64Url.decode(normalized)));
                      if (decoded is Map) {
                        final args = NoticingDetailArgs.fromMap(Map<String, dynamic>.from(decoded));
                        return InsightDetailsScreen(insight: args.summary, selectedPattern: args.pattern, selectedFoodImpact: args.foodImpact);
                      }
                    } catch (_) {
                      // Fall back to the latest insight if an older or malformed notification has no details.
                    }
                  }
                  final insight = state.extra is InsightSummary
                      ? state.extra as InsightSummary
                      : (context.read<InsightsNotifier>().latestInsight?.topInsight ?? const InsightSummary(title: 'Your food and symptom snapshot', description: '', type: 'Pattern'));
                  return InsightDetailsScreen(insight: insight);
                },
              ),
              GoRoute(
                path: AppRoutes.highlightDetail,
                builder: (context, state) {
                  final args = state.extra is HighlightDetailArgs
                      ? state.extra as HighlightDetailArgs
                      : const HighlightDetailArgs(tag: 'Highlight', emoji: '✨', title: 'Highlight Details', accentColor: 0xFF15803D, backgroundColor: 0xFFDCFCE7);
                  return HighlightDetailScreen(args: args);
                },
              ),
              GoRoute(
                path: AppRoutes.cycleSyncDetails,
                builder: (context, state) => CycleSyncDetailsScreen(initialPhase: state.extra as String?),
              ),
              GoRoute(path: AppRoutes.notificationArchive, builder: (context, state) => const NotificationArchiveScreen()),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorHistoryKey,
            routes: [
              GoRoute(path: AppRoutes.history, builder: (context, state) => const ScanHistoryScreen()),
              GoRoute(path: AppRoutes.allScans, builder: (context, state) => const AllScansScreen()),
              GoRoute(path: AppRoutes.savedFoods, builder: (context, state) => const SavedFoodsScreen()),
              GoRoute(
                path: AppRoutes.scanResult,
                builder: (context, state) {
                  if (state.extra is ScanResultArgs) {
                    final args = state.extra as ScanResultArgs;
                    return _scanDetailsPage(args.scanData, heroTag: args.heroTag);
                  }
                  if (state.extra is ScanResult) {
                    return _scanDetailsPage(state.extra as ScanResult);
                  }
                  return const ScanHistoryScreen();
                },
              ),

              GoRoute(
                path: AppRoutes.symptomDetail,
                builder: (context, state) {
                  if (state.extra is SymptomLog) {
                    return SymptomDetailScreen(symptom: state.extra as SymptomLog);
                  }
                  return const ScanHistoryScreen();
                },
              ),
              GoRoute(
                path: AppRoutes.mealDetail,
                builder: (context, state) {
                  if (state.extra is MealLog) {
                    return MealDetailScreen(meal: state.extra as MealLog);
                  }
                  return const ScanHistoryScreen();
                },
              ),
              GoRoute(
                path: AppRoutes.additiveDetail,
                builder: (context, state) {
                  if (state.extra is AdditiveConcern) {
                    return AdditiveDetailScreen(concern: state.extra as AdditiveConcern);
                  }
                  return const ScanHistoryScreen();
                },
              ),
              GoRoute(
                path: AppRoutes.scanListDetail,
                builder: (context, state) {
                  if (state.extra is ScanListDetailArgs) {
                    return ScanListDetailScreen(args: state.extra as ScanListDetailArgs);
                  }
                  return const ScanHistoryScreen();
                },
              ),
              GoRoute(
                path: AppRoutes.additivesList,
                builder: (context, state) {
                  if (state.extra is AdditiveListArgs) {
                    return AdditivesListScreen(args: state.extra as AdditiveListArgs);
                  }
                  return const ScanHistoryScreen();
                },
              ),
              GoRoute(
                path: AppRoutes.swapDetail,
                builder: (context, state) {
                  if (state.extra is ProductSwap) {
                    return SwapDetailScreen(swap: state.extra as ProductSwap);
                  }
                  const defaultSwap = ProductSwap(title: 'Better Choice', subtitle: 'A healthier alternative.', imageKeyword: 'healthy food', tag: 'Swap');
                  return const SwapDetailScreen(swap: defaultSwap);
                },
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorProfileKey,
            routes: [
              GoRoute(path: AppRoutes.profile, builder: (context, state) => const ProfileScreen()),
              GoRoute(
                path: AppRoutes.goals,
                builder: (context, state) {
                  final goals = state.extra is List ? (state.extra as List).cast<String>() : <String>[];
                  return GoalsScreen(activeGoals: goals);
                },
              ),
              GoRoute(
                path: AppRoutes.sensitivities,
                builder: (context, state) {
                  final sensitivities = state.extra is List ? (state.extra as List).cast<String>() : <String>[];
                  return SensitivitiesScreen(activeSensitivities: sensitivities);
                },
              ),
              GoRoute(
                path: AppRoutes.lifestyle,
                builder: (context, state) {
                  final lifestyle = state.extra is List ? (state.extra as List).cast<String>() : <String>[];
                  return LifestyleScreen(activeLifestyle: lifestyle);
                },
              ),
              GoRoute(path: AppRoutes.notifications, builder: (context, state) => const NotificationsScreen()),
              GoRoute(
                path: AppRoutes.cyclePhase,
                builder: (context, state) => CyclePhaseScreen(currentPhase: state.extra as String?),
              ),
            ],
          ),
        ],
      ),

      // Global Full-Screen Overlays
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/scanner',
        builder: (context, state) => SuperScannerScreen(resultRequestId: state.uri.queryParameters['requestId']),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.scanner,
        builder: (context, state) {
          final modeName = state.pathParameters['mode'];
          final requestedMode = modeName == 'meal' ? ScannerMode.food : (modeName != null ? ScannerMode.values.where((m) => m.name == modeName).firstOrNull : null);
          final mode = requestedMode == ScannerMode.barcode && !ScannerFeatureFlags.barcodeScanningEnabled ? ScannerMode.food : requestedMode;
          return SuperScannerScreen(initialMode: mode, resultRequestId: state.uri.queryParameters['requestId']);
        },
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: AppRoutes.scanningAnimation, builder: (context, state) => const ScanningAnimationScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: AppRoutes.productNotFound,
        redirect: (context, state) => ScannerFeatureFlags.barcodeScanningEnabled ? null : AppRoutes.scannerPath(ScannerMode.food.name),
        builder: (context, state) => const ProductNotFoundScreen(),
      ),
    ],
  );
}

class _UnknownRouteScreen extends StatelessWidget {
  const _UnknownRouteScreen({required this.location});
  final String location;

  @override
  Widget build(BuildContext context) {
    // If it's an external/auth link, just show a verifying state instead of error
    final isAuthLink = location.contains('__/auth/') || location.contains('firebaseapp.com');

    // 🟢 Fix: Make the error screen reactive so it can "Teleport" as soon as login finishes.
    return Consumer2<GutAuthNotifier, ProfileNotifier>(
      builder: (context, auth, profile, _) {
        if (isAuthLink && auth.isAuthenticated && profile.isInitialized) {
          // Success! Jump to home.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            context.go(profile.profile?.onboarded == true ? AppRoutes.chat : AppRoutes.onboarding);
          });
        }

        return Scaffold(
          backgroundColor: context.appColorScheme.cardBackground,
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(AppSizes.p40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isAuthLink) ...[
                    const CircularProgressIndicator(),
                    Gap.h24,
                    Text(AppStrings.confirmingIdentity, style: context.bodyBold),
                  ] else ...[
                    Icon(AppIcons.alertTriangle, size: 48, color: context.appColorScheme.error),
                    Gap.h24,
                    Text(AppStrings.pageNotFound, style: context.title),
                    Gap.h12,
                    Text('${AppStrings.routeNotFoundPrefix}$location', textAlign: TextAlign.center, style: context.caption),
                    Gap.h32,
                    GutButton(label: AppStrings.backToSafety, onTap: () => context.go(AppRoutes.chat)),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
