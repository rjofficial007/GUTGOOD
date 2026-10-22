import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/infrastructure/platform/internet_connection_checker.dart';

void main() {
  group('InternetConnectionCheckerImpl', () {
    test('marks the connection offline after a failed retry', () async {
      var probeCount = 0;
      final checker = InternetConnectionCheckerImpl(
        probeConnection: () async {
          probeCount++;
          return false;
        },
        retryDelay: Duration.zero,
      );

      await checker.checkConnection();

      expect(probeCount, 2);
      expect(checker.isInternetAvailable.value, isFalse);
      checker.isInternetAvailable.dispose();
    });

    test('coalesces concurrent checks into one network probe', () async {
      final probeResult = Completer<bool>();
      var probeCount = 0;
      final checker = InternetConnectionCheckerImpl(
        probeConnection: () {
          probeCount++;
          return probeResult.future;
        },
      );

      final firstCheck = checker.checkConnection();
      final secondCheck = checker.checkConnection();

      expect(probeCount, 1);
      probeResult.complete(true);
      await Future.wait([firstCheck, secondCheck]);

      expect(checker.isInternetAvailable.value, isTrue);
      checker.isInternetAvailable.dispose();
    });

    test(
      'polling marks an established connection offline after repeated failures',
      () async {
        var reachable = true;
        var probeCount = 0;
        final checker = InternetConnectionCheckerImpl(
          probeConnection: () async {
            probeCount++;
            return reachable;
          },
          checkInterval: const Duration(milliseconds: 5),
          retryDelay: Duration.zero,
        );
        // The next check must be awaited after listener startup.
        // ignore: cascade_invocations
        checker.startListening();
        await checker.checkConnection();
        await Future<void>.delayed(Duration.zero);

        reachable = false;
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(probeCount, greaterThanOrEqualTo(3));
        expect(checker.isInternetAvailable.value, isFalse);
        checker
          ..stopListening()
          ..isInternetAvailable.dispose();
      },
    );

    test('notifies once when connectivity returns', () async {
      var reachable = false;
      var restoredCount = 0;
      final checker = InternetConnectionCheckerImpl(
        probeConnection: () async => reachable,
        retryDelay: Duration.zero,
        checkInterval: const Duration(days: 1),
      );
      // The follow-up check must be awaited after listener startup.
      // ignore: cascade_invocations
      checker.startListening(onConnectionRestored: () => restoredCount++);

      await checker.checkConnection();
      expect(checker.isInternetAvailable.value, isFalse);

      reachable = true;
      await checker.checkConnection();
      await checker.checkConnection();

      expect(checker.isInternetAvailable.value, isTrue);
      expect(restoredCount, 1);
      checker
        ..stopListening()
        ..isInternetAvailable.dispose();
    });
  });
}
