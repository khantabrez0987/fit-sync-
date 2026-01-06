import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import '../lib/services/performance_manager.dart';
import '../lib/services/error_boundary.dart';
import '../lib/services/async_storage_service.dart';
import '../lib/services/progressive_provider_loader.dart';

/// Integration test for performance monitoring across all operations
/// Tests performance metrics collection across all operations
/// Requirements: 5.1, 5.2, 5.3, 5.4, 5.5
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Performance Monitoring Integration Tests', () {
    late PerformanceManagerImpl performanceManager;
    late ErrorBoundaryService errorBoundary;
    late AsyncStorageService storageService;
    late ProgressiveProviderLoader providerLoader;

    setUpAll(() async {
      // Initialize services once for all tests
      performanceManager = PerformanceManagerImpl.instance;
      await performanceManager
          .initialize(); // Initialize to start error listening
      errorBoundary = ErrorBoundaryService();
      storageService = AsyncStorageService.instance;
      providerLoader = ProgressiveProviderLoader();
    });

    setUp(() async {
      // Reset state before each test
      performanceManager.resetMetrics();
      performanceManager.resetErrorCounts();

      // Initialize storage service if not already initialized
      await storageService.initialize();
    });

    tearDownAll(() async {
      await performanceManager.dispose();
      errorBoundary.dispose();
    });

    test('should track main thread blocking operations', () async {
      // Requirement 5.1: Track main thread blocking operations

      // Simulate a blocking operation
      await performanceManager.trackOperation(
        'Test_Blocking_Operation',
        () async {
          // Simulate work that takes time
          await Future.delayed(const Duration(milliseconds: 20));
        },
      );

      final metrics = performanceManager.getCurrentMetrics();

      expect(metrics.operationTimes.containsKey('Test_Blocking_Operation'),
          isTrue);
      expect(metrics.operationTimes['Test_Blocking_Operation']!.inMilliseconds,
          greaterThan(15));
      expect(performanceManager.hasMainThreadBlockingIssues(), isTrue);

      final blockingOps = performanceManager.getBlockingOperations();
      expect(blockingOps.containsKey('Test_Blocking_Operation'), isTrue);
    });

    test('should measure and log startup performance metrics', () async {
      // Requirement 5.2: Measure and log startup performance metrics

      // Simulate startup operations
      await performanceManager.trackOperation(
        'App_Startup',
        () async {
          await Future.delayed(const Duration(milliseconds: 50));
        },
      );

      await performanceManager.trackOperation(
        'Provider_Initialization',
        () async {
          await Future.delayed(const Duration(milliseconds: 30));
        },
      );

      final operationStats = performanceManager.getOperationStats();
      expect(operationStats['totalOperations'], equals(2));
      expect(operationStats['averageDuration'], isA<Duration>());
      expect(operationStats['maxDuration'], isA<Duration>());
      expect(operationStats['minDuration'], isA<Duration>());

      final metrics = performanceManager.getCurrentMetrics();
      expect(metrics.operationTimes.length, equals(2));
    });

    test('should track loading times and identify bottlenecks', () async {
      // Requirement 5.3: Track loading times and identify bottlenecks

      // Simulate various loading operations with different durations
      final operations = [
        ('Fast_Operation', 5),
        ('Medium_Operation', 25),
        ('Slow_Operation', 100),
      ];

      for (final (name, delayMs) in operations) {
        await performanceManager.trackOperation(
          name,
          () async {
            await Future.delayed(Duration(milliseconds: delayMs));
          },
        );
      }

      final dashboard = performanceManager.getPerformanceDashboard();
      final operationHistory =
          dashboard['operationHistory'] as Map<String, dynamic>;

      expect(operationHistory.containsKey('Fast_Operation'), isTrue);
      expect(operationHistory.containsKey('Medium_Operation'), isTrue);
      expect(operationHistory.containsKey('Slow_Operation'), isTrue);

      // Check that slow operations are identified
      final recommendations = dashboard['recommendations'] as List<String>;
      expect(recommendations.any((r) => r.contains('Slow_Operation')), isTrue);
    });

    test('should detect and report memory issues', () async {
      // Requirement 5.4: Detect and report memory issues

      // Track memory usage
      performanceManager.trackMemoryUsage();

      final metrics = performanceManager.getCurrentMetrics();
      expect(metrics.memoryUsageMB, greaterThan(0));

      final dashboard = performanceManager.getPerformanceDashboard();
      final systemHealth = dashboard['systemHealth'] as Map<String, dynamic>;

      expect(systemHealth.containsKey('memoryUsageMB'), isTrue);
      expect(systemHealth.containsKey('highMemoryUsage'), isTrue);
      expect(systemHealth['memoryUsageMB'], isA<int>());
    });

    test('should identify frame drops and log performance warnings', () async {
      // Requirement 5.5: Identify frame drops and log performance warnings

      // Start frame monitoring
      performanceManager.trackFrameDrops();

      // Allow some time for frame monitoring
      await Future.delayed(const Duration(milliseconds: 100));

      final metrics = performanceManager.getCurrentMetrics();
      expect(metrics.frameDropPercentage, isA<double>());
      expect(metrics.frameDropPercentage, greaterThanOrEqualTo(0.0));

      final dashboard = performanceManager.getPerformanceDashboard();
      final systemHealth = dashboard['systemHealth'] as Map<String, dynamic>;

      expect(systemHealth.containsKey('frameDropPercentage'), isTrue);
      expect(systemHealth.containsKey('highFrameDrops'), isTrue);
    });

    test('should integrate with error boundary system', () async {
      // Test error boundary integration

      // Simulate an error that gets reported to error boundary
      errorBoundary.handleError(
        Exception('Test error for performance monitoring'),
        StackTrace.current,
        'Test_Error_Boundary',
      );

      // Allow some time for error processing
      await Future.delayed(const Duration(milliseconds: 10));

      // Check that error was tracked
      final errorStats = performanceManager.getErrorStatistics();
      expect(errorStats['totalErrors'], greaterThan(0));

      final dashboard = performanceManager.getPerformanceDashboard();
      final errorCounts = dashboard['errorCounts'] as Map;
      expect(errorCounts.isNotEmpty, isTrue);
    });

    test('should track storage operations performance', () async {
      // Test storage operation tracking

      // Perform storage operations
      final testData = {
        'test': 'data',
        'timestamp': DateTime.now().toIso8601String()
      };

      await storageService.save(
        'test_key',
        testData,
        (data) => data as Map<String, dynamic>,
      );

      await storageService.load(
        'test_key',
        (json) => json,
      );

      // Check that storage operations were tracked
      final metrics = performanceManager.getCurrentMetrics();
      final storageOperations = metrics.operationTimes.keys
          .where((key) => key.startsWith('Storage_'))
          .toList();

      expect(storageOperations.isNotEmpty, isTrue);
      expect(storageOperations.any((op) => op.contains('Save')), isTrue);
      expect(storageOperations.any((op) => op.contains('Load')), isTrue);
    });

    test('should provide comprehensive performance dashboard', () async {
      // Test complete dashboard functionality

      // Generate various operations
      await performanceManager.trackOperation('Dashboard_Test_1', () async {
        await Future.delayed(const Duration(milliseconds: 10));
      });

      await performanceManager.trackOperation('Dashboard_Test_2', () async {
        await Future.delayed(const Duration(milliseconds: 30));
      });

      performanceManager.trackMemoryUsage();

      final dashboard = performanceManager.getPerformanceDashboard();

      // Verify all dashboard sections are present
      expect(dashboard.containsKey('currentMetrics'), isTrue);
      expect(dashboard.containsKey('operationStats'), isTrue);
      expect(dashboard.containsKey('blockingOperations'), isTrue);
      expect(dashboard.containsKey('errorCounts'), isTrue);
      expect(dashboard.containsKey('operationHistory'), isTrue);
      expect(dashboard.containsKey('systemHealth'), isTrue);
      expect(dashboard.containsKey('recommendations'), isTrue);

      // Verify system health assessment
      final systemHealth = dashboard['systemHealth'] as Map<String, dynamic>;
      expect(systemHealth.containsKey('status'), isTrue);
      expect(
          ['excellent', 'good', 'fair', 'poor']
              .contains(systemHealth['status']),
          isTrue);

      // Verify recommendations are provided
      final recommendations = dashboard['recommendations'] as List<String>;
      expect(recommendations.isNotEmpty, isTrue);
    });

    test('should track provider loading performance', () async {
      // Test provider loading performance tracking

      // Register a test provider
      providerLoader.registerProvider(
        ProviderRegistration<TestProvider>(
          name: 'TestProvider',
          factory: () => TestProvider(),
          priority: ProviderPriority.critical,
          initializer: (provider) async {
            await Future.delayed(const Duration(milliseconds: 20));
          },
        ),
      );

      // Initialize providers
      await providerLoader.initializeCore();

      // Check that provider operations were tracked
      final metrics = performanceManager.getCurrentMetrics();
      final providerOperations = metrics.operationTimes.keys
          .where((key) => key.contains('Provider'))
          .toList();

      expect(providerOperations.isNotEmpty, isTrue);
    });

    test('should provide performance trends analysis', () async {
      // Test performance trends functionality

      // Generate multiple operations of the same type to build history
      for (int i = 0; i < 15; i++) {
        await performanceManager.trackOperation(
          'Trend_Test_Operation',
          () async {
            // Simulate gradually increasing operation time
            await Future.delayed(Duration(milliseconds: 10 + i));
          },
        );
      }

      final trends = performanceManager.getPerformanceTrends();
      expect(trends.containsKey('Trend_Test_Operation'), isTrue);

      final trendData = trends['Trend_Test_Operation'] as Map<String, dynamic>;
      expect(trendData.containsKey('trendPercentage'), isTrue);
      expect(trendData.containsKey('improving'), isTrue);
      expect(trendData.containsKey('degrading'), isTrue);
      expect(trendData.containsKey('recentAverage'), isTrue);
      expect(trendData.containsKey('olderAverage'), isTrue);
    });

    test('should handle concurrent operations correctly', () async {
      // Test concurrent operation tracking

      final futures = <Future>[];
      for (int i = 0; i < 5; i++) {
        futures.add(
          performanceManager.trackOperation(
            'Concurrent_Operation_$i',
            () async {
              await Future.delayed(Duration(milliseconds: 10 + (i * 5)));
            },
          ),
        );
      }

      await Future.wait(futures);

      final metrics = performanceManager.getCurrentMetrics();
      final concurrentOps = metrics.operationTimes.keys
          .where((key) => key.startsWith('Concurrent_Operation_'))
          .toList();

      expect(concurrentOps.length, equals(5));
    });

    test('should reset metrics correctly', () async {
      // Test metrics reset functionality

      // Generate some operations
      await performanceManager.trackOperation('Reset_Test', () async {
        await Future.delayed(const Duration(milliseconds: 10));
      });

      performanceManager.trackMemoryUsage();

      // Verify metrics exist
      var metrics = performanceManager.getCurrentMetrics();
      expect(metrics.operationTimes.isNotEmpty, isTrue);

      // Reset metrics
      performanceManager.resetMetrics();

      // Verify metrics are cleared
      metrics = performanceManager.getCurrentMetrics();
      expect(metrics.operationTimes.isEmpty, isTrue);
      expect(metrics.mainThreadBlockingTime, equals(Duration.zero));
    });
  });
}

/// Test provider for testing provider loading performance
class TestProvider extends ChangeNotifier {
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    await Future.delayed(const Duration(milliseconds: 10));
    _isInitialized = true;
    notifyListeners();
  }
}
