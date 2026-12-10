import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/constants/storage_keys.dart';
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
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileNotifier with ChangeNotifier {
  ProfileNotifier(
    this._authRepository,
    this._firestoreService,
    this._historyFirestoreService,
    this._gutScoreFirestoreService,
    this._appStateService,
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
  String? _activeUid;
  Timer? _dayRolloverTimer;
  int _profileStreamGeneration = 0;

  void _initProfileStream() {
    final uid = _auth.currentUser?.uid;
    if (_activeUid != uid) {
      _activeUid = uid;
      _previousStreak = null;
      _avgFoodScore = 0;
      _latestScoreRecord = null;
      _showStreakCelebration = false;
      _pendingStreakCelebration = false;
    }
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
    _profileSub = profileStream
        .asyncMap((profile) async {
          if (generation != _profileStreamGeneration || profile == null) return profile;

          // Wait for the local cache to reconcile before projecting streak values
          // into the profile shown by the UI.
          try {
            await _streakService.syncWithRemote(remoteStreak: profile.streak, remoteLongest: profile.longestStreak, remoteLastDate: profile.lastActivityDate);
          } catch (e) {
            AppLogger.error('ProfileNotifier: Streak sync failed', error: e);
          }
          if (generation != _profileStreamGeneration) return profile;

          return profile.copyWith(streak: _streakService.currentStreak, longestStreak: _streakService.longestStreak, lastActivityDate: _streakService.lastActiveDate);
        })
        .listen((profile) {
          if (generation != _profileStreamGeneration) return;
          _profile = profile;
          _isInitialized = true;
          if (profile != null) {
            unawaited(_saveOnboardingState(profile.uid, profile.onboarded));
            unawaited(_savePersonalizationCache(profile));
            // The async stream transform above completed the cache sync first.
            final currentStreak = profile.streak;
            if (_previousStreak != null && currentStreak > _previousStreak!) {
              _pendingStreakCelebration = true;
              unawaited(_analyticsService.logEvent(name: 'streak_incremented', parameters: {'streak': currentStreak}));
              AppLogger.info('ProfileNotifier: Streak incremented! $currentStreak');
            }
            _previousStreak = currentStreak;
          }
          AppLogger.auth('PROFILE_STREAM: event -> uid=${profile?.uid}, onboarded=${profile?.onboarded}, isInitialized=$_isInitialized, generation=$generation');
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
    final generation = _profileStreamGeneration;

    _avgScoreSub = _historyFirestoreService.getAverageFoodScoreStream().listen((avg) {
      if (generation != _profileStreamGeneration || _auth.currentUser?.uid != uid) return;
      if (_avgFoodScore != avg) {
        _avgFoodScore = avg;
        notifyListeners();
      }
    }, onError: (e) => AppLogger.error('ProfileNotifier: Avg score stream error', error: e));
    _gutScoreSub = _gutScoreFirestoreService.watchLatestGutScore().listen((record) {
      if (generation != _profileStreamGeneration || _auth.currentUser?.uid != uid) return;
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
    final profile = _profile;
    if (profile == null || _auth.currentUser?.uid != profile.uid) return;
    final currentOffset = DateTime.now().timeZoneOffset.inMinutes;
    if (profile.timezoneOffset != currentOffset) {
      try {
        await _firestoreService.updateTimezoneOffset(uid: profile.uid, timezoneOffset: currentOffset);
        if (_auth.currentUser?.uid != profile.uid || _profile?.uid != profile.uid) return;
        _profile = profile.copyWith(timezoneOffset: currentOffset, updatedAt: DateTime.now());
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
        _profile = profile.copyWith(streak: _streakService.currentStreak, longestStreak: _streakService.longestStreak, lastActivityDate: _streakService.lastActiveDate);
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
    if (_auth.currentUser != null && !_appStateService.isLoggingOut.value) {
      _initProfileStream();
      return;
    }

    _profileStreamGeneration++;
    _activeUid = null;
    _profile = null;
    _previousStreak = null;
    _avgFoodScore = 0;
    _dependentStreamsUid = null;
    _showStreakCelebration = false;
    _pendingStreakCelebration = false;
    _isInitialized = false;
    _dayRolloverTimer?.cancel();
    _profileSub?.cancel();
    _avgScoreSub?.cancel();
    _gutScoreSub?.cancel();
    _latestScoreRecord = null;
    unawaited(_prefs.remove(StorageKeys.onboarded));
    unawaited(_prefs.remove(StorageKeys.onboardedUid));
    notifyListeners();
  }

  Future<void> _saveOnboardingState(String uid, bool onboarded) async {
    await _prefs.setString(StorageKeys.onboardedUid, uid);
    await _prefs.setBool(StorageKeys.onboarded, onboarded);
  }

  Future<void> _savePersonalizationCache(UserProfile profile) async {
    try {
      await _prefs.setStringList(StorageKeys.profileGoals(profile.uid), profile.goals);
      await _prefs.setStringList(StorageKeys.profileSensitivities(profile.uid), profile.sensitivities);
      await _prefs.setStringList(StorageKeys.profileLifestyle(profile.uid), profile.lifestyle);
      await _prefs.setBool(StorageKeys.profileCycleSync(profile.uid), profile.cycleSyncEnabled);
      final phase = profile.cyclePhase;
      if (phase == null || phase.isEmpty) {
        await _prefs.remove(StorageKeys.profileCyclePhase(profile.uid));
      } else {
        await _prefs.setString(StorageKeys.profileCyclePhase(profile.uid), phase);
      }
    } catch (error, stackTrace) {
      AppLogger.warning('ProfileNotifier: Could not cache personalization settings.', error: error, stackTrace: stackTrace);
    }
  }

  void _updateInsights() {
    notifyListeners();
  }

  Future<void> updateCycleSync(bool enabled) async {
    final profile = _profile;
    if (profile == null || _auth.currentUser?.uid != profile.uid) return;
    unawaited(() async {
      try {
        await _analyticsService.logEvent(name: 'cycle_sync_toggled', parameters: {'enabled': enabled});
      } catch (error, stackTrace) {
        AppLogger.warning('ProfileNotifier: Failed to log cycle sync change.', error: error, stackTrace: stackTrace);
      }
    }());

    final now = DateTime.now();
    final isNewCycleSync = enabled && (profile.cyclePhase?.trim().isEmpty ?? true);
    final effectivePhase = isNewCycleSync ? AppStrings.phaseMenstrual : profile.cyclePhase;

    final updateData = <String, dynamic>{'cycleSyncEnabled': enabled, if (isNewCycleSync) 'cyclePhase': effectivePhase, if (isNewCycleSync) 'cyclePhaseLastConfirmedAt': now};

    try {
      await _firestoreService.updateProfileFields(uid: profile.uid, data: updateData);
    } catch (error, stackTrace) {
      AppLogger.error('ProfileNotifier: Failed to save cycle sync preference.', error: error, stackTrace: stackTrace);
      return;
    }
    if (_auth.currentUser?.uid != profile.uid) return;
    final updatedProfile = profile.copyWith(cycleSyncEnabled: enabled, cyclePhase: effectivePhase, cyclePhaseLastConfirmedAt: isNewCycleSync ? now : profile.cyclePhaseLastConfirmedAt, updatedAt: now);
    _profile = updatedProfile;
    unawaited(_savePersonalizationCache(updatedProfile));
    notifyListeners();
    _appStateService.notifyProfileUpdated();
  }

  Future<void> dismissCyclePhaseCheckInForToday() async {
    final currentProfile = _profile;
    if (currentProfile == null || _auth.currentUser?.uid != currentProfile.uid || currentProfile.cyclePhase?.trim().isNotEmpty != true) return;

    final now = DateTime.now();
    final updatedProfile = currentProfile.copyWith(cyclePhaseCheckInDismissedAt: now, updatedAt: now);
    await _firestoreService.updateProfileFields(uid: currentProfile.uid, data: {'cyclePhaseCheckInDismissedAt': now});
    if (_auth.currentUser?.uid != currentProfile.uid) return;
    _profile = updatedProfile;
    unawaited(_savePersonalizationCache(updatedProfile));
    notifyListeners();
  }

  Future<void> updateCyclePhase(String phase) async {
    final currentProfile = _profile;
    if (currentProfile == null || _auth.currentUser?.uid != currentProfile.uid) return;

    final now = DateTime.now();
    final updatedProfile = currentProfile.copyWith(cyclePhase: phase, cyclePhaseLastConfirmedAt: now, updatedAt: now);
    await _firestoreService.updateProfileFields(uid: currentProfile.uid, data: {'cyclePhase': phase, 'cyclePhaseLastConfirmedAt': now});
    if (_auth.currentUser?.uid != currentProfile.uid) return;
    _profile = updatedProfile;
    unawaited(_savePersonalizationCache(updatedProfile));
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
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        AppLogger.warning('ProfileNotifier: Cannot complete onboarding, no active user session.');
        return;
      }

      final uid = currentUser.uid;
      final isAnonymous = currentUser.isAnonymous;
      final email = currentUser.email;
      final existingProfile = _profile?.uid == uid ? _profile : await _firestoreService.getUserMetadata();
      if (_auth.currentUser?.uid != uid) {
        throw StateError('Firebase Auth changed while the profile was being loaded.');
      }
      final finalDisplayName = displayName ?? currentUser.displayName ?? existingProfile?.displayName;
      final cyclePhaseConfirmedAt = cycleSyncEnabled && cyclePhase?.trim().isNotEmpty == true ? DateTime.now() : null;

      // 1. Update Firebase Auth if name was provided during onboarding
      if (displayName != null && displayName.isNotEmpty && displayName != currentUser.displayName) {
        try {
          await _authRepository.updateDisplayName(displayName);
        } catch (e) {
          AppLogger.error('Error updating display name during onboarding: $e');
        }
      }

      if (_auth.currentUser?.uid != uid) {
        throw StateError('The active account changed while onboarding was being saved.');
      }

      final updatedProfile = (existingProfile ?? UserProfile(uid: uid, updatedAt: DateTime.now(), createdAt: DateTime.now())).copyWith(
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
        cyclePhaseLastConfirmedAt: cyclePhaseConfirmedAt,
        updatedAt: DateTime.now(),
      );

      // The create transaction is a no-op when the root already exists. Apply
      // only the settings explicitly submitted in onboarding afterward, so a
      // cache miss can never replace unrelated profile fields.
      await _firestoreService.createUserProfileIfMissing(updatedProfile);
      await _firestoreService.updateProfileFields(
        uid: uid,
        data: {
          'onboarded': markOnboarded,
          'isAnonymous': isAnonymous,
          'email': ?email,
          'displayName': ?finalDisplayName,
          'goals': goals,
          'sensitivities': sensitivities,
          'lifestyle': lifestyle,
          'cycleSyncEnabled': cycleSyncEnabled,
          'cyclePhase': cycleSyncEnabled ? cyclePhase : null,
          'cyclePhaseLastConfirmedAt': cyclePhaseConfirmedAt,
        },
      );
      if (_auth.currentUser?.uid != uid) {
        throw StateError('Firebase Auth changed while the profile was being saved.');
      }
      _profile = updatedProfile; // 🟢 Optimistic update to ensure downstream calls (like markOnboardingComplete) have fresh data.
      _appStateService.notifyProfileUpdated();
      unawaited(_savePersonalizationCache(updatedProfile));

      // Analytics must not delay completion of onboarding; profile persistence is
      // the required operation, while this event can be delivered in background.
      unawaited(() async {
        try {
          await _analyticsService.logEvent(
            name: 'onboarding_completed',
            parameters: {'goals_count': goals.length, 'sensitivities_count': sensitivities.length, 'lifestyle_count': lifestyle.length, 'cycle_sync_enabled': cycleSyncEnabled},
          );
        } catch (error, stackTrace) {
          AppLogger.warning('ProfileNotifier: Failed to log onboarding completion analytics.', error: error, stackTrace: stackTrace);
        }
      }());

      await _saveOnboardingState(uid, markOnboarded);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markOnboardingComplete() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null || _profile?.uid != currentUser.uid) return;

    final profile = _profile!;
    final updatedProfile = profile.copyWith(onboarded: true, updatedAt: DateTime.now());

    // 🟢 Optimistically update in-memory state and local disk storage immediately.
    _profile = updatedProfile;
    await _saveOnboardingState(currentUser.uid, true);
    unawaited(_savePersonalizationCache(updatedProfile));
    notifyListeners();

    // Persist to Firestore in background
    try {
      await _firestoreService.updateProfileFields(uid: currentUser.uid, data: {'onboarded': true});
    } catch (e) {
      AppLogger.error('ProfileNotifier: Error persisting markOnboardingComplete to Firestore: $e');
    }
  }

  Future<void> updateUserProfile(UserProfile profile) async {
    final currentProfile = _profile;
    if (currentProfile == null || _auth.currentUser?.uid != profile.uid || currentProfile.uid != profile.uid) {
      throw StateError('Cannot update a profile for a different Firebase user.');
    }
    final changes = <String, dynamic>{};
    if (!_sameStringList(currentProfile.goals, profile.goals)) changes['goals'] = profile.goals;
    if (!_sameStringList(currentProfile.sensitivities, profile.sensitivities)) changes['sensitivities'] = profile.sensitivities;
    if (!_sameStringList(currentProfile.lifestyle, profile.lifestyle)) changes['lifestyle'] = profile.lifestyle;
    if (changes.isEmpty) return;
    await _firestoreService.updateProfileFields(uid: profile.uid, data: changes);
    if (_auth.currentUser?.uid != profile.uid) return;
    _profile = profile;
    unawaited(_savePersonalizationCache(profile));
    notifyListeners();
    _appStateService.notifyProfileUpdated();
  }

  bool _sameStringList(List<String> first, List<String> second) {
    if (identical(first, second)) return true;
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) return false;
    }
    return true;
  }

  Future<void> updateDisplayName(String name) async {
    final currentUser = _auth.currentUser;
    final profile = _profile;
    if (currentUser == null || profile == null || profile.uid != currentUser.uid) return;
    _isLoading = true;
    notifyListeners();

    try {
      // 1. Update Firebase Auth
      await _authRepository.updateDisplayName(name);

      // 2. Update Firestore
      if (_auth.currentUser?.uid == currentUser.uid) {
        await _firestoreService.updateAuthMetadata(uid: currentUser.uid, data: {'displayName': name});
        if (_auth.currentUser?.uid == currentUser.uid) {
          final updatedProfile = profile.copyWith(displayName: name, updatedAt: DateTime.now());
          _profile = updatedProfile;
          _appStateService.notifyProfileUpdated();
        }
      }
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
