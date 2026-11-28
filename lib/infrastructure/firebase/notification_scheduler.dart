import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_ids.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:uuid/uuid.dart';

/// Owns local notification display, event-anchored scheduling, and cleanup.
/// Firebase Messaging and payload navigation remain outside this class.
class NotificationScheduler {
  NotificationScheduler({
    required FlutterLocalNotificationsPlugin notifications,
    required HistoryFirestoreService historyFirestoreService,
    required SharedPreferences prefs,
    AuthFirestoreService? notificationBudgetService,
  }) : _notifications = notifications,
       _historyFirestoreService = historyFirestoreService,
       _prefs = prefs,
       _notificationBudgetService = notificationBudgetService;

  static const _patternAlertNotificationIdsKey = 'pattern_alert_notification_ids';
  static const _notificationDailyBudgetKey = 'notification_daily_budget';
  static const _localPostMealReservationKey = 'post_meal_check_in_reservation';
  static const _notificationDeviceIdKey = 'notification_device_id';
  static const _dailyBudgetMigrationKey = 'notification_daily_budget_migrated';
  static const _dailyNotificationLimit = 2;
  static const _postMealEventKey = 'post_meal_check_in';

  final FlutterLocalNotificationsPlugin _notifications;

  // Kept in the constructor for compatibility with the existing DI wiring.
  // ignore: unused_field
  final HistoryFirestoreService _historyFirestoreService;
  final SharedPreferences _prefs;
  final AuthFirestoreService? _notificationBudgetService;
  Future<String>? _notificationDeviceIdFuture;

  bool _preferenceEnabled(String key, {String? legacyKey}) => _prefs.getBool(key) ?? _prefs.getBool(legacyKey ?? key) ?? true;

  NotificationDetails get _defaultDetails => const NotificationDetails(
    iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
    android: AndroidNotificationDetails('gutgood_reminders', 'GutGood Reminders', importance: Importance.max, priority: Priority.high, color: AppPalette.black),
  );

  Future<void> showNotification({required int id, required String title, required String body, String? payload}) async {
    try {
      await _notifications.show(id: id, title: title, body: body, notificationDetails: _defaultDetails, payload: payload);
    } catch (error) {
      AppLogger.error('NotificationService: Error showing notification', error: error);
    }
  }

  Future<void> scheduleNotification({required int id, required String title, required String body, required DateTime scheduledDate, String? payload}) async {
    AppLogger.info('NotificationService: Scheduling event-triggered notification "$title" (ID: $id) for $scheduledDate');
    try {
      await _notifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
        notificationDetails: _defaultDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
    } catch (error) {
      AppLogger.error('NotificationService: Exact scheduling failed for $id; trying inexact.', error: error);
      if (error.toString().contains('exact_alarms_not_permitted')) {
        await _notifications.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(scheduledDate, tz.local),
          notificationDetails: _defaultDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      } else {
        rethrow;
      }
    }
  }

  Future<void> schedulePostMealCheckIn({DateTime? mealLoggedAt}) async {
    if (!_preferenceEnabled('notif_enable_all') || !_preferenceEnabled('notif_post_meal_check_ins', legacyKey: 'notif_meal_reminders')) {
      await cancel(NotificationIds.postMealCheckIn);
      return;
    }

    final loggedAt = mealLoggedAt ?? DateTime.now();
    var scheduledTime = loggedAt.add(const Duration(hours: 2));
    // Keep the check-in event-anchored while avoiding an overnight alert.
    if (scheduledTime.hour >= 22) {
      scheduledTime = DateTime(scheduledTime.year, scheduledTime.month, scheduledTime.day + 1, 8);
    } else if (scheduledTime.hour < 8) {
      scheduledTime = DateTime(scheduledTime.year, scheduledTime.month, scheduledTime.day, 8);
    }

    if (!await _reservePostMealCheckIn(scheduledTime)) {
      await cancel(NotificationIds.postMealCheckIn);
      return;
    }

    try {
      await scheduleNotification(id: NotificationIds.postMealCheckIn, title: 'GutGood', body: AppStrings.notifPostMealCheckBody, scheduledDate: scheduledTime, payload: 'symptom_check');
    } catch (_) {
      await _releasePostMealCheckInReservation();
      rethrow;
    }
  }

  Future<void> showPatternAlert({required String body, required Map<String, dynamic> details, required String notificationKey}) async {
    if (!_preferenceEnabled('notif_enable_all') || !_preferenceEnabled('notif_pattern_alerts', legacyKey: 'notif_insight_updates')) return;

    final notificationDate = DateTime.now();
    final budgetEventKey = 'pattern:$notificationKey';
    if (!await _consumeNotificationSlot(notificationDate, budgetEventKey)) {
      throw StateError('The daily notification limit has been reached.');
    }

    try {
      final compactDetails = Map<String, dynamic>.from(details);
      final pattern = compactDetails['pattern'];
      if (pattern is Map) {
        final compactPattern = Map<String, dynamic>.from(pattern)
          ..remove('occurrences')
          ..remove('commonFactors')
          ..remove('relatedFoodIds');
        compactDetails['pattern'] = compactPattern;
      }

      final notificationId = _patternAlertNotificationId(notificationKey);
      await _rememberPatternAlertNotificationId(notificationId);
      await _notifications.show(id: notificationId, title: 'GutGood', body: body, notificationDetails: _defaultDetails, payload: jsonEncode({'type': 'pattern_alert', 'details': compactDetails}));
    } catch (error, stackTrace) {
      await _releaseNotificationSlot(notificationDate, budgetEventKey);
      AppLogger.error('NotificationService: Could not show pattern alert', error: error, stackTrace: stackTrace);
      rethrow;
    }
  }

  int _patternAlertNotificationId(String notificationKey) {
    final digest = md5.convert(utf8.encode(notificationKey)).bytes;
    final hash = (digest[0] << 24) | (digest[1] << 16) | (digest[2] << 8) | digest[3];
    return NotificationIds.patternAlertBase + (hash % NotificationIds.patternAlertIdRange);
  }

  Future<void> _rememberPatternAlertNotificationId(int id) async {
    final notificationIds = _prefs.getStringList(_patternAlertNotificationIdsKey) ?? <String>[];
    final idString = id.toString();
    if (notificationIds.contains(idString)) return;
    notificationIds.add(idString);
    await _prefs.setStringList(_patternAlertNotificationIdsKey, notificationIds);
  }

  Future<void> cancelPatternAlerts() async {
    final notificationIds = _prefs.getStringList(_patternAlertNotificationIdsKey) ?? const <String>[];
    for (final notificationId in notificationIds) {
      final id = int.tryParse(notificationId);
      if (id != null) await cancel(id);
    }
    await _prefs.remove(_patternAlertNotificationIdsKey);
    // Clear the single shared ID used by earlier versions.
    await cancel(NotificationIds.patternAlert);
  }

  Future<void> showInsightSummaryNotification() async {
    if (!_preferenceEnabled('notif_enable_all') || !_preferenceEnabled('notif_insight_summaries', legacyKey: 'notif_insight_updates')) return;
    final now = DateTime.now();
    const budgetEventKey = 'insight_summary';
    if (!await _consumeNotificationSlot(now, budgetEventKey)) {
      throw StateError('The daily notification limit has been reached.');
    }
    try {
      await _notifications.show(id: NotificationIds.insightSummary, title: 'GutGood', body: AppStrings.notifInsightSummaryBody, notificationDetails: _defaultDetails, payload: 'insight_summary');
    } catch (_) {
      await _releaseNotificationSlot(now, budgetEventKey);
      rethrow;
    }
  }

  /// Kept as a compatibility alias for older callers.
  Future<void> showInsightGeneratedNotification() => showInsightSummaryNotification();

  Future<void> cancel(int id) async {
    if (id == NotificationIds.postMealCheckIn) await _releasePostMealCheckInReservation();
    await _notifications.cancel(id: id);
  }

  Future<void> cancelMealReminders() async {
    await cancel(NotificationIds.breakfastReminder);
    await cancel(NotificationIds.lunchReminder);
    await cancel(NotificationIds.dinnerReminder);
  }

  Future<void> cancelNoMealLoggedReminder() async {
    await cancel(NotificationIds.noMealLogged);
    for (var dayOffset = 0; dayOffset < NotificationIds.noMealLoggedWindowDays; dayOffset++) {
      await cancel(NotificationIds.noMealLoggedWindowBase + dayOffset);
    }
  }

  Future<void> cancelDailyReminder() => cancel(NotificationIds.dailyReminder);

  Future<void> cancelLegacyScheduledNotifications() async {
    for (final id in [
      NotificationIds.breakfastReminder,
      NotificationIds.lunchReminder,
      NotificationIds.dinnerReminder,
      NotificationIds.noMealLogged,
      NotificationIds.dailyReminder,
      NotificationIds.scanReminder,
      NotificationIds.restaurantReminder,
      NotificationIds.insightGenerated,
      NotificationIds.legacyWeeklySummary,
      NotificationIds.streakSaver,
    ]) {
      await cancel(id);
    }
    await cancelNoMealLoggedReminder();
  }

  Future<void> cancelAll() async {
    await _releasePostMealCheckInReservation();
    await _notifications.cancelAll();
    await _prefs.remove(_patternAlertNotificationIdsKey);
  }

  Future<void> migrateDailyNotificationBudget() async {
    if (_prefs.getBool(_dailyBudgetMigrationKey) ?? false) return;
    // A post-meal check-in queued by an older app version has no reserved
    // daily slot, so clear it once before the capped scheduler takes over.
    await cancel(NotificationIds.postMealCheckIn);
    await _prefs.setBool(_dailyBudgetMigrationKey, true);
  }

  /// Legacy APIs now only clear queued clock-based reminders.
  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleBreakfastReminder(int hour, int minute) => cancel(NotificationIds.breakfastReminder);

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleLunchReminder(int hour, int minute) => cancel(NotificationIds.lunchReminder);

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleDinnerReminder(int hour, int minute) => cancel(NotificationIds.dinnerReminder);

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleScanReminder(int hour, int minute) => cancel(NotificationIds.scanReminder);

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleRestaurantReminder(int hour, int minute) => cancel(NotificationIds.restaurantReminder);

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleNoMealLoggedReminder({int hour = 19, int minute = 0, bool activityLoggedToday = false}) => cancelNoMealLoggedReminder();

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleDailyReminder({int hour = 9, int minute = 0}) => cancelDailyReminder();

  @Deprecated('GutGood notifications are activity-triggered.')
  Future<void> scheduleStreakSaverReminder(int currentStreak) => cancel(NotificationIds.streakSaver);

  Future<void> markAppOpened() async {
    await cancelLegacyScheduledNotifications();
    if (!_preferenceEnabled('notif_enable_all') || !_preferenceEnabled('notif_post_meal_check_ins', legacyKey: 'notif_meal_reminders')) {
      await cancel(NotificationIds.postMealCheckIn);
    }
  }

  Future<void> setupDefaultReminders() async {
    // Idempotent upgrade cleanup only. The three supported notifications are
    // created by meal and insight events, never by app startup or the clock.
    await cancelLegacyScheduledNotifications();
    if (!_preferenceEnabled('notif_enable_all') || !_preferenceEnabled('notif_post_meal_check_ins', legacyKey: 'notif_meal_reminders')) {
      await cancel(NotificationIds.postMealCheckIn);
    }
  }

  Future<void> testNotification() async {
    await showNotification(id: 999, title: 'GutGood Test', body: 'This is a test notification to verify local notifications are working.', payload: 'test_notification');
  }

  Future<bool> _consumeNotificationSlot(DateTime date, String eventKey) async {
    final remoteBudget = _notificationBudgetService;
    if (remoteBudget != null) {
      final allowed = await remoteBudget.consumeNotificationSlot(date, eventKey);
      if (allowed != null) return allowed;
    }
    return _consumeLocalNotificationSlot(date, eventKey);
  }

  Future<void> _releaseNotificationSlot(DateTime date, String eventKey) async {
    await _notificationBudgetService?.releaseNotificationSlot(date, eventKey);
    await _releaseLocalNotificationSlot(date, eventKey);
  }

  Future<bool> _reservePostMealCheckIn(DateTime scheduledAt) async {
    final remoteBudget = _notificationBudgetService;
    if (remoteBudget != null) {
      final allowed = await remoteBudget.reservePostMealCheckIn(scheduledAt, await _getNotificationDeviceId());
      if (allowed != null) return allowed;
    }
    return _reserveLocalPostMealCheckIn(scheduledAt);
  }

  Future<void> _releasePostMealCheckInReservation() async {
    final remoteBudget = _notificationBudgetService;
    if (remoteBudget != null) {
      await remoteBudget.releasePostMealCheckInReservation(await _getNotificationDeviceId());
    }
    await _releaseLocalPostMealCheckInReservation();
  }

  Future<String> _getNotificationDeviceId() => _notificationDeviceIdFuture ??= _loadNotificationDeviceId();

  Future<String> _loadNotificationDeviceId() async {
    final savedId = _prefs.getString(_notificationDeviceIdKey);
    if (savedId != null && savedId.isNotEmpty) return savedId;
    final deviceId = const Uuid().v4();
    await _prefs.setString(_notificationDeviceIdKey, deviceId);
    return deviceId;
  }

  String _notificationDayKey(DateTime date) => '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> _readLocalNotificationBudget() {
    final raw = _prefs.getString(_notificationDailyBudgetKey);
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
    } catch (_) {
      return {};
    }
  }

  Map<String, dynamic> _localDayState(Map<String, dynamic> budget, String day) {
    final raw = budget[day];
    if (raw is! Map) return {'count': 0, 'events': <String>{}};
    final events = raw['events'] is List ? (raw['events'] as List).map((event) => event.toString()).toSet() : <String>{};
    final count = raw['count'] is num ? (raw['count'] as num).toInt() : events.length;
    return {'count': count > events.length ? count : events.length, 'events': events};
  }

  Future<void> _saveLocalNotificationBudget(Map<String, dynamic> budget) async {
    final keys = budget.keys.toList()..sort();
    while (keys.length > 4) {
      budget.remove(keys.removeAt(0));
    }
    await _prefs.setString(_notificationDailyBudgetKey, jsonEncode(budget));
  }

  Future<bool> _consumeLocalNotificationSlot(DateTime date, String eventKey) async {
    final day = _notificationDayKey(date);
    final budget = _readLocalNotificationBudget();
    final state = _localDayState(budget, day);
    final events = state['events'] as Set<String>;
    final count = state['count'] as int;
    final patternAlreadyNotified = events.any((event) => event.startsWith('pattern:') || event.startsWith('processed_food:'));
    if (eventKey == 'insight_summary' && (patternAlreadyNotified || _hasPendingLocalPostMealCheckIn(day))) return false;
    if (events.contains(eventKey) || count >= _dailyNotificationLimit) return false;
    events.add(eventKey);
    budget[day] = {'count': count + 1, 'events': events.toList()};
    await _saveLocalNotificationBudget(budget);
    return true;
  }

  Future<void> _releaseLocalNotificationSlot(DateTime date, String eventKey) async {
    final day = _notificationDayKey(date);
    final budget = _readLocalNotificationBudget();
    final state = _localDayState(budget, day);
    final events = state['events'] as Set<String>;
    if (!events.remove(eventKey)) return;
    if (events.isEmpty) {
      budget.remove(day);
    } else {
      budget[day] = {'count': events.length, 'events': events.toList()};
    }
    await _saveLocalNotificationBudget(budget);
  }

  Future<bool> _reserveLocalPostMealCheckIn(DateTime scheduledAt) async {
    final now = DateTime.now();
    final targetDay = _notificationDayKey(scheduledAt);
    final rawReservation = _prefs.getString(_localPostMealReservationKey);
    Map<String, dynamic>? reservation;
    if (rawReservation != null) {
      try {
        final decoded = jsonDecode(rawReservation);
        if (decoded is Map) reservation = Map<String, dynamic>.from(decoded);
      } catch (_) {
        reservation = null;
      }
    }

    final oldDay = reservation?['day']?.toString();
    final oldTime = reservation?['scheduledAtMillis'] is num ? DateTime.fromMillisecondsSinceEpoch((reservation!['scheduledAtMillis'] as num).toInt()) : null;
    final budget = _readLocalNotificationBudget();

    if (oldDay == targetDay && oldTime?.isAfter(now) == true) {
      await _prefs.setString(_localPostMealReservationKey, jsonEncode({'day': targetDay, 'scheduledAtMillis': scheduledAt.millisecondsSinceEpoch}));
      return true;
    }

    if (oldDay != null && oldTime?.isAfter(now) == true) {
      final oldState = _localDayState(budget, oldDay);
      final oldEvents = oldState['events'] as Set<String>;
      if (oldEvents.remove(_postMealEventKey)) {
        if (oldEvents.isEmpty) {
          budget.remove(oldDay);
        } else {
          budget[oldDay] = {'count': oldEvents.length, 'events': oldEvents.toList()};
        }
      }
    }

    final targetState = _localDayState(budget, targetDay);
    final targetEvents = targetState['events'] as Set<String>;
    if (targetEvents.contains(_postMealEventKey) || (targetState['count'] as int) >= 1) {
      await _saveLocalNotificationBudget(budget);
      await _prefs.remove(_localPostMealReservationKey);
      return false;
    }

    targetEvents.add(_postMealEventKey);
    budget[targetDay] = {'count': (targetState['count'] as int) + 1, 'events': targetEvents.toList()};
    await _saveLocalNotificationBudget(budget);
    await _prefs.setString(_localPostMealReservationKey, jsonEncode({'day': targetDay, 'scheduledAtMillis': scheduledAt.millisecondsSinceEpoch}));
    return true;
  }

  bool _hasPendingLocalPostMealCheckIn(String day) {
    final rawReservation = _prefs.getString(_localPostMealReservationKey);
    if (rawReservation == null) return false;
    try {
      final decoded = jsonDecode(rawReservation);
      if (decoded is! Map || decoded['day']?.toString() != day || decoded['scheduledAtMillis'] is! num) return false;
      final scheduledAt = DateTime.fromMillisecondsSinceEpoch((decoded['scheduledAtMillis'] as num).toInt());
      return scheduledAt.isAfter(DateTime.now());
    } catch (_) {
      return false;
    }
  }

  Future<void> _releaseLocalPostMealCheckInReservation() async {
    final rawReservation = _prefs.getString(_localPostMealReservationKey);
    if (rawReservation == null) return;
    try {
      final decoded = jsonDecode(rawReservation);
      if (decoded is Map) {
        final reservation = Map<String, dynamic>.from(decoded);
        final day = reservation['day']?.toString();
        final scheduledAtMillis = reservation['scheduledAtMillis'];
        final scheduledAt = scheduledAtMillis is num ? DateTime.fromMillisecondsSinceEpoch(scheduledAtMillis.toInt()) : null;
        if (day != null && scheduledAt?.isAfter(DateTime.now()) == true) {
          await _releaseLocalNotificationSlot(DateTime.parse('${day}T00:00:00'), _postMealEventKey);
        }
      }
    } catch (_) {
      // Clear malformed reservations so they cannot hold quota indefinitely.
    }
    await _prefs.remove(_localPostMealReservationKey);
  }
}
