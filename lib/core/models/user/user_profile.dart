import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:gutgood/core/models/user/ai_preferences.dart';
import 'package:gutgood/core/models/user/notification_preferences.dart';
import 'package:gutgood/core/utils/date_time_utils.dart';
import 'package:gutgood/core/utils/model_utils.dart';

/// Represents the central user identity and health profile in GutGood.
///
/// This model synchronizes between Firebase Auth, Firestore, and local cache state.
/// It tracks personalization factors (goals, sensitivities, lifestyle) which
/// drive the AI insight generation engine.
class UserProfile extends Equatable {
  const UserProfile({
    required this.uid,
    this.onboarded = false,
    this.isPremium = false,
    this.isAnonymous = true,
    this.displayName,
    this.email,
    this.photoUrl,
    this.authProvider,
    this.goals = const [],
    this.sensitivities = const [],
    this.lifestyle = const [],
    this.cycleSyncEnabled = false,
    this.cyclePhase,
    this.cyclePhaseLastConfirmedAt,
    this.cyclePhaseCheckInDismissedAt,
    this.insightsDisabled = false,
    this.notificationPreferences = const NotificationPreferences(),
    this.aiPreferences = const AiPreferences(),
    this.chatSummary,
    this.gutScore = 0,
    this.streak = 0,
    this.longestStreak = 0,
    this.lastActivityDate,
    this.timezoneOffset,
    this.subscriptionStatus = 'free',
    required this.updatedAt,
    required this.createdAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? uid}) {
    final rawNotif = map['notificationPreferences'];
    final notifMap = rawNotif is String ? jsonDecode(rawNotif) : (rawNotif is Map ? Map<String, dynamic>.from(rawNotif) : <String, dynamic>{});
    final notifPrefs = NotificationPreferences.fromMap(notifMap);

    final rawAi = map['aiPreferences'];
    final aiMap = rawAi is String ? jsonDecode(rawAi) : (rawAi is Map ? Map<String, dynamic>.from(rawAi) : <String, dynamic>{});
    final aiPrefs = AiPreferences.fromMap(aiMap);

    return UserProfile(
      uid: uid ?? map['uid'] ?? '',
      onboarded: ModelUtils.parseBool(map['onboarded']),
      isPremium: ModelUtils.parseBool(map['isPremium']),
      isAnonymous: ModelUtils.parseBool(map['isAnonymous']),
      displayName: map['displayName'],
      email: map['email'],
      photoUrl: map['photoUrl'],
      authProvider: map['authProvider'],
      goals: map['goals'] is String ? List<String>.from(jsonDecode(map['goals'])) : List<String>.from(map['goals'] ?? []),
      sensitivities: map['sensitivities'] is String ? List<String>.from(jsonDecode(map['sensitivities'])) : List<String>.from(map['sensitivities'] ?? []),
      lifestyle: map['lifestyle'] is String ? List<String>.from(jsonDecode(map['lifestyle'])) : List<String>.from(map['lifestyle'] ?? []),
      cycleSyncEnabled: ModelUtils.parseBool(map['cycleSyncEnabled']),
      cyclePhase: map['cyclePhase'],
      cyclePhaseLastConfirmedAt: map['cyclePhaseLastConfirmedAt'] == null ? null : DateTimeUtils.parse(map['cyclePhaseLastConfirmedAt']),
      cyclePhaseCheckInDismissedAt: map['cyclePhaseCheckInDismissedAt'] == null ? null : DateTimeUtils.parse(map['cyclePhaseCheckInDismissedAt']),
      insightsDisabled: ModelUtils.parseBool(map['insightsDisabled']),
      notificationPreferences: notifPrefs,
      aiPreferences: aiPrefs,
      chatSummary: map['chatSummary'],
      gutScore: map['gutScore'] ?? 0,
      streak: map['streak'] ?? 0,
      longestStreak: map['longestStreak'] ?? 0,
      lastActivityDate: map['lastActivityDate'],
      timezoneOffset: map['timezoneOffset'] as int?,
      subscriptionStatus: map['subscriptionStatus'] ?? 'free',
      updatedAt: DateTimeUtils.parse(map['updatedAt']),
      createdAt: DateTimeUtils.parse(map['createdAt']),
    );
  }

  /// Unique identifier from Firebase Auth.
  final String uid;

  /// Whether the user has completed the onboarding flow.
  final bool onboarded;

  /// Whether the user has an active premium subscription.
  final bool isPremium;

  /// Whether the session is an anonymous guest session.
  final bool isAnonymous;

  /// The user's chosen display name or "Guest".
  final String? displayName;

  /// The user's authenticated email address.
  final String? email;

  /// URL to the user's profile picture in Firebase Storage.
  final String? photoUrl;

  /// The provider used for authentication (google.com, apple.com, password).
  final String? authProvider;

  /// List of health goals (e.g., "Better Energy", "Less Bloating").
  final List<String> goals;

  /// List of identified food sensitivities (e.g., "Dairy", "Gluten").
  final List<String> sensitivities;

  /// List of current lifestyle factors (e.g., "High Stress", "Gym").
  final List<String> lifestyle;

  /// Whether hormonal cycle synchronization is enabled (for female users).
  final bool cycleSyncEnabled;

  /// The current phase of the hormonal cycle if [cycleSyncEnabled] is true.
  final String? cyclePhase;

  /// When the user last selected or changed their current cycle phase.
  final DateTime? cyclePhaseLastConfirmedAt;

  /// When the user last snoozed a due phase check-in for the current day.
  final DateTime? cyclePhaseCheckInDismissedAt;

  /// C-4: per-user kill switch for server insight generation (scheduled runs
  /// and manual refresh both honor it). False/absent = enabled.
  final bool insightsDisabled;

  /// User-defined notification settings.
  final NotificationPreferences notificationPreferences;

  /// Strongly-typed getter for notification preferences.
  NotificationPreferences get notifPrefs => notificationPreferences;

  /// Raw map getter for legacy/Firestore compatibility.
  Map<String, dynamic> get notificationPreferencesMap => notificationPreferences.toMap();

  /// User-controlled AI response preferences (detail level, tone, standing
  /// notes). Synced to Firestore so the aiProxy Cloud Function can inject
  /// them into every AI prompt server-side.
  final AiPreferences aiPreferences;

  /// Strongly-typed getter for AI response preferences.
  AiPreferences get aiPrefs => aiPreferences;

  /// Raw map getter for legacy/Firestore compatibility.
  Map<String, dynamic> get aiPreferencesMap => aiPreferences.toMap();

  /// A short AI-generated summary of the user's recent chat history.
  final String? chatSummary;

  /// Current aggregate gut health score (0-100).
  final int gutScore;

  /// Current daily check-in streak.
  final int streak;

  /// All-time longest streak achieved by the user.
  final int longestStreak;

  /// The last date (YYYY-MM-DD) the user was active.
  final String? lastActivityDate;

  /// The user's local timezone offset in minutes.
  final int? timezoneOffset;

  /// Subscription tier identifier.
  final String subscriptionStatus;

  /// Last local or remote modification timestamp.
  final DateTime updatedAt;

  /// Account creation timestamp.
  final DateTime createdAt;

  UserProfile copyWith({
    String? uid,
    bool? onboarded,
    bool? isPremium,
    bool? isAnonymous,
    String? displayName,
    String? email,
    String? photoUrl,
    String? authProvider,
    List<String>? goals,
    List<String>? sensitivities,
    List<String>? lifestyle,
    bool? cycleSyncEnabled,
    String? cyclePhase,
    DateTime? cyclePhaseLastConfirmedAt,
    DateTime? cyclePhaseCheckInDismissedAt,
    bool? insightsDisabled,
    Object? notificationPreferences,
    Object? aiPreferences,
    String? chatSummary,
    int? gutScore,
    int? streak,
    int? longestStreak,
    String? lastActivityDate,
    int? timezoneOffset,
    String? subscriptionStatus,
    DateTime? updatedAt,
    DateTime? createdAt,
  }) {
    NotificationPreferences parsedNotif;
    if (notificationPreferences is NotificationPreferences) {
      parsedNotif = notificationPreferences;
    } else if (notificationPreferences is Map<String, dynamic>) {
      parsedNotif = NotificationPreferences.fromMap(notificationPreferences);
    } else if (notificationPreferences is Map) {
      parsedNotif = NotificationPreferences.fromMap(Map<String, dynamic>.from(notificationPreferences));
    } else {
      parsedNotif = this.notificationPreferences;
    }

    AiPreferences parsedAi;
    if (aiPreferences is AiPreferences) {
      parsedAi = aiPreferences;
    } else if (aiPreferences is Map<String, dynamic>) {
      parsedAi = AiPreferences.fromMap(aiPreferences);
    } else if (aiPreferences is Map) {
      parsedAi = AiPreferences.fromMap(Map<String, dynamic>.from(aiPreferences));
    } else {
      parsedAi = this.aiPreferences;
    }

    return UserProfile(
      uid: uid ?? this.uid,
      onboarded: onboarded ?? this.onboarded,
      isPremium: isPremium ?? this.isPremium,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      authProvider: authProvider ?? this.authProvider,
      goals: goals ?? this.goals,
      sensitivities: sensitivities ?? this.sensitivities,
      lifestyle: lifestyle ?? this.lifestyle,
      cycleSyncEnabled: cycleSyncEnabled ?? this.cycleSyncEnabled,
      cyclePhase: cyclePhase ?? this.cyclePhase,
      cyclePhaseLastConfirmedAt: cyclePhaseLastConfirmedAt ?? this.cyclePhaseLastConfirmedAt,
      cyclePhaseCheckInDismissedAt: cyclePhaseCheckInDismissedAt ?? this.cyclePhaseCheckInDismissedAt,
      insightsDisabled: insightsDisabled ?? this.insightsDisabled,
      notificationPreferences: parsedNotif,
      aiPreferences: parsedAi,
      chatSummary: chatSummary ?? this.chatSummary,
      gutScore: gutScore ?? this.gutScore,
      streak: streak ?? this.streak,
      longestStreak: longestStreak ?? this.longestStreak,
      lastActivityDate: lastActivityDate ?? this.lastActivityDate,
      timezoneOffset: timezoneOffset ?? this.timezoneOffset,
      subscriptionStatus: subscriptionStatus ?? this.subscriptionStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'onboarded': onboarded,
    'isPremium': isPremium,
    'isAnonymous': isAnonymous,
    'displayName': displayName,
    'email': email,
    'photoUrl': photoUrl,
    'authProvider': authProvider,
    'goals': goals,
    'sensitivities': sensitivities,
    'lifestyle': lifestyle,
    'cycleSyncEnabled': cycleSyncEnabled,
    'cyclePhase': cyclePhase,
    'cyclePhaseLastConfirmedAt': DateTimeUtils.toNullableTimestamp(cyclePhaseLastConfirmedAt),
    'cyclePhaseCheckInDismissedAt': DateTimeUtils.toNullableTimestamp(cyclePhaseCheckInDismissedAt),
    'insightsDisabled': insightsDisabled,
    'notificationPreferences': notificationPreferences.toMap(),
    'aiPreferences': aiPreferences.toMap(),
    'chatSummary': chatSummary,
    'gutScore': gutScore,
    'streak': streak,
    'longestStreak': longestStreak,
    'lastActivityDate': lastActivityDate,
    'timezoneOffset': timezoneOffset,
    'subscriptionStatus': subscriptionStatus,
    'updatedAt': DateTimeUtils.toTimestamp(updatedAt),
    'createdAt': DateTimeUtils.toTimestamp(createdAt),
  };

  @override
  List<Object?> get props => [
    uid,
    onboarded,
    isPremium,
    isAnonymous,
    goals,
    sensitivities,
    lifestyle,
    cycleSyncEnabled,
    cyclePhase,
    cyclePhaseLastConfirmedAt,
    cyclePhaseCheckInDismissedAt,
    aiPreferences,
    chatSummary,
    gutScore,
    streak,
    longestStreak,
    lastActivityDate,
    timezoneOffset,
  ];
}
