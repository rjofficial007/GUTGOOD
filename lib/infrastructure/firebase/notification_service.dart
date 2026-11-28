import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:gutgood/core/models/navigation/route_arguments.dart';
import 'package:gutgood/core/models/user/notification_preferences.dart';
import 'package:gutgood/core/router/notification_navigation_port.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_ids.dart';
import 'package:gutgood/infrastructure/firebase/notification_payload_router.dart';
import 'package:gutgood/infrastructure/firebase/notification_scheduler.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

abstract class NotificationService {
  Future<void> init();
  Future<void> dispose();
  Future<String?> getFcmToken();
  Future<void> handlePendingNotificationLaunch();
  Future<void> showNotification({required int id, required String title, required String body, String? payload});
  Future<void> scheduleNotification({required int id, required String title, required String body, required DateTime scheduledDate, String? payload});
  Future<void> schedulePostMealCheckIn();
  Future<void> showPatternAlert({
    required String body,
    required NoticingDetailArgs details,
    required String notificationKey,
  });
  Future<void> cancelPatternAlerts();
  Future<void> scheduleBreakfastReminder(int hour, int minute);
  Future<void> scheduleLunchReminder(int hour, int minute);
  Future<void> scheduleDinnerReminder(int hour, int minute);
  Future<void> scheduleScanReminder(int hour, int minute);
  Future<void> scheduleRestaurantReminder(int hour, int minute);
  Future<void> scheduleNoMealLoggedReminder({int hour = 19, int minute = 0, bool activityLoggedToday = false});
  Future<void> scheduleDailyReminder({int hour = 9, int minute = 0});
  Future<void> markAppOpened();
  Future<void> showInsightGeneratedNotification();
  Future<void> showInsightSummaryNotification();
  Future<void> scheduleStreakSaverReminder(int currentStreak);
  Future<void> cancel(int id);
  Future<void> cancelMealReminders();
  Future<void> cancelNoMealLoggedReminder();
  Future<void> cancelDailyReminder();
  Future<void> cancelAll();
  Future<void> setupDefaultReminders();
  Future<void> testNotification();
}

class NotificationServiceImpl implements NotificationService {
  NotificationServiceImpl({
    required FlutterLocalNotificationsPlugin notifications,
    required FirebaseAuth auth,
    required AuthFirestoreService authFirestoreService,
    required HistoryFirestoreService historyFirestoreService,
    required SharedPreferences prefs,
    required NotificationNavigationPort navigation,
  }) : _notifications = notifications,
       _auth = auth,
       _authFirestoreService = authFirestoreService,
       _prefs = prefs,
       _payloadRouter = NotificationPayloadRouter(navigation: navigation),
       _scheduler = NotificationScheduler(
         notifications: notifications,
         historyFirestoreService: historyFirestoreService,
         prefs: prefs,
         notificationBudgetService: authFirestoreService,
       );

  final FlutterLocalNotificationsPlugin _notifications;
  final FirebaseAuth _auth;
  final AuthFirestoreService _authFirestoreService;
  final SharedPreferences _prefs;
  final NotificationPayloadRouter _payloadRouter;
  final NotificationScheduler _scheduler;
  // App-scoped listeners; all four are canceled by [dispose].
  // ignore: cancel_subscriptions
  StreamSubscription<RemoteMessage>? _foregroundMessageSubscription;
  // ignore: cancel_subscriptions
  StreamSubscription<RemoteMessage>? _messageOpenedSubscription;
  // ignore: cancel_subscriptions
  StreamSubscription<String>? _tokenRefreshSubscription;
  // ignore: cancel_subscriptions
  StreamSubscription<User?>? _authStateSubscription;
  String? _fcmTokenSyncedUid;
  String? _pendingLaunchPayload;
  bool _pushPermissionGranted = false;
  bool _initialized = false;

  static const _apnsTokenWaitAttempts = 20;
  static const _apnsTokenWaitInterval = Duration(milliseconds: 250);

  @override
  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    final timeZoneName = (await FlutterTimezone.getLocalTimezone()).identifier;
    tz.setLocalLocation(tz.getLocation(timeZoneName));

    const androidSettings = AndroidInitializationSettings('ic_notification');
    const iosSettings = DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false);

    const initSettings = InitializationSettings(android: androidSettings, iOS: iosSettings);

    final localNotificationsInitialized = await _notifications.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (details) {
        AppLogger.info('NotificationService: Tapped payload: ${details.payload}');
        _payloadRouter.handle(details.payload);
      },
    );
    if (localNotificationsInitialized != true) {
      AppLogger.warning('NotificationService: Local notification plugin did not initialize successfully.');
    }

    try {
      final launchDetails = await _notifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _pendingLaunchPayload = launchDetails?.notificationResponse?.payload;
      }
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not read local notification launch details', error: error, stackTrace: stackTrace);
    }

    // Clear all clock-based notifications left by older app versions.
    try {
      await _scheduler.cancelLegacyScheduledNotifications();
      await _scheduler.migrateDailyNotificationBudget();
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not migrate scheduled notifications to the daily budget', error: error, stackTrace: stackTrace);
    }

    // Create high importance channel for Android
    if (defaultTargetPlatform == TargetPlatform.android) {
      const channel = AndroidNotificationChannel('gutgood_reminders', 'GutGood Reminders', description: 'This channel is used for important health alerts and reminders.', importance: Importance.max);

      await _notifications.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(channel);
    }

    // Initialize FCM
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
      final canReceivePush = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      _pushPermissionGranted = canReceivePush;

      if (kDebugMode) AppLogger.notifs('FCM notification permission: ${settings.authorizationStatus}');

      // Install message and auth listeners before asking for a token so a
      // transient APNs/token error cannot disable notification tap routing.
      _foregroundMessageSubscription ??= FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        AppLogger.debug('NotificationService: Foreground message received: ${message.messageId}');
        // Present foreground pushes as local notifications; the OS does not
        // display remote notification payloads while the app is active.
        unawaited(_showForegroundNotification(message));
      });

      _messageOpenedSubscription ??= FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteNotificationTap);
      try {
        final initialMessage = await messaging.getInitialMessage();
        final initialPayload = _payloadFromMessage(initialMessage);
        if (initialPayload != null) _pendingLaunchPayload = initialPayload;
      } catch (error, stackTrace) {
        AppLogger.warning('NotificationService: Could not read initial FCM message', error: error, stackTrace: stackTrace);
      }

      if (canReceivePush) {
        // The backend sends with Admin SDK `token`, so keep the FCM token API
        // here. `onRegistered` emits a Firebase Installation ID (FID), which
        // is a different identifier and is not compatible with that backend.
        // ignore: deprecated_member_use
        _tokenRefreshSubscription ??= messaging.onTokenRefresh.listen(
          (token) {
            _printFcmTokenForDebug(token);
            unawaited(_saveFcmTokenForCurrentUser(token));
          },
          onError: (Object error) => AppLogger.warning(
            'NotificationService: FCM token refresh failed',
            error: error,
          ),
        );

        try {
          final token = await getFcmToken();
          if (token != null && token.isNotEmpty) await _saveFcmTokenForCurrentUser(token);
        } catch (error, stackTrace) {
          AppLogger.warning('NotificationService: Could not retrieve or save the FCM token', error: error, stackTrace: stackTrace);
        }
      } else if (kDebugMode) {
        AppLogger.notifs('Notifications are not authorized; checking for an FCM token in debug mode.');
        try {
          await getFcmToken();
        } catch (error, stackTrace) {
          AppLogger.warning('NotificationService: Could not retrieve the debug FCM token', error: error, stackTrace: stackTrace);
        }
      }

      _authStateSubscription ??= _auth.authStateChanges().listen(
        (user) {
          if (user == null) {
            _fcmTokenSyncedUid = null;
          } else if (user.uid != _fcmTokenSyncedUid) {
            unawaited(_syncFcmTokenForUser(user.uid));
          }
        },
        onError: (Object error, StackTrace stackTrace) => AppLogger.warning(
          'NotificationService: Auth listener failed while syncing FCM token',
          error: error,
          stackTrace: stackTrace,
        ),
      );
    } catch (e, stackTrace) {
      AppLogger.error('NotificationService: FCM init failed', error: e, stackTrace: stackTrace);
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      await Permission.notification.request();
      // scheduleExactAlarm is only needed for Android 12+ (API 31+)
      final status = await Permission.scheduleExactAlarm.status;
      if (status.isDenied) {
        await Permission.scheduleExactAlarm.request();
      }
    }

    _initialized = true;
    AppLogger.notifs('Initialized');
  }

  @override
  Future<void> dispose() async {
    final subscriptions = [
      _foregroundMessageSubscription,
      _messageOpenedSubscription,
      _tokenRefreshSubscription,
      _authStateSubscription,
    ];
    _foregroundMessageSubscription = null;
    _messageOpenedSubscription = null;
    _tokenRefreshSubscription = null;
    _authStateSubscription = null;
    _initialized = false;
    await Future.wait(subscriptions.whereType<StreamSubscription<dynamic>>().map((subscription) => subscription.cancel()));
  }

  String? _payloadFromMessage(RemoteMessage? message) {
    if (message == null) return null;
    final type = message.data['type']?.toString();
    if (type != 'pattern_alert') return type;

    final rawDetails = message.data['details'];
    if (rawDetails == null) return type;
    try {
      final details = rawDetails is String ? jsonDecode(rawDetails) : rawDetails;
      if (details is Map) return jsonEncode({'type': type, 'details': Map<String, dynamic>.from(details)});
    } catch (error) {
      AppLogger.warning('NotificationService: Could not decode pattern alert details', error: error);
    }
    return type;
  }

  void _handleRemoteNotificationTap(RemoteMessage message) {
    _payloadRouter.handle(_payloadFromMessage(message));
  }

  Future<void> _syncFcmTokenForUser(String uid) async {
    if (!_pushPermissionGranted) return;
    try {
      final token = await getFcmToken();
      if (token == null || token.isEmpty || _auth.currentUser?.uid != uid) return;
      await _authFirestoreService.saveFcmToken(token);
      _fcmTokenSyncedUid = uid;
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not sync FCM token after sign-in', error: error, stackTrace: stackTrace);
    }
  }

  Future<void> _saveFcmTokenForCurrentUser(String token) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || token.isEmpty) return;
    try {
      await _authFirestoreService.saveFcmToken(token);
      if (_auth.currentUser?.uid == uid) _fcmTokenSyncedUid = uid;
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not save the refreshed FCM token', error: error, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> handlePendingNotificationLaunch() async {
    final payload = _pendingLaunchPayload;
    _pendingLaunchPayload = null;
    _payloadRouter.handle(payload);
  }

  @override
  Future<String?> getFcmToken() async {
    final messaging = FirebaseMessaging.instance;

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // Firebase requires the APNs token before requesting an FCM token on
      // iOS. APNs registration completes asynchronously after permission is
      // granted, so allow it a few seconds to arrive instead of racing it.
      var apnsTokenAvailable = false;
      for (var attempt = 0; attempt < _apnsTokenWaitAttempts; attempt++) {
        final apnsToken = await messaging.getAPNSToken();
        if (apnsToken != null && apnsToken.isNotEmpty) {
          apnsTokenAvailable = true;
          break;
        }
        if (attempt < _apnsTokenWaitAttempts - 1) {
          await Future<void>.delayed(_apnsTokenWaitInterval);
        }
      }

      if (!apnsTokenAvailable) {
        AppLogger.warning(
          'NotificationService: APNs token is not available yet; skipping FCM token sync for this launch.',
        );
        return null;
      }
    }

    // `getToken` remains the identifier expected by this app's Cloud Functions
    // sender. `register()` returns a Firebase Installation ID, which the
    // current backend cannot use.
    // ignore: deprecated_member_use
    final token = await messaging.getToken();
    if (token != null && token.isNotEmpty) _printFcmTokenForDebug(token);
    return token;
  }

  void _printFcmTokenForDebug(String token) {
    if (kDebugMode) AppLogger.notifs('FCM token: $token');
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    try {
      const androidPlatformChannelSpecifics = AndroidNotificationDetails('gutgood_reminders', 'GutGood Reminders', importance: Importance.max, priority: Priority.high, color: AppPalette.black);
      const platformChannelSpecifics = NotificationDetails(android: androidPlatformChannelSpecifics, iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true));

      // Use a separate ID range so remote notifications don't replace reminders.
      final messageHash = message.messageId?.hashCode ?? DateTime.now().microsecondsSinceEpoch;
      final id = NotificationIds.firebaseForeground + (messageHash & 0x7fffffff) % 1000;

      await _notifications.show(id: id, title: notification.title, body: notification.body, notificationDetails: platformChannelSpecifics, payload: _payloadFromMessage(message));
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not display the foreground push', error: error, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> showNotification({required int id, required String title, required String body, String? payload}) => _scheduler.showNotification(id: id, title: title, body: body, payload: payload);

  @override
  Future<void> scheduleNotification({required int id, required String title, required String body, required DateTime scheduledDate, String? payload}) =>
      _scheduler.scheduleNotification(id: id, title: title, body: body, scheduledDate: scheduledDate, payload: payload);

  @override
  Future<void> schedulePostMealCheckIn() async {
    try {
      await _scheduler.schedulePostMealCheckIn();
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not schedule post-meal check-in', error: error, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> showPatternAlert({
    required String body,
    required NoticingDetailArgs details,
    required String notificationKey,
  }) => _scheduler.showPatternAlert(body: body, details: details.toMap(), notificationKey: notificationKey);

  @override
  Future<void> cancelPatternAlerts() => _scheduler.cancelPatternAlerts();

  @override
  Future<void> scheduleBreakfastReminder(int hour, int minute) => _scheduler.scheduleBreakfastReminder(hour, minute);

  @override
  Future<void> scheduleLunchReminder(int hour, int minute) => _scheduler.scheduleLunchReminder(hour, minute);

  @override
  Future<void> scheduleDinnerReminder(int hour, int minute) => _scheduler.scheduleDinnerReminder(hour, minute);

  @override
  Future<void> scheduleScanReminder(int hour, int minute) => _scheduler.scheduleScanReminder(hour, minute);

  @override
  Future<void> scheduleRestaurantReminder(int hour, int minute) => _scheduler.scheduleRestaurantReminder(hour, minute);

  @override
  Future<void> scheduleNoMealLoggedReminder({int hour = 19, int minute = 0, bool activityLoggedToday = false}) async {
    try {
      await _scheduler.scheduleNoMealLoggedReminder(hour: hour, minute: minute, activityLoggedToday: activityLoggedToday);
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not schedule no-meal reminder', error: error, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> scheduleDailyReminder({int hour = 9, int minute = 0}) => _scheduler.scheduleDailyReminder(hour: hour, minute: minute);

  @override
  Future<void> markAppOpened() async {
    try {
      final profile = await _authFirestoreService.getUserMetadata();
      final remotePreferences = profile?.notificationPreferences;
      if (remotePreferences != null && remotePreferences.isNotEmpty) {
        final preferences = NotificationPreferences.fromMap(remotePreferences);
        await Future.wait([
          _prefs.setBool('notif_enable_all', preferences.enableAll),
          _prefs.setBool('notif_pattern_alerts', preferences.patternAlerts),
          _prefs.setBool('notif_post_meal_check_ins', preferences.postMealCheckIns),
          _prefs.setBool('notif_insight_summaries', preferences.insightSummaries),
        ]);
      } else {
        // Migrate local-only preferences from the previous notification model.
        await Future.wait([
          _prefs.setBool('notif_pattern_alerts', _prefs.getBool('notif_pattern_alerts') ?? _prefs.getBool('notif_insight_updates') ?? true),
          _prefs.setBool('notif_post_meal_check_ins', _prefs.getBool('notif_post_meal_check_ins') ?? _prefs.getBool('notif_meal_reminders') ?? true),
          _prefs.setBool('notif_insight_summaries', _prefs.getBool('notif_insight_summaries') ?? _prefs.getBool('notif_insight_updates') ?? true),
        ]);
      }
    } catch (error, stackTrace) {
      AppLogger.warning('NotificationService: Could not refresh notification preferences from profile', error: error, stackTrace: stackTrace);
    }
    await _scheduler.markAppOpened();
  }

  @override
  Future<void> showInsightGeneratedNotification() => _scheduler.showInsightSummaryNotification();

  @override
  Future<void> showInsightSummaryNotification() => _scheduler.showInsightSummaryNotification();

  @override
  Future<void> scheduleStreakSaverReminder(int currentStreak) => _scheduler.scheduleStreakSaverReminder(currentStreak);

  @override
  Future<void> cancel(int id) => _scheduler.cancel(id);

  @override
  Future<void> cancelMealReminders() => _scheduler.cancelMealReminders();

  @override
  Future<void> cancelNoMealLoggedReminder() => _scheduler.cancelNoMealLoggedReminder();

  @override
  Future<void> cancelDailyReminder() => _scheduler.cancelDailyReminder();

  @override
  Future<void> cancelAll() => _scheduler.cancelAll();

  @override
  Future<void> setupDefaultReminders() => _scheduler.setupDefaultReminders();

  @override
  Future<void> testNotification() => _scheduler.testNotification();
}
