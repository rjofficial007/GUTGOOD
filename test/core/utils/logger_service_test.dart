import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/utils/logger_service.dart';

void main() {
  group('AppLogger Flags', () {
    tearDown(() {
      // Reset all flags to default (true) after each test
      AppLogger.enableAllLogs();
      AppLogger.configure(
        debug: true,
        info: true,
        success: true,
        warning: true,
        error: true,
        auth: true,
        firestore: true,
        ai: true,
        scanner: true,
        storage: true,
        insights: true,
        payments: true,
        premium: true,
        notifs: true,
        network: true,
        router: true,
        remoteConfig: true,
        theme: true,
        deepLink: true,
        lifecycle: true,
        mock: true,
        data: true,
      );
    });

    test('master enableAll flag toggles all logs', () {
      expect(AppLogger.enableAll, isTrue);

      AppLogger.disableAllLogs();
      expect(AppLogger.enableAll, isFalse);

      AppLogger.enableAllLogs();
      expect(AppLogger.enableAll, isTrue);
    });

    test('configure allows toggling individual log category flags', () {
      AppLogger.configure(debug: false, ai: false, firestore: false, data: false);

      expect(AppLogger.enableDebug, isFalse);
      expect(AppLogger.enableAi, isFalse);
      expect(AppLogger.enableFirestore, isFalse);
      expect(AppLogger.enableData, isFalse);

      // Other flags remain enabled
      expect(AppLogger.enableInfo, isTrue);
      expect(AppLogger.enableAuth, isTrue);
    });

    test('logging methods execute without error when logs are enabled or disabled', () {
      AppLogger.disableAllLogs();

      expect(() => AppLogger.debug('test debug'), returnsNormally);
      expect(() => AppLogger.info('test info'), returnsNormally);
      expect(() => AppLogger.success('test success'), returnsNormally);
      expect(() => AppLogger.warning('test warning'), returnsNormally);
      expect(() => AppLogger.error('test error'), returnsNormally);
      expect(() => AppLogger.auth('test auth'), returnsNormally);
      expect(() => AppLogger.firestore('test firestore'), returnsNormally);
      expect(() => AppLogger.ai('test ai'), returnsNormally);
      expect(() => AppLogger.scanner('test scanner'), returnsNormally);
      expect(() => AppLogger.storage('test storage'), returnsNormally);
      expect(() => AppLogger.insights('test insights'), returnsNormally);
      expect(() => AppLogger.payments('test payments'), returnsNormally);
      expect(() => AppLogger.premium('test premium'), returnsNormally);
      expect(() => AppLogger.notifs('test notifs'), returnsNormally);
      expect(() => AppLogger.network('test network'), returnsNormally);
      expect(() => AppLogger.router('test router'), returnsNormally);
      expect(() => AppLogger.remoteConfig('test remoteConfig'), returnsNormally);
      expect(() => AppLogger.theme('test theme'), returnsNormally);
      expect(() => AppLogger.deepLink('test deepLink'), returnsNormally);
      expect(() => AppLogger.lifecycle('test lifecycle'), returnsNormally);
      expect(() => AppLogger.mock('test mock'), returnsNormally);
      expect(() => AppLogger.data('TestScreen', {'key': 'val'}), returnsNormally);
    });
  });
}
