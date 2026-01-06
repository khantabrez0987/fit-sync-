import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'error_boundary.dart';

/// Enum for provider initialization states
enum ProviderInitializationState {
  notStarted,
  initializing,
  initialized,
  failed,
  degraded,
}

/// Base class for resilient providers with error handling
abstract class ResilientProvider extends ChangeNotifier {
  ProviderInitializationState _initializationState =
      ProviderInitializationState.notStarted;
  String? _lastError;
  DateTime? _lastErrorTime;
  int _retryCount = 0;
  static const int maxRetries = 3;
  static const Duration retryDelay = Duration(seconds: 2);

  ProviderInitializationState get initializationState => _initializationState;
  String? get lastError => _lastError;
  DateTime? get lastErrorTime => _lastErrorTime;
  int get retryCount => _retryCount;
  bool get isInitialized =>
      _initializationState == ProviderInitializationState.initialized;
  bool get hasFailed =>
      _initializationState == ProviderInitializationState.failed;
  bool get isDegraded =>
      _initializationState == ProviderInitializationState.degraded;

  /// Initialize the provider with error handling and retries
  Future<void> initializeWithErrorHandling() async {
    if (_initializationState == ProviderInitializationState.initializing) {
      return; // Already initializing
    }

    _setInitializationState(ProviderInitializationState.initializing);
    _clearError();

    try {
      await performInitialization();
      _setInitializationState(ProviderInitializationState.initialized);
      _retryCount = 0;
    } catch (error, stackTrace) {
      await _handleInitializationError(error, stackTrace);
    }
  }

  /// Abstract method for actual initialization logic
  Future<void> performInitialization();

  /// Abstract method for graceful degradation
  Future<void> enableGracefulDegradation();

  /// Handle initialization errors with retry logic
  Future<void> _handleInitializationError(
      Object error, StackTrace stackTrace) async {
    _setError(error.toString());

    // Report error to error boundary system
    ErrorBoundaryService().handleError(
      error,
      stackTrace,
      '${runtimeType}_initialization',
    );

    if (_retryCount < maxRetries) {
      _retryCount++;

      // Wait before retrying
      await Future.delayed(retryDelay * _retryCount);

      // Retry initialization
      await initializeWithErrorHandling();
    } else {
      // Max retries reached, try graceful degradation
      try {
        await enableGracefulDegradation();
        _setInitializationState(ProviderInitializationState.degraded);
      } catch (degradationError) {
        _setInitializationState(ProviderInitializationState.failed);
      }
    }
  }

  /// Execute operation with error isolation
  Future<T?> executeWithErrorIsolation<T>(
    Future<T> Function() operation,
    String operationName, {
    T? fallbackValue,
  }) async {
    try {
      return await operation();
    } catch (error, stackTrace) {
      // Report error but don't crash
      ErrorBoundaryService().handleError(
        error,
        stackTrace,
        '${runtimeType}_$operationName',
      );

      _setError('$operationName failed: $error');
      return fallbackValue;
    }
  }

  /// Execute operation with timeout and error handling
  Future<T?> executeWithTimeout<T>(
    Future<T> Function() operation,
    String operationName,
    Duration timeout, {
    T? fallbackValue,
  }) async {
    try {
      return await operation().timeout(timeout);
    } on TimeoutException {
      final error =
          'Operation $operationName timed out after ${timeout.inSeconds}s';
      ErrorBoundaryService().handleError(
        TimeoutException(error),
        StackTrace.current,
        '${runtimeType}_timeout',
      );
      _setError(error);
      return fallbackValue;
    } catch (error, stackTrace) {
      ErrorBoundaryService().handleError(
        error,
        stackTrace,
        '${runtimeType}_$operationName',
      );
      _setError('$operationName failed: $error');
      return fallbackValue;
    }
  }

  /// Reset provider state and retry initialization
  Future<void> reset() async {
    _retryCount = 0;
    _clearError();
    await initializeWithErrorHandling();
  }

  void _setInitializationState(ProviderInitializationState state) {
    _initializationState = state;
    notifyListeners();
  }

  void _setError(String error) {
    _lastError = error;
    _lastErrorTime = DateTime.now();
    notifyListeners();
  }

  void _clearError() {
    _lastError = null;
    _lastErrorTime = null;
    notifyListeners();
  }
}

/// Wrapper widget for providers with error boundaries
class ResilientProviderWrapper<T extends ResilientProvider>
    extends StatefulWidget {
  final T Function() create;
  final Widget child;
  final String providerName;
  final Widget Function(BuildContext context, T provider)? loadingBuilder;
  final Widget Function(BuildContext context, T provider, String error)?
      errorBuilder;
  final Widget Function(BuildContext context, T provider)? degradedBuilder;

  const ResilientProviderWrapper({
    super.key,
    required this.create,
    required this.child,
    required this.providerName,
    this.loadingBuilder,
    this.errorBuilder,
    this.degradedBuilder,
  });

  @override
  State<ResilientProviderWrapper<T>> createState() =>
      _ResilientProviderWrapperState<T>();
}

class _ResilientProviderWrapperState<T extends ResilientProvider>
    extends State<ResilientProviderWrapper<T>> {
  late T _provider;

  @override
  void initState() {
    super.initState();
    _provider = widget.create();
    _provider.initializeWithErrorHandling();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<T>.value(
      value: _provider,
      child: ProviderErrorBoundary(
        providerName: widget.providerName,
        child: Consumer<T>(
          builder: (context, provider, child) {
            switch (provider.initializationState) {
              case ProviderInitializationState.notStarted:
              case ProviderInitializationState.initializing:
                return widget.loadingBuilder?.call(context, provider) ??
                    _buildDefaultLoadingWidget();

              case ProviderInitializationState.failed:
                return widget.errorBuilder?.call(context, provider,
                        provider.lastError ?? 'Unknown error') ??
                    _buildDefaultErrorWidget(provider);

              case ProviderInitializationState.degraded:
                return widget.degradedBuilder?.call(context, provider) ??
                    _buildDefaultDegradedWidget(provider);

              case ProviderInitializationState.initialized:
                return widget.child;
            }
          },
        ),
      ),
    );
  }

  Widget _buildDefaultLoadingWidget() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            'Loading ${widget.providerName}...',
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultErrorWidget(T provider) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline,
            size: 48,
            color: Colors.red,
          ),
          const SizedBox(height: 16),
          Text(
            '${widget.providerName} Failed',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            provider.lastError ?? 'Unknown error occurred',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => provider.reset(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultDegradedWidget(T provider) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_outlined, color: Colors.orange),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${widget.providerName} is running in limited mode',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: () => provider.reset(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

/// Circuit breaker pattern implementation
class CircuitBreaker {
  final String name;
  final int failureThreshold;
  final Duration timeout;
  final Duration resetTimeout;

  int _failureCount = 0;
  DateTime? _lastFailureTime;
  CircuitBreakerState _state = CircuitBreakerState.closed;

  CircuitBreaker({
    required this.name,
    this.failureThreshold = 5,
    this.timeout = const Duration(seconds: 10),
    this.resetTimeout = const Duration(minutes: 1),
  });

  CircuitBreakerState get state => _state;
  int get failureCount => _failureCount;

  Future<T> execute<T>(Future<T> Function() operation) async {
    if (_state == CircuitBreakerState.open) {
      if (_shouldAttemptReset()) {
        _state = CircuitBreakerState.halfOpen;
      } else {
        throw CircuitBreakerOpenException('Circuit breaker $name is open');
      }
    }

    try {
      final result = await operation().timeout(timeout);
      _onSuccess();
      return result;
    } catch (error) {
      _onFailure();
      rethrow;
    }
  }

  void _onSuccess() {
    _failureCount = 0;
    _state = CircuitBreakerState.closed;
  }

  void _onFailure() {
    _failureCount++;
    _lastFailureTime = DateTime.now();

    if (_failureCount >= failureThreshold) {
      _state = CircuitBreakerState.open;
    }
  }

  bool _shouldAttemptReset() {
    return _lastFailureTime != null &&
        DateTime.now().difference(_lastFailureTime!) > resetTimeout;
  }

  void reset() {
    _failureCount = 0;
    _state = CircuitBreakerState.closed;
    _lastFailureTime = null;
  }
}

enum CircuitBreakerState { closed, open, halfOpen }

class CircuitBreakerOpenException implements Exception {
  final String message;
  CircuitBreakerOpenException(this.message);

  @override
  String toString() => 'CircuitBreakerOpenException: $message';
}
