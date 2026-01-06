import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'error_boundary.dart';

/// Performance metrics data model
class PerformanceMetrics {
  final Duration mainThreadBlockingTime;
  final int memoryUsageMB;
  final double frameDropPercentage;
  final Map<String, Duration> operationTimes;
  final DateTime timestamp;

  const PerformanceMetrics({
    required this.mainThreadBlockingTime,
    required this.memoryUsageMB,
    required this.frameDropPercentage,
    required this.operationTimes,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'mainThreadBlockingTime': mainThreadBlockingTime.inMicroseconds,
        'memoryUsageMB': memoryUsageMB,
        'frameDropPercentage': frameDropPercentage,
        'operationTimes': operationTimes.map(
          (key, value) => MapEntry(key, value.inMicroseconds),
        ),
        'timestamp': timestamp.toIso8601String(),
      };

  factory PerformanceMetrics.fromJson(Map<String, dynamic> json) =>
      PerformanceMetrics(
        mainThreadBlockingTime:
            Duration(microseconds: json['mainThreadBlockingTime'] as int),
        memoryUsageMB: json['memoryUsageMB'] as int,
        frameDropPercentage: json['frameDropPercentage'] as double,
        operationTimes: (json['operationTimes'] as Map<String, dynamic>).map(
          (key, value) => MapEntry(key, Duration(microseconds: value as int)),
        ),
        timestamp: DateTime.parse(json['timestamp'] as String),
      );

  @override
  String toString() =>
      'PerformanceMetrics(mainThreadBlocking: $mainThreadBlockingTime, '
      'memory: ${memoryUsageMB}MB, frameDrops: ${frameDropPercentage.toStringAsFixed(2)}%, '
      'operations: ${operationTimes.length}, timestamp: $timestamp)';
}

/// Abstract interface for performance monitoring
abstract class PerformanceManager {
  Future<void> initialize();
  void trackMainThreadBlocking(String operation, Duration duration);
  void trackMemoryUsage();
  void trackFrameDrops();
  Stream<PerformanceMetrics> get metricsStream;
  Future<void> dispose();
}

/// Concrete implementation of performance monitoring
class PerformanceManagerImpl implements PerformanceManager {
  static PerformanceManagerImpl? _instance;

  final StreamController<PerformanceMetrics> _metricsController =
      StreamController<PerformanceMetrics>.broadcast();

  final Map<String, Duration> _operationTimes = {};
  Duration _totalMainThreadBlockingTime = Duration.zero;
  int _currentMemoryUsageMB = 0;
  double _frameDropPercentage = 0.0;

  Timer? _memoryMonitorTimer;
  Timer? _metricsReportTimer;

  // Frame monitoring
  int _totalFrames = 0;
  int _droppedFrames = 0;
  bool _isMonitoringFrames = false;

  // Error boundary integration
  ErrorBoundaryService? _errorBoundary;
  StreamSubscription<ErrorEvent>? _errorSubscription;

  // Performance tracking for operations
  final Map<String, List<Duration>> _operationHistory = {};
  final Map<String, int> _errorCounts = {};

  PerformanceManagerImpl._();

  static PerformanceManagerImpl get instance {
    return _instance ??= PerformanceManagerImpl._();
  }

  @override
  Future<void> initialize() async {
    if (kDebugMode) {
      debugPrint('PerformanceManager: Initializing performance monitoring');
    }

    // Initialize error boundary integration only if not already initialized
    if (_errorSubscription == null) {
      _errorBoundary = ErrorBoundaryService();
      _errorSubscription = _errorBoundary?.errorStream.listen(_handleError);
    }

    // Start memory monitoring every 5 seconds
    _memoryMonitorTimer ??= Timer.periodic(
      const Duration(seconds: 5),
      (_) => trackMemoryUsage(),
    );

    // Start frame monitoring
    _startFrameMonitoring();

    // Report metrics every 30 seconds
    _metricsReportTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => _reportMetrics(),
    );

    if (kDebugMode) {
      debugPrint('PerformanceManager: Performance monitoring initialized');
    }
  }

  @override
  void trackMainThreadBlocking(String operation, Duration duration) {
    _operationTimes[operation] = duration;
    _totalMainThreadBlockingTime += duration;

    // Log warning if operation blocks main thread for more than 16ms
    if (duration.inMilliseconds > 16) {
      if (kDebugMode) {
        debugPrint('PerformanceManager: WARNING - Operation "$operation" '
            'blocked main thread for ${duration.inMilliseconds}ms');
      }
    }
  }

  @override
  void trackMemoryUsage() {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      // On mobile platforms, we can get more accurate memory info
      // For now, we'll use a simplified approach
      _currentMemoryUsageMB = _estimateMemoryUsage();
    } else {
      // For web and other platforms, use a basic estimation
      _currentMemoryUsageMB = _estimateMemoryUsage();
    }
  }

  @override
  void trackFrameDrops() {
    if (!_isMonitoringFrames) {
      _startFrameMonitoring();
    }
  }

  @override
  Stream<PerformanceMetrics> get metricsStream => _metricsController.stream;

  @override
  Future<void> dispose() async {
    _memoryMonitorTimer?.cancel();
    _metricsReportTimer?.cancel();
    _errorSubscription?.cancel();
    _stopFrameMonitoring();
    await _metricsController.close();

    if (kDebugMode) {
      debugPrint('PerformanceManager: Performance monitoring disposed');
    }
  }

  void _startFrameMonitoring() {
    if (_isMonitoringFrames) return;

    _isMonitoringFrames = true;
    SchedulerBinding.instance.addPersistentFrameCallback(_onFrame);
  }

  void _stopFrameMonitoring() {
    if (!_isMonitoringFrames) return;

    _isMonitoringFrames = false;
    // Note: There's no removePersistentFrameCallback in Flutter
    // Persistent frame callbacks run for the lifetime of the app
    // We'll use a flag to control the callback behavior instead
  }

  void _onFrame(Duration timestamp) {
    if (!_isMonitoringFrames) return; // Respect the monitoring flag

    _totalFrames++;

    // Check if frame was dropped (simplified approach)
    // In a real implementation, you'd use more sophisticated frame timing analysis
    final frameDuration = SchedulerBinding.instance.currentFrameTimeStamp;
    if (frameDuration != null) {
      // If frame took longer than 16.67ms (60fps), consider it dropped
      const targetFrameTime = Duration(microseconds: 16667); // ~60fps
      if (timestamp > targetFrameTime) {
        _droppedFrames++;
      }
    }

    // Calculate frame drop percentage
    if (_totalFrames > 0) {
      _frameDropPercentage = (_droppedFrames / _totalFrames) * 100;
    }
  }

  /// Handle errors from error boundary system
  void _handleError(ErrorEvent errorEvent) {
    // Track error counts by boundary
    final boundaryName = errorEvent.boundaryName;
    _errorCounts[boundaryName] = (_errorCounts[boundaryName] ?? 0) + 1;

    // Log performance impact of errors
    if (kDebugMode) {
      debugPrint('PerformanceManager: Error in $boundaryName - '
          'Total errors: ${_errorCounts[boundaryName]}');
    }
  }

  /// Track operation with automatic timing
  Future<T> trackOperation<T>(
    String operationName,
    Future<T> Function() operation,
  ) async {
    final stopwatch = Stopwatch()..start();

    try {
      final result = await operation();
      stopwatch.stop();

      // Record successful operation
      _recordOperation(operationName, stopwatch.elapsed);

      return result;
    } catch (error) {
      stopwatch.stop();

      // Record failed operation
      _recordOperation('${operationName}_FAILED', stopwatch.elapsed);

      // Report error to error boundary
      _errorBoundary?.handleError(
        error,
        StackTrace.current,
        'Performance_Tracked_Operation_$operationName',
      );

      rethrow;
    }
  }

  /// Track synchronous operation
  T trackSyncOperation<T>(
    String operationName,
    T Function() operation,
  ) {
    final stopwatch = Stopwatch()..start();

    try {
      final result = operation();
      stopwatch.stop();

      // Record successful operation
      _recordOperation(operationName, stopwatch.elapsed);

      return result;
    } catch (error) {
      stopwatch.stop();

      // Record failed operation
      _recordOperation('${operationName}_FAILED', stopwatch.elapsed);

      // Report error to error boundary
      _errorBoundary?.handleError(
        error,
        StackTrace.current,
        'Performance_Tracked_Sync_Operation_$operationName',
      );

      rethrow;
    }
  }

  /// Record operation timing and maintain history
  void _recordOperation(String operationName, Duration duration) {
    _operationTimes[operationName] = duration;
    _totalMainThreadBlockingTime += duration;

    // Maintain operation history for analysis
    _operationHistory.putIfAbsent(operationName, () => []).add(duration);

    // Keep only last 100 entries per operation to prevent memory bloat
    final history = _operationHistory[operationName]!;
    if (history.length > 100) {
      history.removeAt(0);
    }

    // Log warning if operation blocks main thread for more than 16ms
    if (duration.inMilliseconds > 16) {
      if (kDebugMode) {
        debugPrint('PerformanceManager: WARNING - Operation "$operationName" '
            'blocked main thread for ${duration.inMilliseconds}ms');
      }
    }
  }

  int _estimateMemoryUsage() {
    // This is a simplified memory estimation
    // In a real implementation, you'd use platform-specific APIs
    // or packages like process_info for more accurate measurements

    // Basic estimation based on operation count and data structures
    int baseMemory = 10; // Base app memory in MB
    int operationsMemory =
        _operationTimes.length * 2; // ~2MB per tracked operation

    return baseMemory + operationsMemory;
  }

  void _reportMetrics() {
    final metrics = PerformanceMetrics(
      mainThreadBlockingTime: _totalMainThreadBlockingTime,
      memoryUsageMB: _currentMemoryUsageMB,
      frameDropPercentage: _frameDropPercentage,
      operationTimes: Map.from(_operationTimes),
      timestamp: DateTime.now(),
    );

    _metricsController.add(metrics);

    if (kDebugMode) {
      debugPrint('PerformanceManager: Metrics reported - $metrics');
    }
  }

  /// Get current performance snapshot
  PerformanceMetrics getCurrentMetrics() {
    trackMemoryUsage(); // Update memory usage

    return PerformanceMetrics(
      mainThreadBlockingTime: _totalMainThreadBlockingTime,
      memoryUsageMB: _currentMemoryUsageMB,
      frameDropPercentage: _frameDropPercentage,
      operationTimes: Map.from(_operationTimes),
      timestamp: DateTime.now(),
    );
  }

  /// Reset all metrics (useful for testing)
  void resetMetrics() {
    _operationTimes.clear();
    _totalMainThreadBlockingTime = Duration.zero;
    _currentMemoryUsageMB = 0;
    _frameDropPercentage = 0.0;
    _totalFrames = 0;
    _droppedFrames = 0;

    if (kDebugMode) {
      debugPrint('PerformanceManager: Metrics reset');
    }
  }

  /// Get operation statistics
  Map<String, dynamic> getOperationStats() {
    if (_operationTimes.isEmpty) {
      return {
        'totalOperations': 0,
        'averageDuration': Duration.zero,
        'maxDuration': Duration.zero,
        'minDuration': Duration.zero,
      };
    }

    final durations = _operationTimes.values.toList();
    durations.sort((a, b) => a.compareTo(b));

    final totalMicroseconds = durations.fold<int>(
      0,
      (sum, duration) => sum + duration.inMicroseconds,
    );

    return {
      'totalOperations': _operationTimes.length,
      'averageDuration': Duration(
        microseconds: totalMicroseconds ~/ _operationTimes.length,
      ),
      'maxDuration': durations.last,
      'minDuration': durations.first,
    };
  }

  /// Check if any operation exceeds the main thread blocking threshold
  bool hasMainThreadBlockingIssues() {
    const threshold = Duration(milliseconds: 16);
    return _operationTimes.values.any((duration) => duration > threshold);
  }

  /// Get operations that exceed the main thread blocking threshold
  Map<String, Duration> getBlockingOperations() {
    const threshold = Duration(milliseconds: 16);
    return Map.fromEntries(
      _operationTimes.entries.where(
        (entry) => entry.value > threshold,
      ),
    );
  }

  /// Get comprehensive performance dashboard data
  Map<String, dynamic> getPerformanceDashboard() {
    return {
      'currentMetrics': getCurrentMetrics(),
      'operationStats': getOperationStats(),
      'blockingOperations': getBlockingOperations(),
      'errorCounts': Map.from(_errorCounts),
      'operationHistory': _getOperationHistoryStats(),
      'systemHealth': _getSystemHealthStatus(),
      'recommendations': _getPerformanceRecommendations(),
    };
  }

  /// Get operation history statistics
  Map<String, dynamic> _getOperationHistoryStats() {
    final stats = <String, dynamic>{};

    for (final entry in _operationHistory.entries) {
      final operationName = entry.key;
      final durations = entry.value;

      if (durations.isNotEmpty) {
        durations.sort((a, b) => a.compareTo(b));

        final totalMicroseconds = durations.fold<int>(
          0,
          (sum, duration) => sum + duration.inMicroseconds,
        );

        stats[operationName] = {
          'count': durations.length,
          'average':
              Duration(microseconds: totalMicroseconds ~/ durations.length),
          'min': durations.first,
          'max': durations.last,
          'median': durations[durations.length ~/ 2],
          'p95': durations[(durations.length * 0.95).floor()],
        };
      }
    }

    return stats;
  }

  /// Get system health status
  Map<String, dynamic> _getSystemHealthStatus() {
    final totalErrors =
        _errorCounts.values.fold(0, (sum, count) => sum + count);
    final hasBlockingOperations = hasMainThreadBlockingIssues();
    final highMemoryUsage = _currentMemoryUsageMB > 100; // Threshold: 100MB
    final highFrameDrops = _frameDropPercentage > 5.0; // Threshold: 5%

    String healthStatus;
    if (totalErrors == 0 &&
        !hasBlockingOperations &&
        !highMemoryUsage &&
        !highFrameDrops) {
      healthStatus = 'excellent';
    } else if (totalErrors < 5 && !hasBlockingOperations && !highMemoryUsage) {
      healthStatus = 'good';
    } else if (totalErrors < 10 && !hasBlockingOperations) {
      healthStatus = 'fair';
    } else {
      healthStatus = 'poor';
    }

    return {
      'status': healthStatus,
      'totalErrors': totalErrors,
      'hasBlockingOperations': hasBlockingOperations,
      'highMemoryUsage': highMemoryUsage,
      'highFrameDrops': highFrameDrops,
      'memoryUsageMB': _currentMemoryUsageMB,
      'frameDropPercentage': _frameDropPercentage,
    };
  }

  /// Get performance recommendations
  List<String> _getPerformanceRecommendations() {
    final recommendations = <String>[];

    // Check for blocking operations
    if (hasMainThreadBlockingIssues()) {
      recommendations
          .add('Consider moving blocking operations to background isolates');
    }

    // Check memory usage
    if (_currentMemoryUsageMB > 100) {
      recommendations.add(
          'High memory usage detected - consider implementing memory cleanup');
    }

    // Check frame drops
    if (_frameDropPercentage > 5.0) {
      recommendations
          .add('High frame drop rate - optimize UI rendering performance');
    }

    // Check error rates
    final totalErrors =
        _errorCounts.values.fold(0, (sum, count) => sum + count);
    if (totalErrors > 10) {
      recommendations.add(
          'High error rate detected - review error handling and stability');
    }

    // Check operation patterns
    final slowOperations = _operationTimes.entries
        .where((entry) => entry.value.inMilliseconds > 100)
        .map((entry) => entry.key)
        .toList();

    if (slowOperations.isNotEmpty) {
      recommendations
          .add('Slow operations detected: ${slowOperations.join(', ')}');
    }

    if (recommendations.isEmpty) {
      recommendations
          .add('Performance looks good! Keep monitoring for any changes.');
    }

    return recommendations;
  }

  /// Get error statistics
  Map<String, dynamic> getErrorStatistics() {
    final totalErrors =
        _errorCounts.values.fold(0, (sum, count) => sum + count);
    final errorsByBoundary = Map.from(_errorCounts);

    return {
      'totalErrors': totalErrors,
      'errorsByBoundary': errorsByBoundary,
      'mostProblematicBoundary': errorsByBoundary.isNotEmpty
          ? errorsByBoundary.entries
              .reduce((a, b) => a.value > b.value ? a : b)
              .key
          : null,
    };
  }

  /// Reset error counts (useful for testing or after fixes)
  void resetErrorCounts() {
    _errorCounts.clear();
    if (kDebugMode) {
      debugPrint('PerformanceManager: Error counts reset');
    }
  }

  /// Get performance trend data
  Map<String, dynamic> getPerformanceTrends() {
    final trends = <String, dynamic>{};

    for (final entry in _operationHistory.entries) {
      final operationName = entry.key;
      final durations = entry.value;

      if (durations.length >= 10) {
        // Calculate trend over last 10 operations
        final recent = durations.sublist(durations.length - 10);
        final older = durations.length >= 20
            ? durations.sublist(durations.length - 20, durations.length - 10)
            : durations.sublist(0, durations.length - 10);

        final recentAvg =
            recent.fold(0, (sum, d) => sum + d.inMicroseconds) / recent.length;
        final olderAvg =
            older.fold(0, (sum, d) => sum + d.inMicroseconds) / older.length;

        final trendPercentage = ((recentAvg - olderAvg) / olderAvg) * 100;

        trends[operationName] = {
          'trendPercentage': trendPercentage,
          'improving': trendPercentage < -5, // More than 5% improvement
          'degrading': trendPercentage > 5, // More than 5% degradation
          'recentAverage': Duration(microseconds: recentAvg.round()),
          'olderAverage': Duration(microseconds: olderAvg.round()),
        };
      }
    }

    return trends;
  }
}
