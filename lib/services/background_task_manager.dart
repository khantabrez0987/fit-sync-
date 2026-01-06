import 'dart:async';
import 'dart:isolate';
import 'package:flutter/foundation.dart';

/// Callback type for compute operations
typedef ComputeCallback<T> = T Function(dynamic message);

/// Callback type for persistent workers
typedef WorkerCallback = void Function(dynamic message);

/// Progress information for background tasks
class TaskProgress {
  final String taskId;
  final double progress; // 0.0 to 1.0
  final String status;
  final String? error;
  final DateTime timestamp;

  TaskProgress({
    required this.taskId,
    required this.progress,
    required this.status,
    this.error,
    required this.timestamp,
  });

  TaskProgress copyWith({
    String? taskId,
    double? progress,
    String? status,
    String? error,
    DateTime? timestamp,
  }) {
    return TaskProgress(
      taskId: taskId ?? this.taskId,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      error: error ?? this.error,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

/// Information about a persistent worker
class WorkerInfo {
  final String workerId;
  final Isolate isolate;
  final SendPort sendPort;
  final ReceivePort receivePort;
  final WorkerCallback callback;
  final DateTime startTime;

  WorkerInfo({
    required this.workerId,
    required this.isolate,
    required this.sendPort,
    required this.receivePort,
    required this.callback,
    required this.startTime,
  });
}

/// Abstract interface for background task management
abstract class BackgroundTaskManager {
  Future<T> compute<T>(ComputeCallback<T> callback, dynamic message);
  Future<void> startPersistentWorker(String workerId, WorkerCallback callback);
  void stopWorker(String workerId);
  Stream<TaskProgress> getTaskProgress(String taskId);
  Future<void> dispose();
}

/// Implementation of background task management using isolates
class BackgroundTaskManagerImpl implements BackgroundTaskManager {
  final Map<String, WorkerInfo> _workers = {};
  final Map<String, StreamController<TaskProgress>> _taskProgressControllers =
      {};
  final Map<String, Completer<void>> _taskCompleters = {};
  bool _disposed = false;

  @override
  Future<T> compute<T>(ComputeCallback<T> callback, dynamic message) async {
    if (_disposed) {
      throw StateError('BackgroundTaskManager has been disposed');
    }

    final taskId = 'compute_${DateTime.now().millisecondsSinceEpoch}';
    final progressController = StreamController<TaskProgress>.broadcast();
    _taskProgressControllers[taskId] = progressController;

    try {
      // Report task started
      _reportProgress(taskId, 0.0, 'started');

      // Use Flutter's compute function for isolate-based computation
      final result = await flutter_compute(callback, message);

      // Report task completed
      _reportProgress(taskId, 1.0, 'completed');

      return result;
    } catch (error) {
      // Report task failed
      _reportProgress(taskId, 0.0, 'failed', error.toString());
      rethrow;
    } finally {
      // Clean up resources
      await _cleanupTask(taskId);
    }
  }

  @override
  Future<void> startPersistentWorker(
      String workerId, WorkerCallback callback) async {
    if (_disposed) {
      throw StateError('BackgroundTaskManager has been disposed');
    }

    if (_workers.containsKey(workerId)) {
      throw ArgumentError('Worker with ID $workerId already exists');
    }

    try {
      // Create receive port for communication
      final receivePort = ReceivePort();

      // Spawn isolate
      final isolate = await Isolate.spawn(
        _workerEntryPoint,
        receivePort.sendPort,
        debugName: 'Worker_$workerId',
      );

      // Get send port from isolate
      final sendPortCompleter = Completer<SendPort>();
      late StreamSubscription subscription;

      subscription = receivePort.listen((message) {
        if (message is SendPort && !sendPortCompleter.isCompleted) {
          sendPortCompleter.complete(message);
          subscription.cancel();
        } else {
          // Handle worker messages
          callback(message);
        }
      });

      final sendPort = await sendPortCompleter.future;

      // Store worker info
      _workers[workerId] = WorkerInfo(
        workerId: workerId,
        isolate: isolate,
        sendPort: sendPort,
        receivePort: receivePort,
        callback: callback,
        startTime: DateTime.now(),
      );

      debugPrint('Started persistent worker: $workerId');
    } catch (error) {
      debugPrint('Failed to start worker $workerId: $error');
      rethrow;
    }
  }

  @override
  void stopWorker(String workerId) {
    final worker = _workers[workerId];
    if (worker == null) {
      debugPrint('Worker $workerId not found');
      return;
    }

    try {
      // Kill isolate
      worker.isolate.kill(priority: Isolate.immediate);

      // Close receive port
      worker.receivePort.close();

      // Remove from workers map
      _workers.remove(workerId);

      debugPrint('Stopped worker: $workerId');
    } catch (error) {
      debugPrint('Error stopping worker $workerId: $error');
    }
  }

  @override
  Stream<TaskProgress> getTaskProgress(String taskId) {
    final controller = _taskProgressControllers[taskId];
    if (controller == null) {
      // Return empty stream for unknown tasks
      return Stream.empty();
    }
    return controller.stream;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;

    // Stop all workers
    final workerIds = List<String>.from(_workers.keys);
    for (final workerId in workerIds) {
      stopWorker(workerId);
    }

    // Close all progress controllers
    for (final controller in _taskProgressControllers.values) {
      await controller.close();
    }
    _taskProgressControllers.clear();

    // Complete any pending task completers
    for (final completer in _taskCompleters.values) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    }
    _taskCompleters.clear();

    debugPrint('BackgroundTaskManager disposed');
  }

  /// Reports progress for a task
  void _reportProgress(String taskId, double progress, String status,
      [String? error]) {
    final controller = _taskProgressControllers[taskId];
    if (controller != null && !controller.isClosed) {
      final taskProgress = TaskProgress(
        taskId: taskId,
        progress: progress,
        status: status,
        error: error,
        timestamp: DateTime.now(),
      );
      controller.add(taskProgress);
    }
  }

  /// Cleans up resources for a completed task
  Future<void> _cleanupTask(String taskId) async {
    final controller = _taskProgressControllers.remove(taskId);
    if (controller != null && !controller.isClosed) {
      await controller.close();
    }

    final completer = _taskCompleters.remove(taskId);
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }

    // Force a brief delay to ensure cleanup is complete
    await Future.delayed(const Duration(milliseconds: 1));
  }

  /// Entry point for persistent worker isolates
  static void _workerEntryPoint(SendPort mainSendPort) {
    // Create receive port for this isolate
    final receivePort = ReceivePort();

    // Send our send port back to main isolate
    mainSendPort.send(receivePort.sendPort);

    // Listen for messages from main isolate
    receivePort.listen((message) {
      try {
        // Process message and send result back
        // This is a basic implementation - real workers would do actual work
        mainSendPort.send('Worker processed: $message');
      } catch (error) {
        mainSendPort.send('Worker error: $error');
      }
    });
  }

  /// Get active worker count for monitoring
  int get activeWorkerCount => _workers.length;

  /// Get active task count for monitoring
  int get activeTaskCount => _taskProgressControllers.length;

  /// Get worker information for debugging
  List<String> get activeWorkerIds => _workers.keys.toList();
}

/// Singleton instance for global access
class BackgroundTaskManagerSingleton {
  static BackgroundTaskManagerImpl? _instance;

  static BackgroundTaskManagerImpl get instance {
    _instance ??= BackgroundTaskManagerImpl();
    return _instance!;
  }

  static Future<void> dispose() async {
    if (_instance != null) {
      await _instance!.dispose();
      _instance = null;
    }
  }
}

/// Convenience function to use Flutter's compute with proper typing
Future<T> flutter_compute<T>(ComputeCallback<T> callback, dynamic message) {
  return compute(callback, message);
}
