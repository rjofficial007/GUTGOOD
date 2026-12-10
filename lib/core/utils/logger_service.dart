import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:gutgood/core/constants/logger_string.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/infrastructure/firebase/crashlytics_service.dart';

/// Centralized logging utility for the GutGood app.
/// This class provides categorized logging with custom prefixes, emojis,
/// and granular configuration flags to enable/disable specific log categories.
class AppLogger {
  AppLogger._();

  // --- Master & Categorized Log Flags ---

  /// Global master switch to enable or disable all console logging.
  static bool enableAll = true;

  // Standard Severity Flags
  static bool enableDebug = true;
  static bool enableInfo = true;
  static bool enableSuccess = true;
  static bool enableWarning = true;
  static bool enableError = true;

  // Feature Categorized Flags
  static bool enableAuth = true;
  static bool enableFirestore = true;
  static bool enableAi = true;
  static bool enableScanner = true;
  static bool enableStorage = true;
  static bool enableInsights = true;
  static bool enablePayments = true;
  static bool enablePremium = true;
  static bool enableNotifs = true;
  static bool enableNetwork = true;
  static bool enableRouter = true;
  static bool enableRemoteConfig = true;
  static bool enableTheme = true;
  static bool enableDeepLink = true;
  static bool enableLifecycle = true;
  static bool enableMock = true;

  // Specialized Data Flag
  static bool enableData = true;

  /// Helper to enable all log types globally.
  static void enableAllLogs() => enableAll = true;

  /// Helper to disable all log types globally.
  static void disableAllLogs() => enableAll = false;

  /// Configures log flags in bulk.
  static void configure({
    bool? all,
    bool? debug,
    bool? info,
    bool? success,
    bool? warning,
    bool? error,
    bool? auth,
    bool? firestore,
    bool? ai,
    bool? scanner,
    bool? storage,
    bool? insights,
    bool? payments,
    bool? premium,
    bool? notifs,
    bool? network,
    bool? router,
    bool? remoteConfig,
    bool? theme,
    bool? deepLink,
    bool? lifecycle,
    bool? mock,
    bool? data,
  }) {
    if (all != null) enableAll = all;
    if (debug != null) enableDebug = debug;
    if (info != null) enableInfo = info;
    if (success != null) enableSuccess = success;
    if (warning != null) enableWarning = warning;
    if (error != null) enableError = error;
    if (auth != null) enableAuth = auth;
    if (firestore != null) enableFirestore = firestore;
    if (ai != null) enableAi = ai;
    if (scanner != null) enableScanner = scanner;
    if (storage != null) enableStorage = storage;
    if (insights != null) enableInsights = insights;
    if (payments != null) enablePayments = payments;
    if (premium != null) enablePremium = premium;
    if (notifs != null) enableNotifs = notifs;
    if (network != null) enableNetwork = network;
    if (router != null) enableRouter = router;
    if (remoteConfig != null) enableRemoteConfig = remoteConfig;
    if (theme != null) enableTheme = theme;
    if (deepLink != null) enableDeepLink = deepLink;
    if (lifecycle != null) enableLifecycle = lifecycle;
    if (mock != null) enableMock = mock;
    if (data != null) enableData = data;
  }

  // --- Standard Severity Logs ---

  static void debug(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logDebug, message, error, stackTrace, enabled: enableDebug);
  }

  static void info(Object? message) {
    _printLog(AppLoggerStrings.logInfo, message, null, null, enabled: enableInfo);
  }

  static void success(Object? message) {
    _printLog(AppLoggerStrings.logSuccess, message, null, null, enabled: enableSuccess);
  }

  static void error(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logError, message, error, stackTrace, enabled: enableError);
  }

  static void warning(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logWarning, message, error, stackTrace, enabled: enableWarning);
  }

  // --- Feature Categorized Logs ---

  static void auth(Object? message, {Object? error, StackTrace? stackTrace}) {
    // _printLog(AppLoggerStrings.logAuth, message, error, stackTrace, enabled: enableAuth);
  }

  static void firestore(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logFirestore, message, error, stackTrace, enabled: enableFirestore);
  }

  static void ai(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logAi, message, error, stackTrace, enabled: enableAi);
  }

  static void scanner(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logScanner, message, error, stackTrace, enabled: enableScanner);
  }

  static void storage(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logStorage, message, error, stackTrace, enabled: enableStorage);
  }

  static void insights(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logInsights, message, error, stackTrace, enabled: enableInsights);
  }

  static void payments(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logPayments, message, error, stackTrace, enabled: enablePayments);
  }

  static void premium(Object? message) {
    _printLog(AppLoggerStrings.logPremium, message, null, null, enabled: enablePremium);
  }

  static void notifs(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logNotifications, message, error, stackTrace, enabled: enableNotifs);
  }

  static void network(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logConnectivity, message, error, stackTrace, enabled: enableNetwork);
  }

  static void router(Object? message) {
    _printLog(AppLoggerStrings.logNavigation, message, null, null, enabled: enableRouter);
  }

  static void remoteConfig(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logRemoteConfig, message, error, stackTrace, enabled: enableRemoteConfig);
  }

  static void theme(Object? message) {
    _printLog(AppLoggerStrings.logTheme, message, null, null, enabled: enableTheme);
  }

  static void deepLink(Object? message, {Object? error, StackTrace? stackTrace}) {
    _printLog(AppLoggerStrings.logDeepLink, message, error, stackTrace, enabled: enableDeepLink);
  }

  static void lifecycle(Object? message) {
    _printLog(AppLoggerStrings.logLifecycle, message, null, null, enabled: enableLifecycle);
  }

  static void mock(Object? message) {
    _printLog(AppLoggerStrings.logMock, message, null, null, enabled: enableMock);
  }

  // --- Specialized Data & Action Logs ---

  /// Specialized method to dump raw backend data objects to the console.
  static void data(String screenName, dynamic rawData) {
    if (!enableAll || !enableData || kReleaseMode) return;

    final prettyData = ModelUtils.safeJsonEncode(rawData, indent: true);

    final buffer = StringBuffer()
      ..writeln('------------------------------------------------------------')
      ..writeln('📊 BACKEND DATA DUMP: $screenName')
      ..writeln('------------------------------------------------------------')
      ..writeln(prettyData)
      ..writeln('------------------------------------------------------------');
    developer.log(buffer.toString(), name: 'GUTGOOD_DATA');
  }

  /// Helper method to format and print the log message.
  static void _printLog(Object? prefix, Object? message, Object? error, StackTrace? stackTrace, {bool enabled = true}) {
    // 🔴 1. Record errors to Crashlytics (even if local console logs are suppressed)
    if (error != null) {
      try {
        unawaited(sl<CrashlyticsService>().recordError(error, stackTrace, reason: message));
      } catch (e) {
        // Fallback if sl is not initialized yet
      }
    }

    // 🟢 2. Local/Debug logging
    if (!enableAll || !enabled || kReleaseMode) return;

    final severitySuffix = error != null ? ' ${AppLoggerStrings.logError}' : '';
    final logMessage = StringBuffer('${AppLoggerStrings.logPrefix} $prefix$severitySuffix $message');

    if (error != null) {
      logMessage.write('\nError: $error');
    }
    if (stackTrace != null) {
      logMessage.write('\nStackTrace: $stackTrace');
    }

    // Use developer.log for direct VM service capture (Most reliable for IDEs)
    developer.log(logMessage.toString(), name: 'GUTGOOD', error: error, stackTrace: stackTrace);
  }
}

/// Alias [Logger] to [AppLogger] for consistency with user request while maintaining project compatibility.
typedef Logger = AppLogger;
