import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

/// Error event data structure
class ErrorEvent {
  final Object error;
  final StackTrace stackTrace;
  final String context;
  final DateTime timestamp;
  final String boundaryName;

  ErrorEvent({
    required this.error,
    required this.stackTrace,
    required this.context,
    required this.timestamp,
    required this.boundaryName,
  });

  @override
  String toString() {
    return 'ErrorEvent(boundary: $boundaryName, context: $context, error: $error, timestamp: $timestamp)';
  }
}

/// Abstract interface for error boundary functionality
abstract class ErrorBoundary {
  Widget wrap(Widget child, String boundaryName);
  void handleError(Object error, StackTrace stackTrace, String context);
  Stream<ErrorEvent> get errorStream;
}

/// Concrete implementation of error boundary system
class ErrorBoundaryService implements ErrorBoundary {
  static final ErrorBoundaryService _instance =
      ErrorBoundaryService._internal();
  factory ErrorBoundaryService() => _instance;
  ErrorBoundaryService._internal();

  final StreamController<ErrorEvent> _errorController =
      StreamController<ErrorEvent>.broadcast();

  @override
  Stream<ErrorEvent> get errorStream => _errorController.stream;

  @override
  Widget wrap(Widget child, String boundaryName) {
    return ErrorBoundaryWidget(
      boundaryName: boundaryName,
      errorBoundary: this,
      child: child,
    );
  }

  @override
  void handleError(Object error, StackTrace stackTrace, String context) {
    final errorEvent = ErrorEvent(
      error: error,
      stackTrace: stackTrace,
      context: context,
      timestamp: DateTime.now(),
      boundaryName: context,
    );

    // Add to error stream for monitoring
    _errorController.add(errorEvent);

    // Log error for debugging
    if (kDebugMode) {
      debugPrint('ErrorBoundary: $errorEvent');
      debugPrint('StackTrace: $stackTrace');
    }
  }

  /// Dispose resources
  void dispose() {
    _errorController.close();
  }
}

/// Widget that wraps children with error boundary functionality
class ErrorBoundaryWidget extends StatefulWidget {
  final Widget child;
  final String boundaryName;
  final ErrorBoundaryService errorBoundary;
  final Widget Function(Object error, StackTrace stackTrace)?
      errorWidgetBuilder;

  const ErrorBoundaryWidget({
    super.key,
    required this.child,
    required this.boundaryName,
    required this.errorBoundary,
    this.errorWidgetBuilder,
  });

  @override
  State<ErrorBoundaryWidget> createState() => _ErrorBoundaryWidgetState();
}

class _ErrorBoundaryWidgetState extends State<ErrorBoundaryWidget> {
  Object? _error;
  StackTrace? _stackTrace;

  @override
  Widget build(BuildContext context) {
    if (_error != null && _stackTrace != null) {
      return widget.errorWidgetBuilder?.call(_error!, _stackTrace!) ??
          _buildDefaultErrorWidget();
    }

    return ErrorBoundaryScope(
      boundaryName: widget.boundaryName,
      errorBoundary: widget.errorBoundary,
      onError: _handleError,
      child: widget.child,
    );
  }

  void _handleError(Object error, StackTrace stackTrace) {
    setState(() {
      _error = error;
      _stackTrace = stackTrace;
    });

    widget.errorBoundary.handleError(
      error,
      stackTrace,
      widget.boundaryName,
    );
  }

  Widget _buildDefaultErrorWidget() {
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
            'Something went wrong',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'This section encountered an error but the rest of the app should continue working.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _error = null;
                _stackTrace = null;
              });
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }
}

/// Inherited widget that provides error boundary context
class ErrorBoundaryScope extends InheritedWidget {
  final String boundaryName;
  final ErrorBoundaryService errorBoundary;
  final void Function(Object error, StackTrace stackTrace) onError;

  const ErrorBoundaryScope({
    super.key,
    required this.boundaryName,
    required this.errorBoundary,
    required this.onError,
    required super.child,
  });

  static ErrorBoundaryScope? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ErrorBoundaryScope>();
  }

  @override
  bool updateShouldNotify(ErrorBoundaryScope oldWidget) {
    return boundaryName != oldWidget.boundaryName;
  }
}

/// Provider error boundary wrapper
class ProviderErrorBoundary extends StatelessWidget {
  final Widget child;
  final String providerName;
  final Widget Function()? fallbackBuilder;

  const ProviderErrorBoundary({
    super.key,
    required this.child,
    required this.providerName,
    this.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ErrorBoundaryWidget(
      boundaryName: 'Provider_$providerName',
      errorBoundary: ErrorBoundaryService(),
      errorWidgetBuilder: (error, stackTrace) {
        return fallbackBuilder?.call() ?? _buildProviderErrorWidget(context);
      },
      child: child,
    );
  }

  Widget _buildProviderErrorWidget(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.warning_amber_outlined,
            size: 48,
            color: Colors.orange,
          ),
          const SizedBox(height: 16),
          Text(
            '$providerName Unavailable',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'This feature is temporarily unavailable. Other parts of the app should continue working normally.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Storage error boundary wrapper
class StorageErrorBoundary extends StatelessWidget {
  final Widget child;
  final Widget Function()? fallbackBuilder;

  const StorageErrorBoundary({
    super.key,
    required this.child,
    this.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ErrorBoundaryWidget(
      boundaryName: 'Storage_Operations',
      errorBoundary: ErrorBoundaryService(),
      errorWidgetBuilder: (error, stackTrace) {
        return fallbackBuilder?.call() ?? _buildStorageErrorWidget(context);
      },
      child: child,
    );
  }

  Widget _buildStorageErrorWidget(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.storage_outlined,
            size: 48,
            color: Colors.blue,
          ),
          const SizedBox(height: 16),
          Text(
            'Storage Unavailable',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Data storage is temporarily unavailable. Your changes may not be saved.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Network error boundary wrapper
class NetworkErrorBoundary extends StatelessWidget {
  final Widget child;
  final Widget Function()? fallbackBuilder;

  const NetworkErrorBoundary({
    super.key,
    required this.child,
    this.fallbackBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ErrorBoundaryWidget(
      boundaryName: 'Network_Operations',
      errorBoundary: ErrorBoundaryService(),
      errorWidgetBuilder: (error, stackTrace) {
        return fallbackBuilder?.call() ?? _buildNetworkErrorWidget(context);
      },
      child: child,
    );
  }

  Widget _buildNetworkErrorWidget(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.wifi_off_outlined,
            size: 48,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            'Network Unavailable',
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Network connection is unavailable. Some features may be limited.',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Extension to easily wrap widgets with error boundaries
extension ErrorBoundaryExtension on Widget {
  Widget withErrorBoundary(String boundaryName) {
    return ErrorBoundaryWidget(
      boundaryName: boundaryName,
      errorBoundary: ErrorBoundaryService(),
      child: this,
    );
  }

  Widget withProviderErrorBoundary(String providerName) {
    return ProviderErrorBoundary(
      providerName: providerName,
      child: this,
    );
  }

  Widget withStorageErrorBoundary() {
    return StorageErrorBoundary(child: this);
  }

  Widget withNetworkErrorBoundary() {
    return NetworkErrorBoundary(child: this);
  }
}
