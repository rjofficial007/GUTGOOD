import 'dart:async';

/// Delivers a captured image to the screen that opened the scanner.
///
/// A scanner can be presented on the root navigator while its caller lives in
/// a nested shell navigator. In that case, popping the root route can dismiss
/// the scanner without consistently completing the caller's GoRouter push
/// future. This short-lived bridge carries the result independently; the
/// route future is still observed so backing out of the scanner cancels the
/// request.
class ScannerCaptureResultBridge {
  ScannerCaptureResultBridge._();

  static int _sequence = 0;
  static final Map<String, Completer<Object?>> _pending = {};

  static ScannerCaptureRequest register() {
    final id = '${DateTime.now().microsecondsSinceEpoch}-${_sequence++}';
    final completer = Completer<Object?>();
    _pending[id] = completer;
    return ScannerCaptureRequest._(id, completer.future);
  }

  static bool complete(String id, Object? result) {
    final completer = _pending.remove(id);
    if (completer == null || completer.isCompleted) return false;
    completer.complete(result);
    return true;
  }

  static bool completeError(String id, Object error, StackTrace stackTrace) {
    final completer = _pending.remove(id);
    if (completer == null || completer.isCompleted) return false;
    completer.completeError(error, stackTrace);
    return true;
  }

  static void cancel(String id) {
    final completer = _pending.remove(id);
    if (completer != null && !completer.isCompleted) completer.complete(null);
  }
}

class ScannerCaptureRequest {
  const ScannerCaptureRequest._(this.id, this.result);

  final String id;
  final Future<Object?> result;

  /// Uses the route result as a fallback for cancellation or scanner routes
  /// that finish without returning an image.
  void observeNavigation(Future<Object?> navigationResult) {
    unawaited(
      navigationResult.then<void>(
        (result) => ScannerCaptureResultBridge.complete(id, result),
        onError: (Object error, StackTrace stackTrace) =>
            ScannerCaptureResultBridge.completeError(id, error, stackTrace),
      ),
    );
  }

  void dispose() => ScannerCaptureResultBridge.cancel(id);
}
