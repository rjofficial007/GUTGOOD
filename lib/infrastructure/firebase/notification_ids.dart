/// Stable local notification identifiers shared by scheduling and app flows.
class NotificationIds {
  const NotificationIds._();

  static const int postMealCheckIn = 100;
  static const int breakfastReminder = 101;
  static const int lunchReminder = 102;
  static const int dinnerReminder = 103;
  static const int noMealLogged = 104;
  static const int dailyReminder = 105;
  static const int scanReminder = 106;
  static const int restaurantReminder = 107;
  static const int insightGenerated = 108;
  // Kept to cancel the weekly recap notification created by older app versions.
  static const int legacyWeeklySummary = 109;
  static const int streakSaver = 110;
  static const int patternAlert = 111;
  static const int insightSummary = 112;
  // Pattern events use stable unique IDs so alerts can coexist in the tray.
  static const int patternAlertBase = 3000;
  static const int patternAlertIdRange = 2147480648;
  static const int firebaseForeground = 1000;
  static const int noMealLoggedWindowBase = 2000;
  static const int noMealLoggedWindowDays = 30;
}
