import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:gutgood/core/constants/api_constants.dart';
import 'package:gutgood/core/constants/storage_keys.dart';
import 'package:gutgood/core/models/user/user_profile.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/auth/data/models/auth_user_model.dart';
import 'package:gutgood/features/auth/domain/entities/auth_user.dart';
import 'package:gutgood/features/auth/domain/repositories/auth_repository.dart';
import 'package:gutgood/firebase_options.dart';
import 'package:gutgood/infrastructure/firebase/analytics_service.dart';
import 'package:gutgood/infrastructure/firebase/crashlytics_service.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:gutgood/infrastructure/payments/purchase_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required firebase.FirebaseAuth firebaseAuth,
    required GoogleSignIn googleSignIn,
    required AuthFirestoreService firestoreService,
    required PurchaseService purchaseService,
    required SharedPreferences prefs,
    required AppStateService appStateService,
    required FirebaseFunctions firebaseFunctions,
    required AnalyticsService analyticsService,
    required CrashlyticsService crashlyticsService,
    required NotificationService notificationService,
  }) : _firebaseAuth = firebaseAuth,
       _googleSignIn = googleSignIn,
       _firestoreService = firestoreService,
       _purchaseService = purchaseService,
       _prefs = prefs,
       _appStateService = appStateService,
       _firebaseFunctions = firebaseFunctions,
       _analyticsService = analyticsService,
       _crashlyticsService = crashlyticsService,
       _notificationService = notificationService;
  final firebase.FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  final AuthFirestoreService _firestoreService;
  final PurchaseService _purchaseService;
  final SharedPreferences _prefs;
  final AppStateService _appStateService;
  final FirebaseFunctions _firebaseFunctions;
  final AnalyticsService _analyticsService;
  final CrashlyticsService _crashlyticsService;
  final NotificationService _notificationService;

  Future<void>? _googleSignInInitFuture;
  final _isMergingController = StreamController<bool>.broadcast();

  Future<void> _ensureGoogleSignInInitialized() =>
      _googleSignInInitFuture ??= _googleSignIn.initialize(serverClientId: ApiConstants.googleServerClientId, clientId: Platform.isIOS ? DefaultFirebaseOptions.ios.iosClientId : null);

  @override
  Stream<AuthUser?> get authStateChanges => _firebaseAuth.userChanges().map((user) => user != null ? AuthUserModel.fromFirebase(user) : null);

  @override
  Stream<bool> get isMerging => _isMergingController.stream;

  @override
  AuthUser? get currentUser => _firebaseAuth.currentUser != null ? AuthUserModel.fromFirebase(_firebaseAuth.currentUser!) : null;

  void _guardAgainstSilentAccountSwitch(String attemptedProvider) {
    final current = _firebaseAuth.currentUser;
    if (current != null && !current.isAnonymous) {
      AppLogger.auth('Blocked $attemptedProvider switch attempt for ${current.uid}.');
      throw AuthAlreadySignedInException(currentUid: current.uid, currentEmail: current.email, attemptedProvider: attemptedProvider);
    }
  }

  @override
  Future<AuthUser?> signInAnonymously() async {
    final existing = _firebaseAuth.currentUser;

    if (existing != null && !existing.isAnonymous) {
      await _ensureProfileExists(existing);
      return AuthUserModel.fromFirebase(existing);
    }

    if (existing != null && existing.isAnonymous) {
      await _ensureProfileExists(existing);
      return AuthUserModel.fromFirebase(existing);
    }

    try {
      AppLogger.auth('Signing in anonymously...');
      final userCredential = await _firebaseAuth.signInAnonymously();
      final user = userCredential.user;
      if (user == null) return null;
      if (_firebaseAuth.currentUser?.uid != user.uid) {
        throw StateError('Firebase Auth changed before the guest profile could be created.');
      }

      final profile = UserProfile(
        uid: user.uid,
        displayName: 'Guest',
        email: 'No email synced',
        isAnonymous: true,
        authProvider: 'anonymous',
        onboarded: false,
        updatedAt: DateTime.now(),
        createdAt: DateTime.now(),
      );
      await _firestoreService.createUserProfileIfMissing(profile);

      await _saveOnboardingState(user.uid, false);

      _appStateService.notifyProfileUpdated();
      await _identifyUser(user.uid);
      await _analyticsService.logEvent(name: 'sign_in_anonymous');
      return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
    } catch (e) {
      AppLogger.auth('Anonymous sign-in failed', error: e);
      rethrow;
    }
  }

  Future<void> _ensureProfileExists(firebase.User user) async {
    if (_firebaseAuth.currentUser?.uid != user.uid) {
      throw StateError('Firebase Auth changed before the user profile could be checked.');
    }
    final now = DateTime.now();
    await _firestoreService.createUserProfileIfMissing(
      UserProfile(
        uid: user.uid,
        displayName: user.displayName ?? (user.isAnonymous ? 'Guest' : null),
        email: user.email ?? (user.isAnonymous ? 'No email synced' : null),
        photoUrl: user.photoURL,
        isAnonymous: user.isAnonymous,
        authProvider: user.providerData.isNotEmpty ? user.providerData.first.providerId : (user.isAnonymous ? 'anonymous' : null),
        onboarded: false,
        updatedAt: now,
        createdAt: now,
      ),
    );
  }

  @override
  Future<AuthUser?> signInWithGoogle() async {
    _guardAgainstSilentAccountSwitch('google.com');
    try {
      await _ensureGoogleSignInInitialized();
      final googleUser = await _googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;
      final credential = firebase.GoogleAuthProvider.credential(idToken: googleAuth.idToken);

      final user = await _linkOrMerge(credential);
      if (user == null) return null;

      await _finalizeAuth(user, displayName: googleUser.displayName, email: googleUser.email, photoUrl: googleUser.photoUrl);
      await _analyticsService.logEvent(name: 'login', parameters: {'method': 'google'});
      return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    } catch (e) {
      AppLogger.auth('Google Sign-In failed', error: e);
      rethrow;
    }
  }

  @override
  Future<AuthUser?> signInWithApple() async {
    _guardAgainstSilentAccountSwitch('apple.com');
    try {
      if (!await SignInWithApple.isAvailable()) {
        throw firebase.FirebaseAuthException(code: 'operation-not-allowed', message: 'Apple Sign In not available.');
      }

      final (appleCredential, credential) = await _requestAppleCredential();

      final user = await _linkOrMerge(
        credential,
        refreshCredential: () async {
          final (_, freshCredential) = await _requestAppleCredential();
          return freshCredential;
        },
      );
      if (user == null) return null;

      final appleName = '${appleCredential.givenName ?? ''} ${appleCredential.familyName ?? ''}'.trim();
      await _finalizeAuth(user, displayName: appleName.isNotEmpty ? appleName : null, email: appleCredential.email, photoUrl: user.photoURL);
      await _analyticsService.logEvent(name: 'login', parameters: {'method': 'apple'});
      return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    } catch (e) {
      AppLogger.auth('Apple Sign In failed', error: e);
      rethrow;
    }
  }

  Future<(AuthorizationCredentialAppleID, firebase.AuthCredential)> _requestAppleCredential() async {
    final rawNonce = _generateNonce();
    final hashedNonce = _sha256ofString(rawNonce);

    final appleCredential = await SignInWithApple.getAppleIDCredential(scopes: const [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName], nonce: hashedNonce);

    final firebaseCredential = firebase.AppleAuthProvider.credentialWithIDToken(
      appleCredential.identityToken!,
      rawNonce,
      firebase.AppleFullPersonName(givenName: appleCredential.givenName, familyName: appleCredential.familyName),
    );

    return (appleCredential, firebaseCredential);
  }

  @override
  Future<AuthUser?> signInWithEmailAndPassword(String email, String password) async {
    _guardAgainstSilentAccountSwitch('password');
    try {
      final credential = firebase.EmailAuthProvider.credential(email: email, password: password);
      final user = await _linkOrMerge(credential);
      if (user == null) return null;
      await _finalizeAuth(user, email: email);
      await _analyticsService.logEvent(name: 'login', parameters: {'method': 'email'});
      return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
    } catch (e) {
      AppLogger.auth('Email sign-in failed', error: e);
      rethrow;
    }
  }

  @override
  Future<AuthUser?> signUpWithEmailAndPassword(String email, String password) async {
    final current = _firebaseAuth.currentUser;

    if (current != null && current.isAnonymous) {
      try {
        final credential = firebase.EmailAuthProvider.credential(email: email, password: password);
        final user = await _linkOrMerge(credential);
        if (user == null) return null;
        await _finalizeAuth(user, email: email);
        return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
      } catch (e) {
        AppLogger.auth('Email upgrade failed', error: e);
        rethrow;
      }
    }

    _guardAgainstSilentAccountSwitch('password (sign up)');
    try {
      final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(email: email, password: password);
      if (userCredential.user == null) return null;
      await _finalizeAuth(userCredential.user!, email: email);
      await _analyticsService.logEvent(name: 'sign_up', parameters: {'method': 'email'});
      return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
    } catch (e) {
      AppLogger.auth('Email sign-up failed', error: e);
      rethrow;
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  @override
  Future<void> sendSignInLinkToEmail(String email) async {
    try {
      await _firebaseFunctions.httpsCallable('sendCustomMagicLink').call({'email': email});
      AppLogger.auth('Custom magic link requested.');
    } catch (e) {
      AppLogger.auth('Failed to send custom magic link', error: e);
      rethrow;
    }
  }

  @override
  Future<AuthUser?> signInWithEmailLink(String email, String emailLink) async {
    _guardAgainstSilentAccountSwitch('emailLink');
    final credential = firebase.EmailAuthProvider.credentialWithLink(email: email, emailLink: emailLink);
    final user = await _linkOrMerge(credential);
    if (user == null) return null;

    final savedName = _prefs.getString('login_display_name');
    await _finalizeAuth(user, email: email, displayName: savedName);
    if (savedName != null) {
      await _prefs.remove('login_display_name');
    }

    return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
  }

  @override
  Future<AuthUser?> linkWithGoogle() async {
    _requireActiveSession('linkWithGoogle');
    await _ensureGoogleSignInInitialized();
    final googleUser = await _googleSignIn.authenticate();
    final googleAuth = googleUser.authentication;
    final credential = firebase.GoogleAuthProvider.credential(idToken: googleAuth.idToken);
    final user = await _linkOrMerge(credential);
    if (user == null) return null;
    await _finalizeAuth(user, displayName: googleUser.displayName, email: googleUser.email, photoUrl: googleUser.photoUrl);
    return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
  }

  @override
  Future<AuthUser?> linkWithApple() async {
    _requireActiveSession('linkWithApple');
    if (!await SignInWithApple.isAvailable()) {
      throw firebase.FirebaseAuthException(code: 'operation-not-allowed', message: 'Apple Sign In not available.');
    }

    final (appleCredential, credential) = await _requestAppleCredential();
    final user = await _linkOrMerge(
      credential,
      refreshCredential: () async {
        final (_, freshCredential) = await _requestAppleCredential();
        return freshCredential;
      },
    );
    if (user == null) return null;

    final appleName = '${appleCredential.givenName ?? ''} ${appleCredential.familyName ?? ''}'.trim();
    await _finalizeAuth(user, displayName: appleName.isNotEmpty ? appleName : null, email: appleCredential.email, photoUrl: user.photoURL);
    return AuthUserModel.fromFirebase(_firebaseAuth.currentUser!);
  }

  void _requireActiveSession(String action) {
    if (_firebaseAuth.currentUser == null) {
      throw StateError('AuthRepo: $action requires an active session.');
    }
  }

  Future<firebase.User?> _linkOrMerge(firebase.AuthCredential credential, {Future<firebase.AuthCredential> Function()? refreshCredential}) async {
    final anonymousUser = _firebaseAuth.currentUser;
    final isAnonymousActive = anonymousUser != null && anonymousUser.isAnonymous;
    final anonymousUid = isAnonymousActive ? anonymousUser.uid : null;

    if (!isAnonymousActive) {
      final userCredential = await _firebaseAuth.signInWithCredential(credential);
      return userCredential.user;
    }

    try {
      final userCredential = await anonymousUser.linkWithCredential(credential);
      return userCredential.user;
    } on firebase.FirebaseAuthException catch (e) {
      if (e.code == 'provider-already-linked') {
        return _firebaseAuth.currentUser;
      }

      if (e.code == 'credential-already-in-use' || e.code == 'email-already-in-use') {
        _isMergingController.add(true);
        try {
          var finalCredential = credential;
          if (credential.providerId == 'apple.com' && refreshCredential != null) {
            finalCredential = await refreshCredential();
          }

          // 🟢 Fix: Persist the conflict data BEFORE switching the session.
          // This allows recovery if the app is killed before the merge is confirmed.
          if (anonymousUid != null) {
            await _prefs.setString('pending_merge_anon_uid', anonymousUid);
            await _prefs.setString('pending_merge_provider', credential.providerId);
          }

          final permanentCredential = await _firebaseAuth.signInWithCredential(finalCredential);
          final permanentUser = permanentCredential.user!;

          if (anonymousUid != null && anonymousUid != permanentUser.uid) {
            final conflict = AuthMergeConflictException(anonymousUid: anonymousUid, permanentUid: permanentUser.uid, email: permanentUser.email ?? 'Unknown', attemptedProvider: credential.providerId);
            _appStateService.setPendingMergeConflict({
              'anonymousUid': conflict.anonymousUid,
              'permanentUid': conflict.permanentUid,
              'email': conflict.email,
              'attemptedProvider': conflict.attemptedProvider ?? credential.providerId,
            });
            throw conflict;
          }
          return permanentUser;
        } finally {
          _isMergingController.add(false);
        }
      }
      rethrow;
    }
  }

  @override
  Future<void> confirmMerge(String anonymousUid, String permanentUid) async {
    if (_firebaseAuth.currentUser?.uid != permanentUid) {
      throw StateError('The active Firebase user does not match the merge destination.');
    }

    _isMergingController.add(true);
    _appStateService.setMigrating(true);
    try {
      // 🟢 Fix: Reset session before migration to ensure clean state
      _appStateService.resetSession();

      // 🟢 Fix: Move the merge server-side to bypass Security Rules and ensure idempotency.
      final result = await _firebaseFunctions.httpsCallable('mergeAnonymousAccount').call({'anonymousUid': anonymousUid});

      final data = result.data as Map<String, dynamic>;
      final bool alreadyMerged = data['alreadyMerged'] ?? false;
      AppLogger.auth('Cloud merge call successful. alreadyMerged: $alreadyMerged');

      if (_firebaseAuth.currentUser?.uid != permanentUid) {
        throw StateError('Firebase Auth changed while the account merge was running.');
      }

      // Local migration is now handled by Firestore's native merge and Cloud Functions.
      // Firestore's offline persistence will automatically reconcile the local cache.

      final user = _firebaseAuth.currentUser;
      if (user != null) {
        await _finalizeAuth(user);
      }

      // Cleanup persistence
      await _prefs.remove('pending_merge_anon_uid');
      await _prefs.remove('pending_merge_provider');
      _appStateService.setPendingMergeConflict(null);
    } catch (e) {
      AppLogger.auth('confirmMerge failed', error: e);
      rethrow;
    } finally {
      _appStateService.setMigrating(false);
      _isMergingController.add(false);
    }
  }

  Future<void> _finalizeAuth(firebase.User user, {String? displayName, String? email, String? photoUrl}) async {
    if (_firebaseAuth.currentUser?.uid != user.uid) {
      throw StateError('Firebase Auth changed before the user profile could be finalized.');
    }

    var existingProfile = await _firestoreService.getUserMetadata();
    if (_firebaseAuth.currentUser?.uid != user.uid) {
      throw StateError('Firebase Auth changed while the user profile was being loaded.');
    }
    AppLogger.auth('FINALIZE_AUTH: user.uid=${user.uid}, existingProfile.uid=${existingProfile?.uid}, existingProfile.onboarded=${existingProfile?.onboarded}');

    var bestName = (displayName != null && displayName.isNotEmpty) ? displayName : null;
    bestName ??= (user.displayName != null && user.displayName!.isNotEmpty) ? user.displayName : null;
    bestName ??= (existingProfile?.displayName != null && existingProfile!.displayName!.isNotEmpty) ? existingProfile.displayName : null;

    var bestEmail = (email != null && email.isNotEmpty) ? email : null;
    bestEmail ??= (user.email != null && user.email!.isNotEmpty) ? user.email : null;
    bestEmail ??= (existingProfile?.email != null && existingProfile!.email!.isNotEmpty) ? existingProfile.email : null;

    var bestPhoto = (photoUrl != null && photoUrl.isNotEmpty) ? photoUrl : null;
    bestPhoto ??= (user.photoURL != null && user.photoURL!.isNotEmpty) ? user.photoURL : null;
    bestPhoto ??= (existingProfile?.photoUrl != null && existingProfile!.photoUrl!.isNotEmpty) ? existingProfile.photoUrl : null;

    var provider = user.providerData.isNotEmpty ? user.providerData.first.providerId : null;
    if (provider == null && !user.isAnonymous) {
      if (user.email != null) provider = 'password';
    }

    var needsReload = false;
    if (bestName != null && bestName != user.displayName) {
      await user.updateDisplayName(bestName);
      needsReload = true;
    }
    if (bestPhoto != null && bestPhoto != user.photoURL) {
      await user.updatePhotoURL(bestPhoto);
      needsReload = true;
    }
    if (needsReload) await user.reload();
    if (_firebaseAuth.currentUser?.uid != user.uid) {
      throw StateError('Firebase Auth changed while auth display metadata was being saved.');
    }

    // Create only when the account truly has no profile document. The server
    // transaction checks existence, so a cache miss can never replace saved
    // goals, sensitivities, lifestyle, cycle settings, or onboarding state.
    if (existingProfile == null) {
      try {
        final now = DateTime.now();
        await _firestoreService.createUserProfileIfMissing(
          UserProfile(
            uid: user.uid,
            displayName: bestName,
            email: bestEmail,
            photoUrl: bestPhoto,
            isAnonymous: user.isAnonymous,
            authProvider: provider,
            onboarded: false,
            updatedAt: now,
            createdAt: now,
          ),
        );
        if (_firebaseAuth.currentUser?.uid != user.uid) {
          throw StateError('Firebase Auth changed while the user profile was being created.');
        }
        existingProfile = await _firestoreService.getUserMetadata();
      } catch (error, stackTrace) {
        AppLogger.warning('Auth profile initialization was deferred.', error: error, stackTrace: stackTrace);
      }
    }

    final authSyncData = <String, dynamic>{
      'displayName': ?bestName,
      'email': ?bestEmail,
      'photoUrl': ?bestPhoto,
      'authProvider': ?provider,
      'isAnonymous': user.isAnonymous,
    };

    if (_firebaseAuth.currentUser?.uid != user.uid) {
      throw StateError('Firebase Auth changed before auth metadata could be saved.');
    }
    try {
      await _firestoreService.updateAuthMetadata(uid: user.uid, data: authSyncData);
    } catch (error, stackTrace) {
      // A metadata sync failure should not block sign-in. The next successful
      // profile sync can repair these auth-only fields without touching
      // personalization.
      AppLogger.warning('Auth metadata sync was deferred.', error: error, stackTrace: stackTrace);
    }

    if (_firebaseAuth.currentUser?.uid != user.uid) {
      throw StateError('Firebase Auth changed while the account profile was being finalized.');
    }

    // Auth metadata is the only profile data written during sign-in. Keeping
    // preferences out of this write prevents stale Firestore cache values from
    // overwriting the user's server profile.
    if (existingProfile != null) {
      await _saveOnboardingState(user.uid, existingProfile.onboarded);
      await _savePersonalizationCache(existingProfile);
    } else if (_prefs.getString(StorageKeys.onboardedUid) != user.uid) {
      await _prefs.remove(StorageKeys.onboarded);
      await _prefs.remove(StorageKeys.onboardedUid);
    }

    await _purchaseService.login(user.uid);
    await _identifyUser(user.uid);

    _appStateService.notifyProfileUpdated();
  }

  Future<void> _identifyUser(String uid) async {
    await _analyticsService.setUserId(uid);
    // Remove the legacy raw-email user property from Analytics on upgraded
    // installs as well as avoiding it for new sessions.
    await _analyticsService.setUserProperty(name: 'email', value: null);
    await _crashlyticsService.setUserId(uid);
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
      AppLogger.warning('Could not cache the signed-in user profile locally.', error: error, stackTrace: stackTrace);
    }
  }

  @override
  Future<void> abandonMerge() async {
    AppLogger.auth('Abandoned merge. Clearing pending state.');
    await _prefs.remove('pending_merge_anon_uid');
    await _prefs.remove('pending_merge_provider');
    _appStateService.setPendingMergeConflict(null);
  }

  @override
  Future<void> signOut() async {
    final currentUser = _firebaseAuth.currentUser;
    final isAnonymous = currentUser?.isAnonymous ?? true;
    _appStateService.setLoggingOut(true);
    try {
      // Clear the token while Firebase still has the current user's credentials.
      // This is best effort; a Firestore issue must never block Firebase sign-out.
      if (currentUser != null) {
        await _runLogoutCleanup('clear FCM token', _firestoreService.clearFcmToken);
      }

      // Guest identities cannot be recovered after sign-out. Delete the Auth
      // account so onUserDeleted purges its Firestore and Storage data.
      final deleteGuestAccount = isAnonymous && currentUser != null;
      if (deleteGuestAccount) {
        await _deleteAuthAccountWithFallback(currentUser);
      }

      // Firebase sign-out is the critical operation. Let its error reach the UI;
      // otherwise the app could report success while the user remains signed in.
      await _firebaseAuth.signOut();

      await _runLogoutCleanup('clear analytics identity', () async {
        await _analyticsService.setUserId(null);
        await _analyticsService.setUserProperty(name: 'email', value: null);
      });
      await _runLogoutCleanup('clear crash-reporting identity', () => _crashlyticsService.setUserId(''));

      // Reset in-memory user data only after auth sign-out succeeds. If Firebase
      // rejects the operation, the current session remains intact and usable.
      await _runLogoutCleanup('reset in-memory session', () async {
        _appStateService.resetSession();
      });

      await _runLogoutCleanup('cancel scheduled notifications', _notificationService.cancelAll);
      await _runLogoutCleanup('Google sign-out', _googleSignIn.signOut);

      if (!isAnonymous) {
        await _runLogoutCleanup('purchase-service sign-out', _purchaseService.logout);
      }

      await _runLogoutCleanup(
        'clear local session data',
        () => _clearUserSessionData(deleteProfileCacheForUid: deleteGuestAccount ? currentUser.uid : null),
      );
    } finally {
      _appStateService.setLoggingOut(false);
    }
  }

  Future<void> _runLogoutCleanup(String step, Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      AppLogger.auth('Logout cleanup failed ($step): $e');
    }
  }

  Future<void> _deleteAuthAccountWithFallback(firebase.User user) async {
    try {
      await _firebaseFunctions.httpsCallable('deleteAccount').call();
      AppLogger.auth('Server-side user deletion succeeded via Cloud Function.');
    } catch (e) {
      AppLogger.auth('Cloud Function deleteAccount failed, attempting client fallback: $e');
      // Client deletion triggers the same onUserDeleted Firestore/Storage purge.
      try {
        await user.delete();
      } on firebase.FirebaseAuthException catch (deleteError) {
        // A timed-out callable may already have deleted the Auth user.
        if (deleteError.code != 'user-not-found') rethrow;
        AppLogger.auth('Auth user was already deleted; continuing cleanup.');
      }
    }
  }

  @override
  Future<void> deleteAccount() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;

    final currentProvider = user.providerData.isNotEmpty ? user.providerData.first.providerId : null;

    _appStateService
      ..setLoggingOut(true)
      ..resetSession(); // 🟢 Trigger early to cancel Firestore streams

    // 🟢 Fix: Small delay to allow Dart streams to successfully notify native listeners
    await Future.delayed(const Duration(milliseconds: 200));

    try {
      final isAnonymous = user.isAnonymous;
      AppLogger.auth('Deleting account (isAnonymous: $isAnonymous)...');

      // 1. Clear tokens and subscriptions first
      await _firestoreService.clearFcmToken();
      await _notificationService.cancelAll();

      await _googleSignIn.signOut();

      // 2. Perform authoritative deletion via Cloud Function (Admin SDK),
      // falling back to client deletion if the function is unavailable.
      await _deleteAuthAccountWithFallback(user);

      AppLogger.auth('Auth user deleted successfully.');

      // 3. Dependency cleanup
      if (!isAnonymous) {
        await _purchaseService.logout();
      }

      // 4. Final local cleanup
      await _clearUserSessionData(deleteProfileCacheForUid: user.uid);

      // 5. Force auth state change
      await _firebaseAuth.signOut();
    } on firebase.FirebaseAuthException catch (e) {
      AppLogger.auth('Delete account failed', error: e);
      if (e.code == 'requires-recent-login') {
        throw ReauthenticationRequiredException(provider: currentProvider);
      }
      rethrow;
    } catch (e) {
      AppLogger.auth('Delete account failed', error: e);
      rethrow;
    } finally {
      _appStateService.setLoggingOut(false);
      // Account deletion can fail before Firebase signs the user out (for
      // example, if the callable is unavailable). Restart listeners that were
      // paused by the early reset so the still-active account remains usable.
      if (_firebaseAuth.currentUser?.uid == user.uid) {
        _appStateService.resetSession();
      }
    }
  }

  @override
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _firebaseAuth.currentUser;
    if (user == null || user.email == null) {
      throw StateError('AuthRepo: reauthenticateWithPassword requires a signed-in email/password user.');
    }
    final credential = firebase.EmailAuthProvider.credential(email: user.email!, password: password);
    await user.reauthenticateWithCredential(credential);
    AppLogger.auth('Re-authentication with password succeeded.');
  }

  @override
  Future<void> reauthenticateWithProvider(String providerId) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw StateError('AuthRepo: reauthenticateWithProvider requires an active session.');
    }

    firebase.AuthCredential credential;
    if (providerId == 'google.com') {
      await _ensureGoogleSignInInitialized();
      final googleUser = await _googleSignIn.authenticate();
      final googleAuth = googleUser.authentication;
      credential = firebase.GoogleAuthProvider.credential(idToken: googleAuth.idToken);
    } else if (providerId == 'apple.com') {
      if (!await SignInWithApple.isAvailable()) {
        throw firebase.FirebaseAuthException(code: 'operation-not-allowed', message: 'Apple Sign In not available.');
      }
      final (_, appleFirebaseCredential) = await _requestAppleCredential();
      credential = appleFirebaseCredential;
    } else {
      throw ArgumentError('AuthRepo: Unsupported reauthentication provider "$providerId". Use reauthenticateWithPassword for email/password accounts.');
    }

    await user.reauthenticateWithCredential(credential);
    AppLogger.auth('Re-authentication with $providerId succeeded.');
  }

  Future<void> _clearUserSessionData({String? deleteProfileCacheForUid}) async {
    // Clear session data while retaining only UID-scoped personalization caches
    // for accounts other than the one being deleted. Those caches are only read
    // when that exact UID is signed in, so another account cannot inherit them.
    const deviceLevelKeys = {
      StorageKeys.themeMode, // 'theme_mode'
    };

    final keys = _prefs.getKeys();
    for (final key in keys) {
      if (deviceLevelKeys.contains(key)) continue;
      final profileCacheUid = _profileCacheUidForKey(key);
      if (profileCacheUid != null && profileCacheUid != deleteProfileCacheForUid) continue;
      try {
        await _prefs.remove(key);
      } catch (e) {
        // Continue clearing the rest of the user's local data if one key fails.
        AppLogger.auth('Failed to clear local session key "$key": $e');
      }
    }

    AppLogger.auth('User session data cleared. Preserving device preferences and other accounts\' scoped profile caches.');
  }

  String? _profileCacheUidForKey(String key) {
    for (final prefix in [
      StorageKeys.profileGoalsPrefix,
      StorageKeys.profileSensitivitiesPrefix,
      StorageKeys.profileLifestylePrefix,
      StorageKeys.profileCycleSyncPrefix,
      StorageKeys.profileCyclePhasePrefix,
    ]) {
      if (key.startsWith(prefix)) return key.substring(prefix.length);
    }
    return null;
  }

  @override
  Future<void> updateDisplayName(String name) async {
    final user = _firebaseAuth.currentUser;
    if (user != null) {
      await user.updateDisplayName(name);
      await user.reload();
    }
  }

  String _generateNonce([int length = 32]) {
    const charset = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
    final random = Random.secure();
    return List.generate(length, (_) => charset[random.nextInt(charset.length)]).join();
  }

  String _sha256ofString(String input) {
    final bytes = utf8.encode(input);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }
}
