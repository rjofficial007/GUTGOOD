import 'package:gutgood/core/utils/logger_service.dart';

/// Small in-memory timing recorder for one user-visible AI request.
class AiRequestMetrics {
  AiRequestMetrics({required this.mode, required this.hasImage})
    : requestId = DateTime.now().microsecondsSinceEpoch.toString(),
      _total = Stopwatch()..start();

  final String requestId;
  final String mode;
  final bool hasImage;
  final Stopwatch _total;
  final Map<String, int> _stages = {};
  bool _firstTokenRecorded = false;
  bool _finished = false;

  void recordStage(String stage, Duration elapsed) {
    _stages[stage] = elapsed.inMilliseconds;
    AppLogger.ai(
      'AI_PERF request=$requestId stage=$stage ms=${elapsed.inMilliseconds}',
    );
  }

  void markFirstToken() {
    if (_firstTokenRecorded) return;
    _firstTokenRecorded = true;
    recordStage('ttft', _total.elapsed);
  }

  void finish() {
    if (_finished) return;
    _finished = true;
    _total.stop();
    AppLogger.ai(
      'AI_PERF request=$requestId mode=$mode hasImage=$hasImage '
      'ttftMs=${_stages['ttft'] ?? -1} totalMs=${_total.elapsedMilliseconds} '
      'stages=$_stages',
    );
  }

  static void logStage(String stage, Duration elapsed, {String? mode}) {
    AppLogger.ai(
      'AI_PERF stage=$stage mode=${mode ?? 'unknown'} ms=${elapsed.inMilliseconds}',
    );
  }
}
