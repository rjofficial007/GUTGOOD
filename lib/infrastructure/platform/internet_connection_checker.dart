import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:gutgood/core/utils/logger_service.dart';

enum InternetConnectionStatus { connected, disconnected }

typedef InternetConnectionProbe = Future<bool> Function();

abstract class InternetConnectionChecker {
  ValueNotifier<bool> get isInternetAvailable;
  void startListening({VoidCallback? onConnectionRestored});
  void pauseListening();
  void stopListening();
  Future<void> checkConnection();
}

class InternetConnectionCheckerImpl implements InternetConnectionChecker {
  InternetConnectionCheckerImpl({
    InternetConnectionProbe? probeConnection,
    Duration checkInterval = const Duration(seconds: 10),
    Duration retryDelay = const Duration(seconds: 2),
  }) : _checker = _InternalChecker.createInstance(
         probeConnection: probeConnection,
         checkInterval: checkInterval,
       ),
       _retryDelay = retryDelay;

  @override
  final ValueNotifier<bool> isInternetAvailable = ValueNotifier<bool>(true);

  final _InternalChecker _checker;
  final Duration _retryDelay;
  // This subscription is cancelled when listening pauses or stops.
  // ignore: cancel_subscriptions
  StreamSubscription<InternetConnectionStatus>? _subscription;
  Future<void>? _connectionCheck;
  VoidCallback? _onConnectionRestored;
  int _checkGeneration = 0;
  int _failureCount = 0;
  static const int _maxFailuresBeforeOffline = 2;

  @override
  void startListening({VoidCallback? onConnectionRestored}) {
    if (onConnectionRestored != null) {
      _onConnectionRestored = onConnectionRestored;
    }
    if (_subscription != null) return;

    AppLogger.network('Starting connectivity listener');
    // Probe immediately so a cold start without connectivity resolves in
    // seconds instead of after two poll cycles (~20s+ of false "online").
    unawaited(checkConnection());
    _subscription = _checker.onStatusChange.listen((status) {
      final connected = (status == InternetConnectionStatus.connected);

      if (connected) {
        _markConnected();
      } else {
        _failureCount++;
        if (_failureCount >= _maxFailuresBeforeOffline) _markDisconnected();
      }
    });
  }

  @override
  void pauseListening() => _stopListening(clearRestorationCallback: false);

  @override
  void stopListening() => _stopListening(clearRestorationCallback: true);

  void _stopListening({required bool clearRestorationCallback}) {
    final subscription = _subscription;
    _subscription = null;
    if (clearRestorationCallback) _onConnectionRestored = null;
    // Ignore checks that started before the app went to the background. Clear
    // the shared probe as well so the next foreground check starts fresh.
    _checkGeneration++;
    _connectionCheck = null;
    _checker.invalidateActiveProbe();
    if (subscription != null) unawaited(subscription.cancel());
  }

  @override
  Future<void> checkConnection() async {
    final activeCheck = _connectionCheck;
    if (activeCheck != null) {
      await activeCheck;
      return;
    }

    final generation = _checkGeneration;
    final check = _checkConnection(generation);
    _connectionCheck = check;
    try {
      await check;
    } finally {
      if (identical(_connectionCheck, check)) _connectionCheck = null;
    }
  }

  Future<void> _checkConnection(int generation) async {
    final connected = await _checker.hasConnection;
    if (generation != _checkGeneration) return;
    if (connected) {
      _markConnected();
      return;
    }
    // One retry before declaring loss: a single failed probe (e.g. on app
    // resume) is often a waking radio, not a dead network.
    await Future<void>.delayed(_retryDelay);
    final connectedAfterRetry = await _checker.hasConnection;
    if (generation != _checkGeneration) return;
    if (connectedAfterRetry) {
      _markConnected();
    } else {
      _markDisconnected();
    }
  }

  void _markConnected() {
    _failureCount = 0;
    if (isInternetAvailable.value) return;

    isInternetAvailable.value = true;
    AppLogger.network('Connected');
    _onConnectionRestored?.call();
  }

  void _markDisconnected() {
    _failureCount = _maxFailuresBeforeOffline;
    if (!isInternetAvailable.value) return;

    isInternetAvailable.value = false;
    AppLogger.network('Disconnected');
  }
}

class _InternalChecker {
  _InternalChecker.createInstance({
    InternetConnectionProbe? probeConnection,
    this.checkInterval = const Duration(seconds: 10),
  })
    : _probeConnection = probeConnection {
    _statusController.onListen = _startPolling;
    _statusController.onCancel = () {
      _pollGeneration++;
      _timerHandle?.cancel();
      _timerHandle = null;
    };
  }
  final InternetConnectionProbe? _probeConnection;
  final Duration checkInterval;
  Future<bool>? _activeProbe;

  static const List<String> _probeHosts = [
    'one.one.one.one',
    'dns.google',
    'firestore.googleapis.com',
  ];

  Future<bool> get hasConnection {
    final activeProbe = _activeProbe;
    if (activeProbe != null) return activeProbe;

    final injectedProbe = _probeConnection;
    final probe = injectedProbe == null
        ? _probeInternetHosts()
        : _runInjectedProbe(injectedProbe);
    _activeProbe = probe;
    return probe.whenComplete(() {
      if (identical(_activeProbe, probe)) _activeProbe = null;
    });
  }

  void invalidateActiveProbe() {
    // The socket probes cannot be cancelled reliably across platforms. Drop
    // the cached future so a resumed app can start a new probe immediately.
    _activeProbe = null;
  }

  Future<bool> _runInjectedProbe(InternetConnectionProbe probe) async {
    try {
      return await probe();
    } catch (_) {
      return false;
    }
  }

  Future<bool> _probeInternetHosts() async {
    try {
      // A successful TCP connection alone can pass through a captive portal
      // or interception proxy. Complete TLS to a known HTTPS host instead;
      // this also resolves through the device's IPv4/IPv6 DNS configuration.
      final attempts = _probeHosts.map(_isReachable).toList();
      if (attempts.isEmpty) return false;

      final result = Completer<bool>();
      var failuresRemaining = attempts.length;
      for (final attempt in attempts) {
        unawaited(attempt.then((reachable) {
          if (reachable) {
            if (!result.isCompleted) result.complete(true);
          } else {
            failuresRemaining--;
            if (failuresRemaining == 0 && !result.isCompleted) {
              result.complete(false);
            }
          }
        }));
      }
      return await result.future;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _isReachable(String host) async {
    try {
      final socket = await SecureSocket.connect(
        host,
        443,
        timeout: const Duration(seconds: 3),
      );
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  Timer? _timerHandle;
  int _pollGeneration = 0;
  final StreamController<InternetConnectionStatus> _statusController =
      StreamController.broadcast();

  Stream<InternetConnectionStatus> get onStatusChange =>
      _statusController.stream;

  void _startPolling() {
    final generation = ++_pollGeneration;
    unawaited(_maybeEmitStatusUpdate(generation));
  }

  Future<void> _maybeEmitStatusUpdate(int generation) async {
    _timerHandle?.cancel();
    final currentStatus = await hasConnection
        ? InternetConnectionStatus.connected
        : InternetConnectionStatus.disconnected;
    if (generation != _pollGeneration) return;
    // Emit every probe result, including repeated failures. The public
    // checker needs consecutive failures to distinguish a transient drop
    // from a sustained outage.
    if (_statusController.hasListener) {
      _statusController.add(currentStatus);
    }
    if (_statusController.hasListener) {
      _timerHandle = Timer(
        checkInterval,
        () => _maybeEmitStatusUpdate(generation),
      );
    }
  }
}
