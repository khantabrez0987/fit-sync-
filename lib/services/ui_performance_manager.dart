import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

/// Manages UI rendering performance and optimization
class UIPerformanceManager {
  static final UIPerformanceManager _instance =
      UIPerformanceManager._internal();
  factory UIPerformanceManager() => _instance;
  UIPerformanceManager._internal();

  static UIPerformanceManager get instance => _instance;

  final Queue<Duration> _frameTimes = Queue<Duration>();
  final Queue<int> _droppedFrames = Queue<int>();
  final Map<String, Duration> _widgetBuildTimes = {};
  final Map<String, int> _widgetRebuildCounts = {};

  Timer? _performanceTimer;
  bool _isMonitoring = false;
  DateTime? _lastFrameTime;
  int _totalFrames = 0;
  int _droppedFrameCount = 0;

  // Performance thresholds
  static const Duration _targetFrameTime = Duration(milliseconds: 16); // 60fps
  static const Duration _warningFrameTime = Duration(milliseconds: 33); // 30fps
  static const int _maxFrameHistory = 100;
  static const int _maxRebuildThreshold = 5;

  /// Initialize performance monitoring
  void initialize() {
    if (_isMonitoring) return;

    _isMonitoring = true;
    _startFrameMonitoring();
    _startPerformanceReporting();
  }

  /// Stop performance monitoring
  void dispose() {
    _isMonitoring = false;
    _performanceTimer?.cancel();
    _performanceTimer = null;
  }

  /// Start monitoring frame rendering performance
  void _startFrameMonitoring() {
    SchedulerBinding.instance.addPersistentFrameCallback(_onFrameRendered);
  }

  /// Callback for each rendered frame
  void _onFrameRendered(Duration timestamp) {
    if (!_isMonitoring) return;

    final now = DateTime.now();

    if (_lastFrameTime != null) {
      final frameDuration = now.difference(_lastFrameTime!);
      _recordFrameTime(frameDuration);

      // Check for dropped frames
      if (frameDuration > _warningFrameTime) {
        _droppedFrameCount++;
        _recordDroppedFrame();
      }
    }

    _lastFrameTime = now;
    _totalFrames++;
  }

  /// Record frame rendering time
  void _recordFrameTime(Duration duration) {
    _frameTimes.add(duration);

    // Keep only recent frame times
    while (_frameTimes.length > _maxFrameHistory) {
      _frameTimes.removeFirst();
    }
  }

  /// Record dropped frame
  void _recordDroppedFrame() {
    _droppedFrames.add(_totalFrames);

    // Keep only recent dropped frames
    while (_droppedFrames.length > _maxFrameHistory) {
      _droppedFrames.removeFirst();
    }
  }

  /// Start periodic performance reporting
  void _startPerformanceReporting() {
    _performanceTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _reportPerformanceMetrics(),
    );
  }

  /// Report current performance metrics
  void _reportPerformanceMetrics() {
    if (!_isMonitoring || _frameTimes.isEmpty) return;

    final metrics = getCurrentMetrics();

    // Log performance warnings
    if (metrics.averageFrameTime.inMilliseconds >
        _targetFrameTime.inMilliseconds) {
      debugPrint(
          'UI Performance Warning: Average frame time ${metrics.averageFrameTime.inMilliseconds}ms exceeds target');
    }

    if (metrics.droppedFramePercentage > 5.0) {
      debugPrint(
          'UI Performance Warning: ${metrics.droppedFramePercentage.toStringAsFixed(1)}% frames dropped');
    }

    // Check for excessive widget rebuilds
    _checkWidgetRebuildPerformance();
  }

  /// Check for widgets with excessive rebuilds
  void _checkWidgetRebuildPerformance() {
    _widgetRebuildCounts.forEach((widgetName, rebuildCount) {
      if (rebuildCount > _maxRebuildThreshold) {
        debugPrint(
            'UI Performance Warning: Widget "$widgetName" rebuilt $rebuildCount times');
      }
    });

    // Reset rebuild counts
    _widgetRebuildCounts.clear();
  }

  /// Track widget build time
  void trackWidgetBuild(String widgetName, Duration buildTime) {
    _widgetBuildTimes[widgetName] = buildTime;
    _widgetRebuildCounts[widgetName] =
        (_widgetRebuildCounts[widgetName] ?? 0) + 1;
  }

  /// Get current performance metrics
  UIPerformanceMetrics getCurrentMetrics() {
    if (_frameTimes.isEmpty) {
      return UIPerformanceMetrics(
        averageFrameTime: Duration.zero,
        maxFrameTime: Duration.zero,
        minFrameTime: Duration.zero,
        droppedFramePercentage: 0.0,
        totalFrames: _totalFrames,
        droppedFrames: _droppedFrameCount,
        widgetBuildTimes: Map.from(_widgetBuildTimes),
        widgetRebuildCounts: Map.from(_widgetRebuildCounts),
      );
    }

    final totalTime = _frameTimes.fold<Duration>(
      Duration.zero,
      (total, time) => total + time,
    );

    final averageTime = Duration(
      microseconds: totalTime.inMicroseconds ~/ _frameTimes.length,
    );

    final maxTime = _frameTimes.reduce((a, b) => a > b ? a : b);
    final minTime = _frameTimes.reduce((a, b) => a < b ? a : b);

    final droppedPercentage =
        _totalFrames > 0 ? (_droppedFrameCount / _totalFrames) * 100.0 : 0.0;

    return UIPerformanceMetrics(
      averageFrameTime: averageTime,
      maxFrameTime: maxTime,
      minFrameTime: minTime,
      droppedFramePercentage: droppedPercentage,
      totalFrames: _totalFrames,
      droppedFrames: _droppedFrameCount,
      widgetBuildTimes: Map.from(_widgetBuildTimes),
      widgetRebuildCounts: Map.from(_widgetRebuildCounts),
    );
  }

  /// Check if UI performance is acceptable
  bool isPerformanceAcceptable() {
    final metrics = getCurrentMetrics();
    return metrics.averageFrameTime <= _targetFrameTime &&
        metrics.droppedFramePercentage <= 5.0;
  }

  /// Get performance recommendations
  List<String> getPerformanceRecommendations() {
    final metrics = getCurrentMetrics();
    final recommendations = <String>[];

    if (metrics.averageFrameTime > _targetFrameTime) {
      recommendations.add(
          'Consider optimizing widget builds - average frame time is ${metrics.averageFrameTime.inMilliseconds}ms');
    }

    if (metrics.droppedFramePercentage > 5.0) {
      recommendations.add(
          '${metrics.droppedFramePercentage.toStringAsFixed(1)}% of frames are being dropped - consider reducing UI complexity');
    }

    // Check for slow widget builds
    metrics.widgetBuildTimes.forEach((widgetName, buildTime) {
      if (buildTime.inMilliseconds > 10) {
        recommendations.add(
            'Widget "$widgetName" takes ${buildTime.inMilliseconds}ms to build - consider optimization');
      }
    });

    // Check for excessive rebuilds
    metrics.widgetRebuildCounts.forEach((widgetName, rebuildCount) {
      if (rebuildCount > _maxRebuildThreshold) {
        recommendations.add(
            'Widget "$widgetName" rebuilt $rebuildCount times - consider memoization');
      }
    });

    return recommendations;
  }

  /// Reset performance metrics
  void resetMetrics() {
    _frameTimes.clear();
    _droppedFrames.clear();
    _widgetBuildTimes.clear();
    _widgetRebuildCounts.clear();
    _totalFrames = 0;
    _droppedFrameCount = 0;
    _lastFrameTime = null;
  }
}

/// Performance metrics data class
class UIPerformanceMetrics {
  final Duration averageFrameTime;
  final Duration maxFrameTime;
  final Duration minFrameTime;
  final double droppedFramePercentage;
  final int totalFrames;
  final int droppedFrames;
  final Map<String, Duration> widgetBuildTimes;
  final Map<String, int> widgetRebuildCounts;

  const UIPerformanceMetrics({
    required this.averageFrameTime,
    required this.maxFrameTime,
    required this.minFrameTime,
    required this.droppedFramePercentage,
    required this.totalFrames,
    required this.droppedFrames,
    required this.widgetBuildTimes,
    required this.widgetRebuildCounts,
  });

  Map<String, dynamic> toJson() {
    return {
      'averageFrameTime': averageFrameTime.inMicroseconds,
      'maxFrameTime': maxFrameTime.inMicroseconds,
      'minFrameTime': minFrameTime.inMicroseconds,
      'droppedFramePercentage': droppedFramePercentage,
      'totalFrames': totalFrames,
      'droppedFrames': droppedFrames,
      'widgetBuildTimes': widgetBuildTimes.map(
        (key, value) => MapEntry(key, value.inMicroseconds),
      ),
      'widgetRebuildCounts': widgetRebuildCounts,
    };
  }

  factory UIPerformanceMetrics.fromJson(Map<String, dynamic> json) {
    return UIPerformanceMetrics(
      averageFrameTime: Duration(microseconds: json['averageFrameTime'] ?? 0),
      maxFrameTime: Duration(microseconds: json['maxFrameTime'] ?? 0),
      minFrameTime: Duration(microseconds: json['minFrameTime'] ?? 0),
      droppedFramePercentage:
          (json['droppedFramePercentage'] ?? 0.0).toDouble(),
      totalFrames: json['totalFrames'] ?? 0,
      droppedFrames: json['droppedFrames'] ?? 0,
      widgetBuildTimes: (json['widgetBuildTimes'] as Map<String, dynamic>? ??
              {})
          .map((key, value) => MapEntry(key, Duration(microseconds: value))),
      widgetRebuildCounts:
          Map<String, int>.from(json['widgetRebuildCounts'] ?? {}),
    );
  }
}

/// Widget that tracks its own build performance
class PerformanceTrackedWidget extends StatefulWidget {
  final Widget child;
  final String widgetName;

  const PerformanceTrackedWidget({
    super.key,
    required this.child,
    required this.widgetName,
  });

  @override
  State<PerformanceTrackedWidget> createState() =>
      _PerformanceTrackedWidgetState();
}

class _PerformanceTrackedWidgetState extends State<PerformanceTrackedWidget> {
  @override
  Widget build(BuildContext context) {
    final startTime = DateTime.now();

    final child = widget.child;

    final endTime = DateTime.now();
    final buildTime = endTime.difference(startTime);

    // Track build performance
    UIPerformanceManager.instance
        .trackWidgetBuild(widget.widgetName, buildTime);

    return child;
  }
}

/// Mixin for widgets to track their build performance
mixin PerformanceTrackingMixin<T extends StatefulWidget> on State<T> {
  String get widgetName => T.toString();

  @override
  Widget build(BuildContext context) {
    final startTime = DateTime.now();

    final child = buildWidget(context);

    final endTime = DateTime.now();
    final buildTime = endTime.difference(startTime);

    // Track build performance
    UIPerformanceManager.instance.trackWidgetBuild(widgetName, buildTime);

    return child;
  }

  /// Override this method instead of build()
  Widget buildWidget(BuildContext context);
}
