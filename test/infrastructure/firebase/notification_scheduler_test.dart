import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_ids.dart';
import 'package:gutgood/infrastructure/firebase/notification_scheduler.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class _MockNotifications extends Mock implements FlutterLocalNotificationsPlugin {}

class _MockHistory extends Mock implements HistoryFirestoreService {}

void main() {
  late _MockNotifications notifications;
  late _MockHistory history;
  late SharedPreferences prefs;
  late NotificationScheduler scheduler;

  setUpAll(() {
    registerFallbackValue(tz.TZDateTime.utc(2025));
    registerFallbackValue(const NotificationDetails());
    registerFallbackValue(AndroidScheduleMode.exact);
    registerFallbackValue(DateTimeComponents.time);
  });

  setUp(() async {
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Etc/UTC'));
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    notifications = _MockNotifications();
    history = _MockHistory();
    when(() => notifications.cancel(id: any(named: 'id'))).thenAnswer((_) async {});
    when(() => notifications.cancelAll()).thenAnswer((_) async {});
    when(
      () => notifications.zonedSchedule(
        id: any(named: 'id'),
        scheduledDate: any(named: 'scheduledDate'),
        notificationDetails: any(named: 'notificationDetails'),
        androidScheduleMode: any(named: 'androidScheduleMode'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        payload: any(named: 'payload'),
        matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
      ),
    ).thenAnswer((_) async {});
    scheduler = NotificationScheduler(notifications: notifications, historyFirestoreService: history, prefs: prefs);
  });

  group('NotificationScheduler', () {
    test('disabled meal reminders cancel the requested meal notification', () async {
      await prefs.setBool('notif_meal_reminders', false);

      await scheduler.scheduleBreakfastReminder(8, 0);

      verify(() => notifications.cancel(id: NotificationIds.breakfastReminder)).called(1);
      verifyNever(
        () => notifications.zonedSchedule(
          id: any(named: 'id'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          payload: any(named: 'payload'),
          matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
        ),
      );
    });

    test('disabled meal reminders also suppress the post-meal check-in', () async {
      await prefs.setBool('notif_meal_reminders', false);

      await scheduler.schedulePostMealCheckIn();

      verify(() => notifications.cancel(id: NotificationIds.postMealCheckIn)).called(1);
      verifyNever(
        () => notifications.zonedSchedule(
          id: any(named: 'id'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          payload: any(named: 'payload'),
          matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
        ),
      );
    });

    test('disabled insight updates do not show a notification', () async {
      await prefs.setBool('notif_insight_updates', false);

      await scheduler.showInsightGeneratedNotification();

      verifyNever(
        () => notifications.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      );
    });

    test('insight summary notifications use the summary payload and identifier', () async {
      when(
        () => notifications.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      await scheduler.showInsightSummaryNotification();

      verify(
        () => notifications.show(
          id: NotificationIds.insightSummary,
          title: 'GutGood',
          body: 'Your food has a story. Your latest food patterns are ready.',
          notificationDetails: any(named: 'notificationDetails'),
          payload: 'insight_summary',
        ),
      ).called(1);
    });

    test('local insight notifications stop at two per day', () async {
      when(
        () => notifications.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      const testArgs = NoticingDetailArgs(
        summary: InsightSummary(id: 'test', title: 'Test', description: 'Test', type: 'pattern'),
      );
      await scheduler.showPatternAlert(body: 'First pattern', details: testArgs, notificationKey: 'pattern-1');
      await scheduler.showPatternAlert(body: 'Second pattern', details: testArgs, notificationKey: 'pattern-2');

      await expectLater(scheduler.showInsightSummaryNotification(), throwsA(isA<StateError>()));

      verify(
        () => notifications.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).called(2);
    });

    test('no-meal reminder is canceled when its preference is disabled', () async {
      await prefs.setBool('notif_no_meal_logged', false);

      await scheduler.scheduleNoMealLoggedReminder();

      verify(() => notifications.cancel(id: NotificationIds.noMealLogged)).called(1);
      verify(() => notifications.cancel(id: NotificationIds.noMealLoggedWindowBase)).called(1);
      verifyNever(
        () => notifications.zonedSchedule(
          id: any(named: 'id'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          payload: any(named: 'payload'),
          matchDateTimeComponents: any(named: 'matchDateTimeComponents'),
        ),
      );
      verifyNever(() => history.getMealLogsCountSince(any()));
    });

    test('scheduleNoMealLoggedReminder cancels legacy no-meal reminder IDs', () async {
      await scheduler.scheduleNoMealLoggedReminder();

      verify(() => notifications.cancel(id: NotificationIds.noMealLogged)).called(1);
      verify(() => notifications.cancel(id: NotificationIds.noMealLoggedWindowBase)).called(1);
    });
  });
}
