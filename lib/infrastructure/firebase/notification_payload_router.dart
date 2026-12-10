import 'dart:convert';

import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/router/notification_navigation_port.dart';
import 'package:gutgood/core/utils/logger_service.dart';

/// Maps notification payloads to app-owned destinations without coupling the
/// notification service to a concrete router implementation.
class NotificationPayloadRouter {
  NotificationPayloadRouter({required NotificationNavigationPort navigation}) : _navigation = navigation;

  final NotificationNavigationPort _navigation;

  void handle(String? payload) {
    if (payload == null) return;
    AppLogger.notifs('Handling tap for payload: $payload');

    var type = payload;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        final parsedPayload = NotificationPayload.fromMap(Map<String, dynamic>.from(decoded));
        type = parsedPayload.type;
        if (type == 'pattern_alert') {
          final details = parsedPayload.details;
          if (details != null && details.isNotEmpty) {
            final encoded = base64UrlEncode(utf8.encode(jsonEncode(details))).replaceAll('=', '');
            _navigation.push(AppRoutes.insightDetailsFromNotification(encoded));
          } else {
            _navigation.push(AppRoutes.insights);
          }
          return;
        }
      }
    } on FormatException {
      // Older app notifications use the plain string payload format.
    } catch (error) {
      AppLogger.warning('NotificationService: Could not decode notification payload', error: error);
    }

    if (type == 'symptom_check' || type == 'daily_reminder' || type == 'streak_saver') {
      _navigation.push(AppRoutes.chat);
    } else if (type.startsWith('meal_reminder_') || type == 'no_meal_logged') {
      _navigation.push(AppRoutes.chat);
    } else if (type == 'insight_generated' || type == 'insight_summary' || type == 'weekly_summary' || type == 'pattern_alert') {
      _navigation.push(AppRoutes.insights);
    } else if (type == 'scan_reminder' || type == 'restaurant_reminder') {
      _navigation.push(AppRoutes.chat);
    } else if (type == 'health_alert' || type == 'processed_food') {
      _navigation.push(AppRoutes.notificationArchive);
    } else {
      AppLogger.warning('NotificationService: Unknown payload type tapped: $type');
      _navigation.push(AppRoutes.chat);
    }
  }
}
