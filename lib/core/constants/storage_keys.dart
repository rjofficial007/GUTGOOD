class StorageKeys {
  const StorageKeys._();

  static const String loginEmail = 'login_email';
  static const String loginDisplayName = 'login_display_name';
  static const String isPremium = 'is_premium';
  static const String premiumDebugOverride = 'premium_debug_override';
  static const String onboarded = 'onboarded';
  static const String onboardedUid = 'onboarded_uid';
  static const String userGoals = 'user_goals';
  static const String userSensitivities = 'user_sensitivities';
  static const String userLifestyle = 'user_lifestyle';
  static const String cycleSyncEnabled = 'cycle_sync_enabled';
  static const String cyclePhase = 'cycle_phase';
  static const String aiCommStyle = 'ai_comm_style';
  static const String chatDraft = 'chat_draft';
  static const String pendingMergeAnonUid = 'pending_merge_anon_uid';
  static const String pendingMergeProvider = 'pending_merge_provider';
  static const String lastFirebaseSync = 'last_firebase_sync_';
  static const String foodImageThumbCache = 'food_image_thumb_cache_v1';
  static const String foodImageUrlCache = 'food_image_url_cache_v1';
  static const String streakCurrent = 'streak_current';
  static const String streakLongest = 'streak_longest';
  static const String streakLastActiveDate = 'streak_last_active_date';
  static const String themeMode = 'theme_mode';

  static const String profileDisplayNamePrefix = 'profile_display_name_';
  static const String profileGoalsPrefix = 'profile_goals_';
  static const String profileSensitivitiesPrefix = 'profile_sensitivities_';
  static const String profileLifestylePrefix = 'profile_lifestyle_';
  static const String profileCycleSyncPrefix = 'profile_cycle_sync_';
  static const String profileCyclePhasePrefix = 'profile_cycle_phase_';

  static String profileDisplayName(String uid) => '$profileDisplayNamePrefix$uid';
  static String profileGoals(String uid) => '$profileGoalsPrefix$uid';
  static String profileSensitivities(String uid) => '$profileSensitivitiesPrefix$uid';
  static String profileLifestyle(String uid) => '$profileLifestylePrefix$uid';
  static String profileCycleSync(String uid) => '$profileCycleSyncPrefix$uid';
  static String profileCyclePhase(String uid) => '$profileCyclePhasePrefix$uid';
}
