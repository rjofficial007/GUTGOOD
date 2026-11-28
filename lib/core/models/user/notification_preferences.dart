import 'package:equatable/equatable.dart';
import 'package:gutgood/core/utils/model_utils.dart';

class NotificationPreferences extends Equatable {
  const NotificationPreferences({
    this.enableAll = true,
    this.patternAlerts = true,
    this.postMealCheckIns = true,
    this.insightSummaries = true,
  });

  factory NotificationPreferences.fromMap(Map<String, dynamic> map) {
    final legacyInsights = ModelUtils.parseBool(map['insightUpdates'], defaultValue: true);
    return NotificationPreferences(
      enableAll: ModelUtils.parseBool(map['enableAll'], defaultValue: true),
      patternAlerts: ModelUtils.parseBool(map['patternAlerts'], defaultValue: legacyInsights),
      postMealCheckIns: ModelUtils.parseBool(
        map['postMealCheckIns'],
        defaultValue: ModelUtils.parseBool(map['mealReminders'], defaultValue: true),
      ),
      insightSummaries: ModelUtils.parseBool(map['insightSummaries'], defaultValue: legacyInsights),
    );
  }

  final bool enableAll;
  final bool patternAlerts;
  final bool postMealCheckIns;
  final bool insightSummaries;

  NotificationPreferences copyWith({
    bool? enableAll,
    bool? patternAlerts,
    bool? postMealCheckIns,
    bool? insightSummaries,
  }) => NotificationPreferences(
    enableAll: enableAll ?? this.enableAll,
    patternAlerts: patternAlerts ?? this.patternAlerts,
    postMealCheckIns: postMealCheckIns ?? this.postMealCheckIns,
    insightSummaries: insightSummaries ?? this.insightSummaries,
  );

  Map<String, dynamic> toMap() => {
    'enableAll': enableAll ? 1 : 0,
    'patternAlerts': patternAlerts ? 1 : 0,
    'postMealCheckIns': postMealCheckIns ? 1 : 0,
    'insightSummaries': insightSummaries ? 1 : 0,
    // Keep legacy clients from re-arming clock-based reminders.
    'mealReminders': 0,
    'noMealLoggedReminder': 0,
    'dailyReminder': 0,
    'insightUpdates': 0,
  };

  @override
  List<Object?> get props => [enableAll, patternAlerts, postMealCheckIns, insightSummaries];
}
