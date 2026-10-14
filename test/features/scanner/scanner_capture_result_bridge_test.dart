import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/features/scanner/presentation/utils/scanner_capture_result_bridge.dart';

void main() {
  group('ScannerCaptureResultBridge', () {
    test('delivers a captured image result once', () async {
      final request = ScannerCaptureResultBridge.register();
      final result = {
        'type': 'food',
        'bytes': [1, 2, 3],
      };

      expect(ScannerCaptureResultBridge.complete(request.id, result), isTrue);
      expect(await request.result, same(result));
      expect(ScannerCaptureResultBridge.complete(request.id, null), isFalse);
      request.dispose();
    });

    test(
      'uses the route result when scanner closes without a capture',
      () async {
        final request = ScannerCaptureResultBridge.register();
        final navigationResult = Completer<Object?>();
        request.observeNavigation(navigationResult.future);

        navigationResult.complete(null);

        expect(await request.result, isNull);
        request.dispose();
      },
    );

    test('cancelling a pending request resolves it with null', () async {
      final request = ScannerCaptureResultBridge.register();
      final disposedRequest = request..dispose();

      expect(await disposedRequest.result, isNull);
      expect(
        ScannerCaptureResultBridge.complete(disposedRequest.id, {
          'bytes': [1],
        }),
        isFalse,
      );
    });
  });
}
