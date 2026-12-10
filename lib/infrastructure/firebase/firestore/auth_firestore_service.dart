import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/models/notification/day_notification_state.dart';
import 'package:gutgood/core/models/user/notification_preferences.dart';
import 'package:gutgood/core/models/user/user_profile.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/infrastructure/firebase/storage_service.dart';

class _PostMealReservation {
  const _PostMealReservation({required this.day, required this.scheduledAt, required this.deviceId});

  final String day;
  final DateTime scheduledAt;
  final String deviceId;
}

abstract class AuthFirestoreService {
  Future<void> createUserProfileIfMissing(UserProfile profile);
  Future<void> updateAuthMetadata({required String uid, required Map<String, dynamic> data});
  Future<void> updateProfileFields({required String uid, required Map<String, dynamic> data});
  Future<void> updateTimezoneOffset({required String uid, required int timezoneOffset});
  Future<UserProfile?> getUserMetadata();
  Stream<UserProfile?> getUserMetadataStream({bool requireServerAcknowledgement = false});
  Future<void> updatePremiumStatus(bool isPremium);
  Future<void> saveNotificationPreferences(NotificationPreferences prefs);
  Future<void> saveFcmToken(String token);
  Future<void> clearFcmToken();

  /// Reserves one of the user's two daily notification slots.
  ///
  /// Returns null when there is no authenticated profile so callers can use a
  /// device-local budget. Firestore failures fail closed and return false.
  Future<bool?> consumeNotificationSlot(DateTime date, String eventKey);
  Future<void> releaseNotificationSlot(DateTime date, String eventKey);
  Future<bool?> reservePostMealCheckIn(DateTime scheduledAt, String deviceId);
  Future<void> releasePostMealCheckInReservation(String deviceId);
  Future<String?> uploadProfilePicture(File imageFile);
}

class AuthFirestoreServiceImpl implements AuthFirestoreService {
  AuthFirestoreServiceImpl({required FirebaseAuth auth, required FirebaseFirestore db, required StorageService storageService}) : _auth = auth, _db = db, _storageService = storageService;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final StorageService _storageService;

  String? get _uid => _auth.currentUser?.uid;
  static const _notificationBudgetField = 'notificationDailyBudget';
  static const _postMealReservationField = 'postMealCheckInReservation';
  static const _dailyNotificationLimit = 2;
  static const _postMealEventKey = 'post_meal_check_in';
  CollectionReference get _users => _db.collection('user_profiles');

  DocumentReference? get _userDoc {
    final uid = _uid;
    if (uid == null) return null;
    return _users.doc(uid);
  }

  @override
  Future<void> createUserProfileIfMissing(UserProfile profile) async {
    final uid = _uid;
    if (uid == null) throw StateError('Cannot create a user profile without an authenticated Firebase user.');
    if (profile.uid != uid) throw StateError('Cannot create a profile for a different Firebase user.');

    final doc = _users.doc(uid);
    await _db.runTransaction((transaction) async {
      final existing = await transaction.get(doc);
      if (!existing.exists) transaction.set(doc, profile.toMap());
    });
  }

  @override
  Future<void> updateAuthMetadata({required String uid, required Map<String, dynamic> data}) async {
    await updateProfileFields(uid: uid, data: data);
  }

  @override
  Future<void> updateProfileFields({required String uid, required Map<String, dynamic> data}) async {
    if (_uid != uid) {
      throw StateError('Cannot update a profile for a different Firebase user.');
    }
    try {
      final doc = _users.doc(uid);
      // Narrow patches keep metadata edits from writing stale preference values.
      await doc.update({...data, 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error updating profile fields', error: e);
      rethrow;
    }
  }

  @override
  Future<void> updateTimezoneOffset({required String uid, required int timezoneOffset}) async {
    await updateProfileFields(uid: uid, data: {'timezoneOffset': timezoneOffset});
  }

  @override
  Future<UserProfile?> getUserMetadata() async {
    try {
      final uid = _uid;
      if (uid == null) return null;
      final doc = _users.doc(uid);
      final snap = await doc.get();
      if (_uid != uid) return null;
      if (!snap.exists) return null;
      return UserProfile.fromMap(snap.data() as Map<String, dynamic>, uid: uid);
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error getting user metadata', error: e);
      return null;
    }
  }

  @override
  Stream<UserProfile?> getUserMetadataStream({bool requireServerAcknowledgement = false}) {
    final uid = _uid;
    if (uid == null) return Stream.value(null);
    final doc = _users.doc(uid);
    var snapshots = doc.snapshots(includeMetadataChanges: requireServerAcknowledgement);
    if (requireServerAcknowledgement) {
      // A local profile write is visible in snapshots before Firestore rules can
      // see the committed parent document. Child collections require the
      // profile to exist, so consumers can wait for this acknowledgement first.
      snapshots = snapshots.where((snapshot) => !snapshot.metadata.hasPendingWrites);
    }
    return snapshots
        .handleError((e) {
          if (e.toString().contains('permission-denied')) {
            AppLogger.firestore('Metadata stream closed (permission-denied)');
          } else {
            throw e;
          }
        })
        .map((doc) {
          if (!doc.exists) return null;
          return UserProfile.fromMap(doc.data() as Map<String, dynamic>, uid: uid);
        });
  }

  @override
  Future<void> updatePremiumStatus(bool isPremium) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      // Client-side premium model (intentional): these fields are
      // client-writable per firestore.rules and are the value the backend quota
      // check trusts. This is a soft paywall, NOT a security boundary — any
      // client can self-grant premium; see docs/ACCEPTED_RISKS.md R1.
      await doc.update({'isPremium': isPremium, 'subscriptionStatus': isPremium ? 'premium' : 'free', 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error updating premium status', error: e);
    }
  }

  @override
  Future<void> saveNotificationPreferences(NotificationPreferences prefs) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      await doc.update({'notificationPreferences': prefs.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error syncing notification preferences', error: e);
    }
  }

  @override
  Future<void> saveFcmToken(String token) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      await doc.update({'fcmToken': token, 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error syncing FCM token', error: e);
    }
  }

  @override
  Future<void> clearFcmToken() async {
    try {
      final doc = _userDoc;
      if (doc == null) return;
      final snap = await doc.get();
      if (!snap.exists) return;
      await doc.update({'fcmToken': FieldValue.delete(), 'updatedAt': FieldValue.serverTimestamp()});
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error clearing FCM token', error: e);
    }
  }

  @override
  Future<bool?> consumeNotificationSlot(DateTime date, String eventKey) async {
    final doc = _userDoc;
    if (doc == null) return null;

    try {
      return await _db.runTransaction<bool?>((transaction) async {
        final profile = await transaction.get(doc);
        if (!profile.exists) return null;

        final profileData = profile.data() as Map<String, dynamic>;
        final day = _notificationDayKey(date, timezoneOffsetMinutes: _profileTimezoneOffset(profileData, date));
        final budget = _readNotificationBudget(profileData[_notificationBudgetField]);
        final dayState = _readNotificationDay(budget[day]);
        final postMealReservation = _readPostMealReservation(profileData[_postMealReservationField]);
        final postMealPending = postMealReservation != null && postMealReservation.day == day && postMealReservation.scheduledAt.isAfter(DateTime.now());
        final patternAlreadyNotified = dayState.events.any((event) => event.startsWith('pattern:') || event.startsWith('processed_food:'));

        // Patterns are the highest-priority alerts. A summary does not use the
        // last slot if a pattern or a post-meal check-in is already present.
        if (eventKey == 'insight_summary' && (patternAlreadyNotified || postMealPending)) return false;
        if (dayState.events.contains(eventKey) || dayState.count >= _dailyNotificationLimit) return false;

        final updatedEvents = Set<String>.from(dayState.events)..add(eventKey);
        final updatedState = DayNotificationState(count: dayState.count + 1, events: updatedEvents);
        budget[day] = updatedState.toMap();
        transaction.update(doc, {_notificationBudgetField: _pruneNotificationBudget(budget)});
        return true;
      });
    } catch (error, stackTrace) {
      AppLogger.warning('AuthFirestoreService: Could not reserve a notification slot', error: error, stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<void> releaseNotificationSlot(DateTime date, String eventKey) async {
    final doc = _userDoc;
    if (doc == null) return;

    try {
      await _db.runTransaction<void>((transaction) async {
        final profile = await transaction.get(doc);
        if (!profile.exists) return;

        final profileData = profile.data() as Map<String, dynamic>;
        final day = _notificationDayKey(date, timezoneOffsetMinutes: _profileTimezoneOffset(profileData, date));
        final budget = _readNotificationBudget(profileData[_notificationBudgetField]);
        final dayState = _readNotificationDay(budget[day]);
        final updatedEvents = Set<String>.from(dayState.events);
        if (!updatedEvents.remove(eventKey)) return;

        if (updatedEvents.isEmpty) {
          budget.remove(day);
        } else {
          budget[day] = DayNotificationState(count: updatedEvents.length, events: updatedEvents).toMap();
        }
        transaction.update(doc, {_notificationBudgetField: _pruneNotificationBudget(budget)});
      });
    } catch (error, stackTrace) {
      AppLogger.warning('AuthFirestoreService: Could not release a notification slot', error: error, stackTrace: stackTrace);
    }
  }

  @override
  Future<bool?> reservePostMealCheckIn(DateTime scheduledAt, String deviceId) async {
    final doc = _userDoc;
    if (doc == null) return null;
    final now = DateTime.now();

    try {
      return await _db.runTransaction<bool?>((transaction) async {
        final profile = await transaction.get(doc);
        if (!profile.exists) return null;

        final profileData = profile.data() as Map<String, dynamic>;
        final targetDay = _notificationDayKey(scheduledAt, timezoneOffsetMinutes: _profileTimezoneOffset(profileData, scheduledAt));
        final budget = _readNotificationBudget(profileData[_notificationBudgetField]);
        final reservation = _readPostMealReservation(profileData[_postMealReservationField]);

        if (reservation != null && reservation.scheduledAt.isAfter(now) && reservation.deviceId != deviceId) {
          // Local notifications cannot be canceled remotely, so a device may
          // only move a check-in it scheduled itself.
          return false;
        }

        if (reservation != null && reservation.scheduledAt.isAfter(now) && reservation.day == targetDay) {
          transaction.update(doc, {
            _postMealReservationField: {'day': targetDay, 'scheduledAtMillis': scheduledAt.millisecondsSinceEpoch, 'deviceId': deviceId},
          });
          return true;
        }

        if (reservation != null && reservation.scheduledAt.isAfter(now)) {
          final oldDayState = _readNotificationDay(budget[reservation.day]);
          final updatedOldEvents = Set<String>.from(oldDayState.events);
          if (updatedOldEvents.remove(_postMealEventKey)) {
            if (updatedOldEvents.isEmpty) {
              budget.remove(reservation.day);
            } else {
              budget[reservation.day] = DayNotificationState(count: updatedOldEvents.length, events: updatedOldEvents).toMap();
            }
          }
        }

        final dayState = _readNotificationDay(budget[targetDay]);
        // Leave the second slot available for a new pattern alert.
        if (dayState.events.contains(_postMealEventKey) || dayState.count >= 1) {
          transaction.update(doc, {_notificationBudgetField: _pruneNotificationBudget(budget), _postMealReservationField: FieldValue.delete()});
          return false;
        }

        final updatedTargetEvents = Set<String>.from(dayState.events)..add(_postMealEventKey);
        final updatedTargetState = DayNotificationState(count: dayState.count + 1, events: updatedTargetEvents);
        budget[targetDay] = updatedTargetState.toMap();
        transaction.update(doc, {
          _notificationBudgetField: _pruneNotificationBudget(budget),
          _postMealReservationField: {'day': targetDay, 'scheduledAtMillis': scheduledAt.millisecondsSinceEpoch, 'deviceId': deviceId},
        });
        return true;
      });
    } catch (error, stackTrace) {
      AppLogger.warning('AuthFirestoreService: Could not reserve the post-meal check-in slot', error: error, stackTrace: stackTrace);
      return false;
    }
  }

  @override
  Future<void> releasePostMealCheckInReservation(String deviceId) async {
    final doc = _userDoc;
    if (doc == null) return;
    final now = DateTime.now();

    try {
      await _db.runTransaction<void>((transaction) async {
        final profile = await transaction.get(doc);
        if (!profile.exists) return;

        final profileData = profile.data() as Map<String, dynamic>;
        final reservation = _readPostMealReservation(profileData[_postMealReservationField]);
        if (reservation == null || reservation.deviceId != deviceId) return;

        final budget = _readNotificationBudget(profileData[_notificationBudgetField]);
        if (reservation.scheduledAt.isAfter(now)) {
          final dayState = _readNotificationDay(budget[reservation.day]);
          final updatedEvents = Set<String>.from(dayState.events);
          if (updatedEvents.remove(_postMealEventKey)) {
            if (updatedEvents.isEmpty) {
              budget.remove(reservation.day);
            } else {
              budget[reservation.day] = DayNotificationState(count: updatedEvents.length, events: updatedEvents).toMap();
            }
          }
        }
        transaction.update(doc, {_notificationBudgetField: _pruneNotificationBudget(budget), _postMealReservationField: FieldValue.delete()});
      });
    } catch (error, stackTrace) {
      AppLogger.warning('AuthFirestoreService: Could not release the post-meal check-in reservation', error: error, stackTrace: stackTrace);
    }
  }

  static String _notificationDayKey(DateTime date, {required int timezoneOffsetMinutes}) {
    final localDate = date.toUtc().add(Duration(minutes: timezoneOffsetMinutes));
    return '${localDate.year.toString().padLeft(4, '0')}-${localDate.month.toString().padLeft(2, '0')}-${localDate.day.toString().padLeft(2, '0')}';
  }

  static int _profileTimezoneOffset(Map<String, dynamic> profileData, DateTime fallbackDate) {
    final offset = profileData['timezoneOffset'];
    return offset is num ? offset.toInt() : fallbackDate.timeZoneOffset.inMinutes;
  }

  static Map<String, dynamic> _readNotificationBudget(Object? raw) => raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};

  static Map<String, dynamic> _pruneNotificationBudget(Map<String, dynamic> budget) {
    final keys = budget.keys.toList()..sort();
    while (keys.length > 4) {
      budget.remove(keys.removeAt(0));
    }
    return budget;
  }

  static DayNotificationState _readNotificationDay(Object? raw) {
    if (raw is! Map) return const DayNotificationState(count: 0, events: {});
    return DayNotificationState.fromMap(Map<String, dynamic>.from(raw));
  }

  static _PostMealReservation? _readPostMealReservation(Object? raw) {
    if (raw is! Map || raw['day'] is! String || raw['scheduledAtMillis'] is! num || raw['deviceId'] is! String) return null;
    return _PostMealReservation(day: raw['day'] as String, scheduledAt: DateTime.fromMillisecondsSinceEpoch((raw['scheduledAtMillis'] as num).toInt()), deviceId: raw['deviceId'] as String);
  }

  @override
  Future<String?> uploadProfilePicture(File imageFile) async {
    try {
      final uid = _uid;
      if (uid == null) return null;
      final bytes = await imageFile.readAsBytes();
      final downloadUrl = await _storageService.uploadProfilePicture(bytes);

      if (downloadUrl != null && _uid == uid) {
        await updateAuthMetadata(uid: uid, data: {'photoUrl': downloadUrl});
      }
      return downloadUrl;
    } catch (e) {
      AppLogger.error('AuthFirestoreService: Error uploading profile picture', error: e);
      return null;
    }
  }
}
