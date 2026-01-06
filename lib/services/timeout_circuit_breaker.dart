import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';

/// Circuit breaker states
enum CircuitBreakerState { closed, open, halfOpen }

/// Circuit breaker configuration
class CircuitBreakerConfig {
  final int failureThreshold;
  final Duration timeout;
  final Duration resetTimeout;
  final int maxRetries;
  final Duration retryDelay;

  const CircuitBreakerConfig({
    this.failureThreshold = 5,
    this.timeout = const Duration(seconds: 10),
    this.resetTimeout = const Duration(seconds: 30),
    this.maxRetries = 3,
    this.retryDelay = const Duration(milliseconds: 100),
  });
}

/// Circuit breaker statistics
class CircuitBreakerStats {
  final String name;
  final CircuitBreakerState state;
  final int failureCount;
  final int successCount;
  final int totalRequests;
  final DateTime? lastFailureTime;
  final DateTime? lastSuccessTime;
  final Duration averageResponseTime;

  CircuitBreakerStats({
    required this.name,
    required this.state,
    required this.failureCount,
    required this.successCount,
    required this.totalRequests,
    this.lastFailureTime,
    this.lastSuccessTime,
    required this.averageResponseTime,
  });

  double get failureRate =>
      totalRequests > 0 ? failureCount / totalRequests : 0.0;

  double get successRate =>
      totalRequests > 0 ? successCount / totalRequests : 0.0;
}

/// Operation result wrapper
class OperationResult<T> {
  final T? result;
  final Object? error;
  final StackTrace? stackTrace;
  final Duration duration;
  final bool isSuccess;
  final bool isTimeout;
  final bool isCircuitBreakerOpen;

  OperationResult._({
    this.result,
    this.error,
    this.stackTrace,
    required this.duration,
    required this.isSuccess,
    required this.isTimeout,
    required this.isCircuitBreakerOpen,
  });

  factory OperationResult.success(T result, Duration duration) {
    return OperationResult._(
      result: result,
      duration: duration,
      isSuccess: true,
      isTimeout: false,
      isCircuitBreakerOpen: false,
    );
  }

  factory OperationResult.failure(
    Object error,
    StackTrace stackTrace,
    Duration duration, {
    bool isTimeout = false,
    bool isCircuitBreakerOpen = false,
  }) {
    return OperationResult._(
      error: error,
      stackTrace: stackTrace,
      duration: duration,
      isSuccess: false,
      isTimeout: isTimeout,
      isCircuitBreakerOpen: isCircuitBreakerOpen,
    );
  }
}

/// Circuit breaker implementation
class CircuitBreaker {
  final String name;
  final CircuitBreakerConfig config;

  CircuitBreakerState _state = CircuitBreakerState.closed;
  int _failureCount = 0;
  int _successCount = 0;
  int _totalRequests = 0;
  DateTime? _lastFailureTime;
  DateTime? _lastSuccessTime;
  DateTime? _lastStateChangeTime;
  final List<Duration> _responseTimes = [];
  Timer? _resetTimer;

  CircuitBreaker({
    required this.name,
    required this.config,
  }) {
    _lastStateChangeTime = DateTime.now();
  }

  /// Execute an operation with circuit breaker protection
  Future<OperationResult<T>> execute<T>(Future<T> Function() operation) async {
    _totalRequests++;

    // Check if circuit breaker is open
    if (_state == CircuitBreakerState.open) {
      if (_shouldAttemptReset()) {
        _transitionToHalfOpen();
      } else {
        return OperationResult.failure(
          CircuitBreakerOpenException(name),
          StackTrace.current,
          Duration.zero,
          isCircuitBreakerOpen: true,
        );
      }
    }

    final stopwatch = Stopwatch()..start();

    try {
      // Execute operation with timeout
      final result = await operation().timeout(
        config.timeout,
        onTimeout: () {
          throw TimeoutException('Operation timed out', config.timeout);
        },
      );

      stopwatch.stop();
      _recordSuccess(stopwatch.elapsed);

      return OperationResult.success(result, stopwatch.elapsed);
    } catch (error, stackTrace) {
      stopwatch.stop();
      final isTimeout = error is TimeoutException;

      _recordFailure(stopwatch.elapsed);

      return OperationResult.failure(
        error,
        stackTrace,
        stopwatch.elapsed,
        isTimeout: isTimeout,
      );
    }
  }

  /// Execute operation with retry logic
  Future<OperationResult<T>> executeWithRetry<T>(
    Future<T> Function() operation,
  ) async {
    int attempts = 0;
    OperationResult<T>? lastResult;

    while (attempts < config.maxRetries) {
      attempts++;

      lastResult = await execute(operation);

      if (lastResult.isSuccess || lastResult.isCircuitBreakerOpen) {
        return lastResult;
      }

      // Don't retry on timeout or if this is the last attempt
      if (lastResult.isTimeout || attempts >= config.maxRetries) {
        break;
      }

      // Wait before retry with exponential backoff
      final delay = Duration(
        milliseconds: config.retryDelay.inMilliseconds * (1 << (attempts - 1)),
      );
      await Future.delayed(delay);
    }

    return lastResult!;
  }

  /// Record successful operation
  void _recordSuccess(Duration duration) {
    _successCount++;
    _lastSuccessTime = DateTime.now();
    _responseTimes.add(duration);

    // Keep only recent response times (last 100)
    if (_responseTimes.length > 100) {
      _responseTimes.removeAt(0);
    }

    if (_state == CircuitBreakerState.halfOpen) {
      _transitionToClosed();
    }
  }

  /// Record failed operation
  void _recordFailure(Duration duration) {
    _failureCount++;
    _lastFailureTime = DateTime.now();
    _responseTimes.add(duration);

    // Keep only recent response times (last 100)
    if (_responseTimes.length > 100) {
      _responseTimes.removeAt(0);
    }

    if (_state == CircuitBreakerState.closed ||
        _state == CircuitBreakerState.halfOpen) {
      if (_failureCount >= config.failureThreshold) {
        _transitionToOpen();
      }
    }
  }

  /// Check if we should attempt to reset the circuit breaker
  bool _shouldAttemptReset() {
    if (_lastStateChangeTime == null) return false;

    final timeSinceOpen = DateTime.now().difference(_lastStateChangeTime!);
    return timeSinceOpen >= config.resetTimeout;
  }

  /// Transition to closed state
  void _transitionToClosed() {
    if (_state != CircuitBreakerState.closed) {
      _state = CircuitBreakerState.closed;
      _failureCount = 0;
      _lastStateChangeTime = DateTime.now();
      _resetTimer?.cancel();

      if (kDebugMode) {
        debugPrint('CircuitBreaker[$name]: Transitioned to CLOSED');
      }
    }
  }

  /// Transition to open state
  void _transitionToOpen() {
    if (_state != CircuitBreakerState.open) {
      _state = CircuitBreakerState.open;
      _lastStateChangeTime = DateTime.now();

      // Set timer to automatically transition to half-open
      _resetTimer?.cancel();
      _resetTimer = Timer(config.resetTimeout, () {
        _transitionToHalfOpen();
      });

      if (kDebugMode) {
        debugPrint('CircuitBreaker[$name]: Transitioned to OPEN');
      }
    }
  }

  /// Transition to half-open state
  void _transitionToHalfOpen() {
    if (_state != CircuitBreakerState.halfOpen) {
      _state = CircuitBreakerState.halfOpen;
      _lastStateChangeTime = DateTime.now();
      _resetTimer?.cancel();

      if (kDebugMode) {
        debugPrint('CircuitBreaker[$name]: Transitioned to HALF-OPEN');
      }
    }
  }

  /// Get current statistics
  CircuitBreakerStats getStats() {
    final averageResponseTime = _responseTimes.isEmpty
        ? Duration.zero
        : Duration(
            microseconds: _responseTimes
                    .map((d) => d.inMicroseconds)
                    .reduce((a, b) => a + b) ~/
                _responseTimes.length,
          );

    return CircuitBreakerStats(
      name: name,
      state: _state,
      failureCount: _failureCount,
      successCount: _successCount,
      totalRequests: _totalRequests,
      lastFailureTime: _lastFailureTime,
      lastSuccessTime: _lastSuccessTime,
      averageResponseTime: averageResponseTime,
    );
  }

  /// Reset circuit breaker statistics
  void reset() {
    _state = CircuitBreakerState.closed;
    _failureCount = 0;
    _successCount = 0;
    _totalRequests = 0;
    _lastFailureTime = null;
    _lastSuccessTime = null;
    _lastStateChangeTime = DateTime.now();
    _responseTimes.clear();
    _resetTimer?.cancel();
  }

  /// Dispose resources
  void dispose() {
    _resetTimer?.cancel();
    _responseTimes.clear();
  }
}

/// Timeout and circuit breaker manager
class TimeoutCircuitBreakerManager {
  static final TimeoutCircuitBreakerManager _instance =
      TimeoutCircuitBreakerManager._internal();
  factory TimeoutCircuitBreakerManager() => _instance;
  TimeoutCircuitBreakerManager._internal();

  final Map<String, CircuitBreaker> _circuitBreakers = {};
  final Map<String, Timer> _activeTimeouts = {};
  final Map<String, Completer<void>> _pendingOperations = {};

  /// Get or create a circuit breaker
  CircuitBreaker getCircuitBreaker(
    String name, {
    CircuitBreakerConfig? config,
  }) {
    return _circuitBreakers.putIfAbsent(
      name,
      () => CircuitBreaker(
        name: name,
        config: config ?? const CircuitBreakerConfig(),
      ),
    );
  }

  /// Execute operation with timeout and circuit breaker protection
  Future<T> executeWithProtection<T>(
    String operationName,
    Future<T> Function() operation, {
    CircuitBreakerConfig? config,
    bool enableRetry = false,
  }) async {
    final circuitBreaker = getCircuitBreaker(operationName, config: config);

    final result = enableRetry
        ? await circuitBreaker.executeWithRetry(operation)
        : await circuitBreaker.execute(operation);

    if (result.isSuccess) {
      return result.result!;
    } else {
      throw result.error!;
    }
  }

  /// Execute operation with custom timeout
  Future<T> executeWithTimeout<T>(
    Future<T> Function() operation,
    Duration timeout, {
    String? operationId,
  }) async {
    final id =
        operationId ?? 'timeout_${DateTime.now().millisecondsSinceEpoch}';
    final completer = Completer<T>();
    _pendingOperations[id] = Completer<void>();

    // Set up timeout
    final timer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException('Operation timed out', timeout),
        );
      }
      _cleanup(id);
    });

    _activeTimeouts[id] = timer;

    try {
      final result = await operation();

      if (!completer.isCompleted) {
        completer.complete(result);
      }

      return await completer.future;
    } catch (error) {
      if (!completer.isCompleted) {
        completer.completeError(error);
      }
      rethrow;
    } finally {
      _cleanup(id);
    }
  }

  /// Cancel operation by ID
  void cancelOperation(String operationId) {
    final timer = _activeTimeouts[operationId];
    timer?.cancel();

    final completer = _pendingOperations[operationId];
    if (completer != null && !completer.isCompleted) {
      completer.completeError(
        const OperationCancelledException('Operation was cancelled'),
      );
    }

    _cleanup(operationId);
  }

  /// Cancel all pending operations
  void cancelAllOperations() {
    final operationIds = List<String>.from(_activeTimeouts.keys);
    for (final id in operationIds) {
      cancelOperation(id);
    }
  }

  /// Get statistics for all circuit breakers
  Map<String, CircuitBreakerStats> getAllStats() {
    return _circuitBreakers.map(
      (name, breaker) => MapEntry(name, breaker.getStats()),
    );
  }

  /// Get statistics for specific circuit breaker
  CircuitBreakerStats? getStats(String name) {
    return _circuitBreakers[name]?.getStats();
  }

  /// Reset specific circuit breaker
  void resetCircuitBreaker(String name) {
    _circuitBreakers[name]?.reset();
  }

  /// Reset all circuit breakers
  void resetAllCircuitBreakers() {
    for (final breaker in _circuitBreakers.values) {
      breaker.reset();
    }
  }

  /// Clean up resources for an operation
  void _cleanup(String operationId) {
    _activeTimeouts.remove(operationId)?.cancel();
    final completer = _pendingOperations.remove(operationId);
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

  /// Get active operation count
  int get activeOperationCount => _activeTimeouts.length;

  /// Get circuit breaker count
  int get circuitBreakerCount => _circuitBreakers.length;

  /// Dispose all resources
  void dispose() {
    // Cancel all active timeouts
    for (final timer in _activeTimeouts.values) {
      timer.cancel();
    }
    _activeTimeouts.clear();

    // Complete all pending operations
    for (final completer in _pendingOperations.values) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
    _pendingOperations.clear();

    // Dispose all circuit breakers
    for (final breaker in _circuitBreakers.values) {
      breaker.dispose();
    }
    _circuitBreakers.clear();
  }
}

/// Exception thrown when circuit breaker is open
class CircuitBreakerOpenException implements Exception {
  final String circuitBreakerName;

  const CircuitBreakerOpenException(this.circuitBreakerName);

  @override
  String toString() =>
      'CircuitBreakerOpenException: Circuit breaker "$circuitBreakerName" is open';
}

/// Exception thrown when operation is cancelled
class OperationCancelledException implements Exception {
  final String message;

  const OperationCancelledException(this.message);

  @override
  String toString() => 'OperationCancelledException: $message';
}

/// Exception thrown when operation times out
class TimeoutException implements Exception {
  final String message;
  final Duration timeout;

  const TimeoutException(this.message, this.timeout);

  @override
  String toString() =>
      'TimeoutException: $message (timeout: ${timeout.inMilliseconds}ms)';
}

/// Convenience extensions for adding timeout and circuit breaker protection
extension FutureTimeoutExtension<T> on Future<T> {
  /// Add timeout protection to any Future
  Future<T> withTimeout(Duration timeout, {String? operationId}) {
    return TimeoutCircuitBreakerManager().executeWithTimeout(
      () => this,
      timeout,
      operationId: operationId,
    );
  }

  /// Add circuit breaker protection to any Future
  Future<T> withCircuitBreaker(
    String operationName, {
    CircuitBreakerConfig? config,
    bool enableRetry = false,
  }) {
    return TimeoutCircuitBreakerManager().executeWithProtection(
      operationName,
      () => this,
      config: config,
      enableRetry: enableRetry,
    );
  }

  /// Add both timeout and circuit breaker protection
  Future<T> withProtection(
    String operationName,
    Duration timeout, {
    CircuitBreakerConfig? config,
    bool enableRetry = false,
  }) {
    return TimeoutCircuitBreakerManager().executeWithProtection(
      operationName,
      () => withTimeout(timeout),
      config: config,
      enableRetry: enableRetry,
    );
  }
}
