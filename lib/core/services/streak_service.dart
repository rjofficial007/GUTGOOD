import 'package:gutgood/core/utils/logger_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class StreakService {
  int get currentStreak;
  int get longestStreak;
  String? get lastActiveDate;
  String get todayDateKey;
  
  /// Increments streak if it's a new day, or initializes it.
  /// Does nothing if already active today.
  Future<void> markActivityToday();
  
  /// Reconciles local streak with cloud profile data.
  Future<void> syncWithRemote({required int remoteStreak, required int remoteLongest, required String? remoteLastDate});
}

class StreakServiceImpl implements StreakService {
  StreakServiceImpl({required SharedPreferences prefs}) : _prefs = prefs;
  
  final SharedPreferences _prefs;
  
  static const _keyStreak = 'streak_current';
  static const _keyLongest = 'streak_longest';
  static const _keyLastDate = 'streak_last_active_date';

  /// Uses the same UTC-plus-offset calendar date as the backend streak logic.
  @override
  String get todayDateKey => _dateKeyFor(DateTime.now());

  static String _dateKeyFor(DateTime value) {
    final offset = value.timeZoneOffset;
    return value.toUtc().add(offset).toIso8601String().split('T').first;
  }

  static DateTime? _dateFromKey(String value) {
    final parsed = DateTime.tryParse('${value}T00:00:00Z');
    if (parsed == null) return null;
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  @override
  int get currentStreak {
    final rawStreak = _prefs.getInt(_keyStreak) ?? 0;
    final lastDate = lastActiveDate;
    if (lastDate == null || rawStreak == 0) return 0;

    try {
      final lastMidnight = _dateFromKey(lastDate);
      final todayMidnight = _dateFromKey(todayDateKey);
      if (lastMidnight == null || todayMidnight == null) return 0;
      final diff = todayMidnight.difference(lastMidnight).inDays;

      if (diff > 1) return 0;
      return rawStreak;
    } catch (_) {
      return 0;
    }
  }

  @override
  int get longestStreak => _prefs.getInt(_keyLongest) ?? 0;

  @override
  String? get lastActiveDate => _prefs.getString(_keyLastDate);

  @override
  Future<void> markActivityToday() async {
    final today = todayDateKey;
    final lastDate = lastActiveDate;
    
    if (lastDate == today) {
      AppLogger.debug('StreakService: Already active today ($today)');
      return;
    }

    var nextStreak = 1;
    
    if (lastDate != null) {
      final yesterday = _dateFromKey(today)!
          .subtract(const Duration(days: 1))
          .toIso8601String()
          .split('T')
          .first;
      
      if (lastDate == yesterday) {
        nextStreak = currentStreak + 1;
      }
    }

    AppLogger.info('StreakService: Activity recorded! Streak: $nextStreak (Day: $today)');
    
    await _prefs.setInt(_keyStreak, nextStreak);
    await _prefs.setString(_keyLastDate, today);
    
    if (nextStreak > longestStreak) {
      await _prefs.setInt(_keyLongest, nextStreak);
    }
  }

  @override
  Future<void> syncWithRemote({required int remoteStreak, required int remoteLongest, required String? remoteLastDate}) async {
    if (remoteLastDate != null) {
      final localLastDate = lastActiveDate;

      // If remote has a newer activity date, or the same date but a higher streak, trust remote.
      // This handles multi-device sync.
      final shouldUpdate = localLastDate == null ||
          remoteLastDate.compareTo(localLastDate) > 0 ||
          (remoteLastDate == localLastDate && remoteStreak > currentStreak);

      if (shouldUpdate) {
        AppLogger.debug('StreakService: Syncing with remote data ($remoteLastDate, streak: $remoteStreak)');
        await _prefs.setInt(_keyStreak, remoteStreak);
        await _prefs.setString(_keyLastDate, remoteLastDate);
      }
    }

    final bestRemoteStreak = remoteLongest > remoteStreak ? remoteLongest : remoteStreak;
    if (bestRemoteStreak > longestStreak) {
      await _prefs.setInt(_keyLongest, bestRemoteStreak);
    }
  }
}
