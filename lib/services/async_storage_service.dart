import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'performance_manager.dart';

/// Async storage service that provides non-blocking storage operations
/// with proper error handling and fallback mechanisms
class AsyncStorageService {
  static const String _dataVersionKey = 'data_version';
  static const String _lastSyncKey = 'last_sync';
  static const String _operationQueueKey = 'operation_queue';
  static const int _currentDataVersion = 1;
  static const Duration _operationTimeout = Duration(seconds: 5);
  static const int _maxRetries = 3;

  static AsyncStorageService? _instance;
  SharedPreferences? _prefs;
  final Map<String, dynamic> _memoryCache = {};
  final StreamController<StorageOperation> _operationController =
      StreamController<StorageOperation>.broadcast();
  final Map<String, Completer<dynamic>> _pendingOperations = {};
  Timer? _maintenanceTimer;
  bool _isInitialized = false;

  // Performance monitoring integration
  late final PerformanceManagerImpl _performanceManager;

  AsyncStorageService._() {
    _performanceManager = PerformanceManagerImpl.instance;
  }

  static AsyncStorageService get instance {
    return _instance ??= AsyncStorageService._();
  }

  /// Initialize the async storage service
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      await _performanceManager.trackOperation(
        'Storage_Service_Initialization',
        () async {
          _prefs = await SharedPreferences.getInstance();
          await _performDataConsistencyCheck();
          _startMaintenanceTimer();
        },
      );
      _isInitialized = true;
    } catch (e) {
      // Initialize with in-memory fallback if SharedPreferences fails
      _initializeMemoryFallback();
      _isInitialized = true;
    }
  }

  /// Initialize memory fallback when SharedPreferences is unavailable
  void _initializeMemoryFallback() {
    _memoryCache.clear();
    _memoryCache['_fallback_mode'] = true;
  }

  /// Perform data consistency checks on initialization
  Future<void> _performDataConsistencyCheck() async {
    try {
      final storedVersion = _prefs?.getInt(_dataVersionKey) ?? 0;
      if (storedVersion < _currentDataVersion) {
        await _migrateData(storedVersion, _currentDataVersion);
      }

      await _prefs?.setString(_lastSyncKey, DateTime.now().toIso8601String());
    } catch (e) {
      // Log error but don't fail initialization
      _emitOperation(StorageOperation(
        operationType: 'consistency_check',
        key: 'system',
        status: OperationStatus.failed,
        duration: Duration.zero,
        error: e.toString(),
      ));
    }
  }

  /// Migrate data between versions
  Future<void> _migrateData(int fromVersion, int toVersion) async {
    try {
      await _prefs?.setInt(_dataVersionKey, toVersion);
      _emitOperation(StorageOperation(
        operationType: 'migration',
        key: 'data_version',
        status: OperationStatus.completed,
        duration: Duration.zero,
      ));
    } catch (e) {
      _emitOperation(StorageOperation(
        operationType: 'migration',
        key: 'data_version',
        status: OperationStatus.failed,
        duration: Duration.zero,
        error: e.toString(),
      ));
    }
  }

  /// Load data asynchronously with fallback mechanisms
  Future<T?> load<T>(
      String key, T Function(Map<String, dynamic>) fromJson) async {
    await _ensureInitialized();

    return await _performanceManager.trackOperation(
      'Storage_Load_$key',
      () async {
        final stopwatch = Stopwatch()..start();
        final operationId = '${key}_${DateTime.now().millisecondsSinceEpoch}';

        try {
          // Check memory cache first
          if (_memoryCache.containsKey(key)) {
            final cachedData = _memoryCache[key];
            if (cachedData != null) {
              stopwatch.stop();
              _emitOperation(StorageOperation(
                operationType: 'load_cache',
                key: key,
                status: OperationStatus.completed,
                duration: stopwatch.elapsed,
              ));
              return cachedData is T
                  ? cachedData
                  : fromJson(cachedData as Map<String, dynamic>);
            }
          }

          // Load from persistent storage with timeout
          final result = await _loadWithTimeout(key, fromJson, operationId);

          // Cache successful result
          if (result != null) {
            _memoryCache[key] = result;
          }

          stopwatch.stop();
          _emitOperation(StorageOperation(
            operationType: 'load',
            key: key,
            status: OperationStatus.completed,
            duration: stopwatch.elapsed,
          ));

          return result;
        } catch (e) {
          stopwatch.stop();
          _emitOperation(StorageOperation(
            operationType: 'load',
            key: key,
            status: OperationStatus.failed,
            duration: stopwatch.elapsed,
            error: e.toString(),
          ));

          // Return cached data as fallback if available
          if (_memoryCache.containsKey(key)) {
            final cachedData = _memoryCache[key];
            if (cachedData != null) {
              return cachedData is T
                  ? cachedData
                  : fromJson(cachedData as Map<String, dynamic>);
            }
          }

          rethrow;
        }
      },
    );
  }

  /// Load data with timeout handling
  Future<T?> _loadWithTimeout<T>(String key,
      T Function(Map<String, dynamic>) fromJson, String operationId) async {
    final completer = Completer<T?>();
    _pendingOperations[operationId] = completer;

    // Set up timeout
    Timer(_operationTimeout, () {
      if (!completer.isCompleted) {
        completer.completeError(
            TimeoutException('Load operation timed out', _operationTimeout));
      }
    });

    try {
      final jsonString = _prefs?.getString(key);
      if (jsonString != null) {
        final data = json.decode(jsonString) as Map<String, dynamic>;
        final result = fromJson(data);

        if (!completer.isCompleted) {
          completer.complete(result);
        }
      } else {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      }
    } catch (e) {
      if (!completer.isCompleted) {
        completer.completeError(e);
      }
    }

    return completer.future;
  }

  /// Save data asynchronously with error handling
  Future<bool> save<T>(
      String key, T data, Map<String, dynamic> Function(T) toJson) async {
    await _ensureInitialized();

    return await _performanceManager.trackOperation(
      'Storage_Save_$key',
      () async {
        final stopwatch = Stopwatch()..start();
        final operationId =
            '${key}_save_${DateTime.now().millisecondsSinceEpoch}';

        try {
          // Save to memory cache immediately for fast access
          _memoryCache[key] = data;

          // Save to persistent storage with timeout and retries
          final success =
              await _saveWithRetries(key, data, toJson, operationId);

          stopwatch.stop();
          _emitOperation(StorageOperation(
            operationType: 'save',
            key: key,
            status:
                success ? OperationStatus.completed : OperationStatus.failed,
            duration: stopwatch.elapsed,
          ));

          return success;
        } catch (e) {
          stopwatch.stop();
          _emitOperation(StorageOperation(
            operationType: 'save',
            key: key,
            status: OperationStatus.failed,
            duration: stopwatch.elapsed,
            error: e.toString(),
          ));

          // Data is still in memory cache, so operation partially succeeded
          return true;
        } finally {
          _pendingOperations.remove(operationId);
        }
      },
    );
  }

  /// Save data with retry mechanism
  Future<bool> _saveWithRetries<T>(String key, T data,
      Map<String, dynamic> Function(T) toJson, String operationId) async {
    int attempts = 0;

    while (attempts < _maxRetries) {
      try {
        final completer = Completer<bool>();
        _pendingOperations[operationId] = completer;

        // Set up timeout
        Timer(_operationTimeout, () {
          if (!completer.isCompleted) {
            completer.completeError(TimeoutException(
                'Save operation timed out', _operationTimeout));
          }
        });

        final jsonData = toJson(data);
        final jsonString = json.encode(jsonData);

        if (_prefs != null) {
          final success = await _prefs!.setString(key, jsonString);
          if (!completer.isCompleted) {
            completer.complete(success);
          }
        } else {
          // Fallback mode - data is already in memory cache
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        }

        return await completer.future;
      } catch (e) {
        attempts++;
        if (attempts >= _maxRetries) {
          rethrow;
        }

        // Wait before retry with exponential backoff
        await Future.delayed(Duration(milliseconds: 100 * (1 << attempts)));
      }
    }

    return false;
  }

  /// Get stream of storage operations for monitoring
  Stream<StorageOperation> get operationStream => _operationController.stream;

  /// Perform background maintenance
  Future<void> performMaintenance() async {
    await _ensureInitialized();

    try {
      // Clean up expired cache entries
      _cleanupMemoryCache();

      // Validate stored data integrity
      await _validateStoredData();

      // Update maintenance timestamp
      await _prefs?.setString(
          'last_maintenance', DateTime.now().toIso8601String());

      _emitOperation(StorageOperation(
        operationType: 'maintenance',
        key: 'system',
        status: OperationStatus.completed,
        duration: Duration.zero,
      ));
    } catch (e) {
      _emitOperation(StorageOperation(
        operationType: 'maintenance',
        key: 'system',
        status: OperationStatus.failed,
        duration: Duration.zero,
        error: e.toString(),
      ));
    }
  }

  /// Clean up memory cache
  void _cleanupMemoryCache() {
    // Keep cache size reasonable (max 100 entries)
    if (_memoryCache.length > 100) {
      final keys = _memoryCache.keys.toList();
      final keysToRemove = keys.take(keys.length - 100);
      for (final key in keysToRemove) {
        _memoryCache.remove(key);
      }
    }
  }

  /// Validate stored data integrity
  Future<void> _validateStoredData() async {
    if (_prefs == null) return;

    try {
      final keys = _prefs!.getKeys();
      for (final key in keys) {
        if (key.startsWith('_') ||
            key == _dataVersionKey ||
            key == _lastSyncKey) {
          continue; // Skip system keys
        }

        final value = _prefs!.getString(key);
        if (value != null) {
          try {
            json.decode(value);
          } catch (e) {
            // Remove corrupted data
            await _prefs!.remove(key);
          }
        }
      }
    } catch (e) {
      // Validation failed, but don't throw
    }
  }

  /// Start maintenance timer
  void _startMaintenanceTimer() {
    _maintenanceTimer?.cancel();
    _maintenanceTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      performMaintenance();
    });
  }

  /// Ensure service is initialized
  Future<void> _ensureInitialized() async {
    if (!_isInitialized) {
      await initialize();
    }
  }

  /// Emit storage operation event
  void _emitOperation(StorageOperation operation) {
    if (!_operationController.isClosed) {
      _operationController.add(operation);
    }
  }

  /// Cancel all pending operations
  Future<void> cancelAllOperations() async {
    for (final completer in _pendingOperations.values) {
      if (!completer.isCompleted) {
        completer
            .completeError(const CancellationException('Operation cancelled'));
      }
    }
    _pendingOperations.clear();
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStats() {
    return {
      'cacheSize': _memoryCache.length,
      'pendingOperations': _pendingOperations.length,
      'fallbackMode': _memoryCache['_fallback_mode'] ?? false,
      'isInitialized': _isInitialized,
    };
  }

  /// Clear all data (for testing or reset)
  Future<void> clearAll() async {
    await _ensureInitialized();

    try {
      _memoryCache.clear();
      await _prefs?.clear();

      _emitOperation(StorageOperation(
        operationType: 'clear_all',
        key: 'system',
        status: OperationStatus.completed,
        duration: Duration.zero,
      ));
    } catch (e) {
      _emitOperation(StorageOperation(
        operationType: 'clear_all',
        key: 'system',
        status: OperationStatus.failed,
        duration: Duration.zero,
        error: e.toString(),
      ));
    }
  }

  /// Dispose resources
  void dispose() {
    _maintenanceTimer?.cancel();
    _maintenanceTimer = null;

    // Cancel all pending operations
    for (final completer in _pendingOperations.values) {
      if (!completer.isCompleted) {
        completer
            .completeError(const CancellationException('Service disposed'));
      }
    }
    _pendingOperations.clear();

    if (!_operationController.isClosed) {
      _operationController.close();
    }
    _memoryCache.clear();
    _isInitialized = false;
  }
}

/// Storage operation status
enum OperationStatus { pending, completed, failed, cancelled }

/// Storage operation data class
class StorageOperation {
  final String operationType;
  final String key;
  final OperationStatus status;
  final Duration duration;
  final String? error;
  final DateTime timestamp;

  StorageOperation({
    required this.operationType,
    required this.key,
    required this.status,
    required this.duration,
    this.error,
  }) : timestamp = DateTime.now();

  @override
  String toString() {
    return 'StorageOperation(type: $operationType, key: $key, status: $status, duration: ${duration.inMilliseconds}ms, error: $error)';
  }
}

/// Exception for cancelled operations
class CancellationException implements Exception {
  final String message;
  const CancellationException(this.message);

  @override
  String toString() => 'CancellationException: $message';
}

/// Exception for timeout operations
class TimeoutException implements Exception {
  final String message;
  final Duration timeout;
  const TimeoutException(this.message, this.timeout);

  @override
  String toString() =>
      'TimeoutException: $message (timeout: ${timeout.inMilliseconds}ms)';
}
