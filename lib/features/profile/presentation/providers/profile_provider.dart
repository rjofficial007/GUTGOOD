import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/services/streak_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/auth/domain/repositories/auth_repository.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/crashlytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/gut_score_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_ids.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileNotifier with ChangeNotifier {
  ProfileNotifier(
    this._authRepository,
    this._firestoreService,
    this._historyFirestoreService,
    this._gutScoreFirestoreService,
    this._appStateService,
    this._notificationService,
    this._analyticsService,
    this._crashlyticsService,
    this._streakService, {
    required FirebaseAuth auth,
    required SharedPreferences prefs,
  }) : _auth = auth,
       _prefs = prefs {
    _initProfileStream();
    _appStateService.insightsData.addListener(_updateInsights);
    _appStateService.sessionReset.addListener(_onSessionReset);

    // 🟢 Reactive Data Loading: Restart stream whenever auth state changes (login/switch)
    _authSub = _authRepository.authStateChanges.listen((user) {
      if (user != null) {
        _initProfileStream();
      } else {
        _onSessionReset();
      }
    });
  }

  final AuthRepository _authRepository;
  final AuthFirestoreService _firestoreService;
  final HistoryFirestoreService _historyFirestoreService;
  final GutScoreFirestoreService _gutScoreFirestoreService;
  final AppStateService _appStateService;
  final NotificationService _notificationService;
  final AnalyticsService _analyticsService;
  final CrashlyticsService _crashlyticsService;
  final StreakService _streakService;
  final FirebaseAuth _auth;
  final SharedPreferences _prefs;

  UserProfile? _profile;
  int? _previousStreak;
  int _avgFoodScore = 0;
  GutScoreRecord? _latestScoreRecord;
  bool _isLoading = false;
  bool _isInitialized = false;
  bool _showStreakCelebration = false;
  bool _pendingStreakCelebration = false; // 🟢 Track if a celebration is queued
  StreamSubscription<UserProfile?>? _profileSub;
  StreamSubscription<int>? _avgScoreSub;
  StreamSubscription<GutScoreRecord?>? _gutScoreSub;
  StreamSubscription? _authSub;
  String? _dependentStreamsUid;
  Timer? _dayRolloverTimer;
  int _profileStreamGeneration = 0;

  void _initProfileStream() {
    final generation = ++_profileStreamGeneration;
    _profileSub?.cancel();
    _avgScoreSub?.cancel();
    _gutScoreSub?.cancel();
    _dependentStreamsUid = null;
    _latestScoreRecord = null;
    _startDayRolloverTimer();
    _isInitialized = false; // Reset initialization state during user switch
    _profile = null; // Clear stale profile data
    notifyListeners(); // 🟢 Notify immediately so UI can show fallback auth data

    final profileStream = _firestoreService.getUserMetadataStream(requireServerAcknowledgement: true);
    _profileSub = profileStream.asyncMap((profile) async {
      if (generation != _profileStreamGeneration || profile == null) return profile;

      // Wait for the local cache to reconcile before projecting streak values
      // into the profile shown by the UI.
      try {
        await _streakService.syncWithRemote(
          remoteStreak: profile.streak,
          remoteLongest: profile.longestStreak,
          remoteLastDate: profile.lastActivityDate,
        );
      } catch (e) {
        AppLogger.error('ProfileNotifier: Streak sync failed', error: e);
      }
      if (generation != _profileStreamGeneration) return profile;

      return profile.copyWith(
        streak: _streakService.currentStreak,
        longestStreak: _streakService.longestStreak,
        lastActivityDate: _streakService.lastActiveDate,
      );
    }).listen((profile) {
      if (generation != _profileStreamGeneration) return;
      _isInitialized = true;
      if (profile != null) {
        // The async stream transform above completed the cache sync first.
        final currentStreak = profile.streak;
        if (_previousStreak != null && currentStreak > _previousStreak!) {
          _pendingStreakCelebration = true;
          unawaited(_analyticsService.logEvent(name: 'streak_incremented', parameters: {'streak': currentStreak}));
          AppLogger.info('ProfileNotifier: Streak incremented! $currentStreak');
        }
        _previousStreak = currentStreak;

        // Manage the Streak Saver notification using the same local-date key.
        final today = _streakService.todayDateKey;
        if (_streakService.lastActiveDate == today) {
          _notificationService.cancel(NotificationIds.streakSaver);
        } else {
          _notificationService.scheduleStreakSaverReminder(currentStreak);
        }
      }

      _profile = profile;
      if (profile != null) _startDependentStreams();
      _updateInsights();
      _syncTimezoneOffset();
      notifyListeners();
    }, onError: (e) => AppLogger.error('ProfileNotifier: Stream error', error: e));
  }

  /// These subcollections are protected by `isOwnerWithProfile` rules, so
  /// wait until the root profile document exists before subscribing or
  /// refreshing the score. Firebase emits the auth change before the
  /// anonymous profile creation write has completed.
  void _startDependentStreams() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || _dependentStreamsUid == uid) return;
    _dependentStreamsUid = uid;

    _avgScoreSub = _historyFirestoreService.getAverageFoodScoreStream().listen((avg) {
      if (_avgFoodScore != avg) {
        _avgFoodScore = avg;
        notifyListeners();
      }
    }, onError: (e) => AppLogger.error('ProfileNotifier: Avg score stream error', error: e));
    _gutScoreSub = _gutScoreFirestoreService.watchLatestGutScore().listen((record) {
      _latestScoreRecord = record;
      notifyListeners();
    }, onError: (e) => AppLogger.error('ProfileNotifier: Gut score stream error', error: e));
    unawaited(_historyFirestoreService.refreshGutScore());
  }

  UserProfile? get profile => _profile;
  int get avgFoodScore => _avgFoodScore;
  GutScoreRecord? get latestScoreRecord => _latestScoreRecord;
  int get gutScore {
    final record = _latestScoreRecord;
    if (record?.hasAllTimeData == true) return record!.allTimeScore.clamp(0, 100).toInt();
    if (record != null && record.hasContinuityData && record.hasContinuityScore) {
      return record.continuityScore.clamp(0, 100).toInt();
    }

    // Older profile documents may already hold the last ongoing score while
    // their weekly record has no continuity fields yet. Keep that saved score
    // visible until the next refresh migrates the account to the all-time mean.
    final savedProfileScore = _profile?.gutScore ?? 0;
    if (savedProfileScore > 0) return savedProfileScore.clamp(0, 100).toInt();
    return (record?.gutScore ?? savedProfileScore).clamp(0, 100).toInt();
  }

  bool get hasGutScore {
    final record = _latestScoreRecord;
    if (record?.hasAllTimeData == true) return record!.hasAllTimeScore;
    if (record?.hasContinuityScore == true || record?.hasScore == true) return true;
    return (_profile?.gutScore ?? 0) > 0;
  }
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get showStreakCelebration => _showStreakCelebration;

  // Streak getters from localized service (offline-first)
  int get streak => _streakService.currentStreak;
  int get longestStreak => _streakService.longestStreak;
  String? get lastActivityDate => _streakService.lastActiveDate;
  Future<void> _syncTimezoneOffset() async {
    if (_profile == null) return;
    final currentOffset = DateTime.now().timeZoneOffset.inMinutes;
    if (_profile!.timezoneOffset != currentOffset) {
      try {
        final updatedProfile = _profile!.copyWith(timezoneOffset: currentOffset, updatedAt: DateTime.now());
        await _firestoreService.updateUserProfile(updatedProfile);
        AppLogger.info('ProfileNotifier: Updated timezoneOffset to $currentOffset');
      } catch (e) {
        AppLogger.error('ProfileNotifier: Failed to sync timezoneOffset', error: e);
      }
    }
  }

  void dismissStreakCelebration() {
    _showStreakCelebration = false;
    _pendingStreakCelebration = false;
    notifyListeners();
  }

  void triggerPendingCelebration() {
    if (_pendingStreakCelebration && !_showStreakCelebration) {
      _showStreakCelebration = true;
      _pendingStreakCelebration = false;
      notifyListeners();
      AppLogger.info('ProfileNotifier: Pending streak celebration triggered.');
    }
  }

  void _startDayRolloverTimer() {
    _dayRolloverTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final timeUntilMidnight = tomorrow.difference(now);

    _dayRolloverTimer = Timer(timeUntilMidnight + const Duration(seconds: 5), () {
      AppLogger.info('ProfileNotifier: Midnight rollover detected. Refreshing effective streak.');
      final profile = _profile;
      if (profile != null) {
        _profile = profile.copyWith(
          streak: _streakService.currentStreak,
          longestStreak: _streakService.longestStreak,
          lastActivityDate: _streakService.lastActiveDate,
        );
      }
      notifyListeners();
      unawaited(_historyFirestoreService.refreshGutScore());
      _startDayRolloverTimer();
    });
  }

  @override
  void dispose() {
    _profileStreamGeneration++;
    _profileSub?.cancel();
    _avgScoreSub?.cancel();
    _gutScoreSub?.cancel();
    _authSub?.cancel();
    _dayRolloverTimer?.cancel();
    _appStateService.insightsData.removeListener(_updateInsights);
    _appStateService.sessionReset.removeListener(_onSessionReset);
    super.dispose();
  }

  void _onSessionReset() {
    _profileStreamGeneration++;
    _profile = null;
    _previousStreak = null;
    _showStreakCelebration = false;
    _isInitialized = false;
    _profileSub?.cancel();
    _avgScoreSub?.cancel();
    _gutScoreSub?.cancel();
    _latestScoreRecord = null;
    notifyListeners();
  }

  void _updateInsights() {
    notifyListeners();
  }

  Future<void> updateCycleSync(bool enabled) async {
    if (_profile == null) return;

    await _analyticsService.logEvent(name: 'cycle_sync_toggled', parameters: {'enabled': enabled});
    final updatedProfile = _profile!.copyWith(cycleSyncEnabled: enabled, updatedAt: DateTime.now());

    await _firestoreService.updateUserProfile(updatedProfile);
    _profile = updatedProfile;
    notifyListeners();
    _appStateService.notifyProfileUpdated();
  }

  Future<void> dismissCyclePhaseCheckInForToday() async {
    final currentProfile = _profile;
    if (currentProfile == null || currentProfile.cyclePhase?.trim().isNotEmpty != true) return;

    final now = DateTime.now();
    final updatedProfile = currentProfile.copyWith(
      cyclePhaseCheckInDismissedAt: now,
      updatedAt: now,
    );
    await _firestoreService.updateUserProfile(updatedProfile);
    _profile = updatedProfile;
    notifyListeners();
  }

  Future<void> updateCyclePhase(String phase) async {
    final currentProfile = _profile;
    if (currentProfile == null) return;

    final now = DateTime.now();
    final updatedProfile = currentProfile.copyWith(cyclePhase: phase, cyclePhaseLastConfirmedAt: now, updatedAt: now);
    await _firestoreService.updateUserProfile(updatedProfile);
    _profile = updatedProfile;
    notifyListeners();
    _appStateService.notifyProfileUpdated();
  }

  Future<void> uploadProfilePicture(File file) async {
    _isLoading = true;
    notifyListeners();

    try {
      await _firestoreService.uploadProfilePicture(file);
      await _analyticsService.logEvent(name: 'profile_picture_updated');
    } catch (e, st) {
      AppLogger.error('Error uploading profile picture: $e');
      await _crashlyticsService.recordError(e, st, reason: 'Profile picture upload failed');
    }
    // Profile will be updated via stream

    _isLoading = false;
    notifyListeners();
  }

  Future<void> completeOnboarding({
    required List<String> goals,
    required List<String> sensitivities,
    required List<String> lifestyle,
    required bool cycleSyncEnabled,
    String? cyclePhase,
    String? displayName,
    bool markOnboarded = true,
  }) async {
    _isLoading = true;
    notifyListeners();

    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      AppLogger.warning('ProfileNotifier: Cannot complete onboarding, no active user session.');
      _isLoading = false;
      notifyListeners();
      return;
    }

    final uid = currentUser.uid;
    final isAnonymous = currentUser.isAnonymous;
    final email = currentUser.email;
    final finalDisplayName = displayName ?? currentUser.displayName ?? _profile?.displayName;

    // 1. Update Firebase Auth if name was provided during onboarding
    if (displayName != null && displayName.isNotEmpty && displayName != currentUser.displayName) {
      try {
        await _authRepository.updateDisplayName(displayName);
      } catch (e) {
        AppLogger.error('Error updating display name during onboarding: $e');
      }
    }

    final updatedProfile = (_profile ?? UserProfile(uid: uid, updatedAt: DateTime.now(), createdAt: DateTime.now())).copyWith(
      uid: uid,
      onboarded: markOnboarded,
      isAnonymous: isAnonymous,
      email: email,
      displayName: finalDisplayName,
      goals: goals,
      sensitivities: sensitivities,
      lifestyle: lifestyle,
      cycleSyncEnabled: cycleSyncEnabled,
      cyclePhase: cyclePhase,
      cyclePhaseLastConfirmedAt: cycleSyncEnabled && cyclePhase?.trim().isNotEmpty == true ? DateTime.now() : null,
      updatedAt: DateTime.now(),
    );

    // A missing Firestore profile means an earlier auth-time create failed.
    // Create the root now and let failures stop onboarding; otherwise later
    // child-collection writes can leave an italicized, data-less parent.
    if (_profile == null) {
      await _firestoreService.saveUserProfile(updatedProfile);
    } else {
      await _firestoreService.updateUserProfile(updatedProfile);
    }
    _profile = updatedProfile; // 🟢 Optimistic update to ensure downstream calls (like markOnboardingComplete) have fresh data.
    _appStateService.notifyProfileUpdated();

    // Analytics must not delay completion of onboarding; profile persistence is
    // the required operation, while this event can be delivered in background.
    unawaited(() async {
      try {
        await _analyticsService.logEvent(
          name: 'onboarding_completed',
          parameters: {
            'goals_count': goals.length,
            'sensitivities_count': sensitivities.length,
            'lifestyle_count': lifestyle.length,
            'cycle_sync_enabled': cycleSyncEnabled,
          },
        );
      } catch (error, stackTrace) {
        AppLogger.warning(
          'ProfileNotifier: Failed to log onboarding completion analytics.',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }());

    if (markOnboarded) {
      await _prefs.setBool('onboarded', true);
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> markOnboardingComplete() async {
    if (_profile == null) return;

    final updatedProfile = _profile!.copyWith(onboarded: true, updatedAt: DateTime.now());
    await _firestoreService.updateUserProfile(updatedProfile);
    _profile = updatedProfile; // 🟢 Optimistic update

    await _prefs.setBool('onboarded', true);

    notifyListeners();
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    await _firestoreService.updateUserProfile(profile);
    _profile = profile;
    notifyListeners();
    _appStateService.notifyProfileUpdated();
  }

  Future<void> updateDisplayName(String name) async {
    if (_profile == null) return;
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Update Firebase Auth
      await _authRepository.updateDisplayName(name);

      // 2. Update Firestore
      final updatedProfile = _profile!.copyWith(displayName: name, updatedAt: DateTime.now());
      await _firestoreService.updateUserProfile(updatedProfile);
    } catch (e) {
      AppLogger.error('Error updating display name: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() async {
    _initProfileStream();
  }
}
